import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'member_account_endpoint.dart' show memberWireId;
import 'member_roster_store.dart';
import 'sso_sessions.dart';

/// Bounded roster RPC. A separate endpoint lets HTTP ingress match both the
/// generated client's body-method route and Serverpod's slash route.
final class MemberRosterEndpoint extends Endpoint {
  final _reading = <String>{};
  static const _roster = MemberRosterStore();

  @override
  bool get requireLogin => true;

  /// Reads one page and both roles from the same live-session snapshot.
  Future<MemberRosterPage> page(Session session, String? after) async {
    final account = session.authenticated?.userIdentifier;
    final cursor = after == null ? null : memberWireId(after);
    if (account == null || (after != null && cursor == null)) {
      return _failure(MemberRosterStatus.denied);
    }
    if (!_reading.add(account)) return _failure(MemberRosterStatus.busy);
    try {
      return await _readPage(session, cursor);
    } on Exception {
      return _failure(MemberRosterStatus.unavailable);
    } finally {
      _reading.remove(account);
    }
  }

  /// Ordered account cards. The legacy endpoint competes for the same slot.
  Future<OrderedRosterPage> ordered(Session session, String? after) async {
    final account = session.authenticated?.userIdentifier;
    if (account == null) return _empty(OrderedRosterStatus.denied);
    if (!_reading.add(account)) return _empty(OrderedRosterStatus.busy);
    try {
      return await _readOrdered(session, after);
    } on Exception {
      return _empty(OrderedRosterStatus.unavailable);
    } finally {
      _reading.remove(account);
    }
  }

  /// Collects already scheduled public facts. Accepts no EVE subject IDs.
  Future<List<OrganisationLabel>> labels(
    Session session,
    String reference,
  ) async {
    final (:scope, :page) = await _roster.rosterLabels(session, reference);
    return scope == null
        ? _status(page)
        : Delivery.scoped<List<OrganisationLabel>>(scope, page);
  }

  /// Reads and delivers one page. The busy slot is held by the caller, which
  /// holds no scope.
  static Future<MemberRosterPage> _readPage(
    Session session,
    int? cursor,
  ) async {
    final (:scope, :page) = await session.db.transaction(
      (tx) async {
        await session.db.unsafeExecute(
          SsoSessions.rosterStatementBudget,
          transaction: tx,
        );
        return _roster.rosterPage(session, tx, cursor);
      },
      settings: const TransactionSettings(
        isolationLevel: IsolationLevel.repeatableRead,
      ),
    );
    return scope == null
        ? _status(page)
        : Delivery.scoped<MemberRosterPage>(scope, page);
  }

  /// Reads and delivers ordered account cards for the same busy slot.
  static Future<OrderedRosterPage> _readOrdered(
    Session session,
    String? after,
  ) async {
    final (:scope, :page) = await session.db.transaction(
      (tx) async {
        await session.db.unsafeExecute(
          SsoSessions.rosterStatementBudget,
          transaction: tx,
        );
        return _roster.rosterOrdered(session, tx, after);
      },
      settings: const TransactionSettings(
        isolationLevel: IsolationLevel.repeatableRead,
      ),
    );
    return scope == null
        ? _status(page)
        : Delivery.scoped<OrderedRosterPage>(
            scope,
            _roster.withLabels(session, scope, page),
          );
  }

  /// Sends a reply that carries no personal field: a refusal, or what a read
  /// found when it made no scope.
  static T _status<T>(T reply) => Delivery.status(reply);

  static OrderedRosterPage _empty(OrderedRosterStatus status) =>
      _status(OrderedRosterPage(status: status, characters: []));

  static MemberRosterPage _failure(MemberRosterStatus status) =>
      _status(MemberRosterPage(status: status, characters: []));
}

/// Reserves a server-wide slot before Serverpod begins bearer DB lookup.
final class MemberRosterIngress {
  static const _envelopeSize = 2048;
  static const _envelopeTime = Duration(seconds: 10);

  int _active = 0;
  int _collecting = 0;

  /// Shares one slot across bearer authentication and page work.
  Middleware get middleware =>
      (next) => (request) async {
        // Serverpod joins decoded segments before splitting endpoint and method.
        final first = request.url.pathSegments.firstOrNull;
        if (first == null ||
            first != 'memberRoster' && !first.startsWith('memberRoster/')) {
          return next(request);
        }
        final validated = await _validate(request);
        if (validated == null) return _rejected(400, 'badRequest');
        final collecting = validated.collecting;
        if (collecting) {
          if (_collecting == 4) return _rejected(429, 'busy');
          ++_collecting;
        } else {
          if (_active == 4) return _rejected(429, 'busy');
          ++_active;
        }
        try {
          return await next(
            request.copyWith(
              body: Body.fromData(validated.body, mimeType: MimeType.json),
            ),
          );
        } finally {
          if (collecting) {
            --_collecting;
          } else {
            --_active;
          }
        }
      };

  static Future<({Uint8List body, bool collecting})?> _validate(
    Request request,
  ) async {
    // Serverpod's generated web client sends JSON as text/plain.
    final mediaType = request.headers['content-type']?.singleOrNull
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    if (request.method != Method.post ||
        (mediaType != 'application/json' && mediaType != 'text/plain') ||
        request.url.query.length > _envelopeSize) {
      return null;
    }
    final path = request.url.pathSegments.join('/');
    if (!const {
      'memberRoster',
      'memberRoster/page',
      'memberRoster/ordered',
      'memberRoster/labels',
    }.contains(path)) {
      return null;
    }
    final body = await _readEnvelope(request);
    if (body == null) return null;
    try {
      final keys = <String>{};
      final Object? decoded = body.isEmpty
          ? <String, Object?>{}
          : jsonDecode(
              utf8.decode(body),
              reviver: (key, value) {
                if (key is String && !keys.add(key)) {
                  throw const FormatException();
                }
                return value;
              },
            );
      if (decoded is! Map<String, Object?>) return null;
      final method = path == 'memberRoster'
          ? decoded['method'] ?? request.url.queryParameters['method']
          : path.substring('memberRoster/'.length);
      if (decoded.containsKey('method') && decoded['method'] != method) {
        return null;
      }
      if (method == 'ordered' || method == 'labels') {
        if (request.url.hasQuery) return null;
        final collecting = method == 'labels';
        final field = collecting ? 'reference' : 'after';
        if (decoded.keys.any((key) => key != 'method' && key != field)) {
          return null;
        }
        final value = decoded[field];
        if ((collecting || value != null) &&
            (value is! String ||
                !RegExp(r'^[A-Za-z0-9._-]{1,256}$').hasMatch(value))) {
          return null;
        }
        return (body: body, collecting: collecting);
      }
      if (method != 'page' ||
          decoded.keys.any((key) => key != 'method' && key != 'after')) {
        return null;
      }
      for (final entry in request.url.queryParametersAll.entries) {
        if ((entry.key != 'method' && entry.key != 'after') ||
            entry.value.length != 1 ||
            (entry.key == 'method' && entry.value.single != 'page')) {
          return null;
        }
        decoded[entry.key] = entry.value.single;
      }
      final after = decoded['after'];
      if (after != null && (after is! String || memberWireId(after) == null)) {
        return null;
      }
      return (body: body, collecting: false);
    } on FormatException {
      return null;
    }
  }

  static Future<Uint8List?> _readEnvelope(Request request) async {
    try {
      final input = StreamIterator(request.read(maxLength: _envelopeSize));
      final budget = Stopwatch()..start();
      final body = BytesBuilder(copy: false);
      try {
        while (await input.moveNext().timeout(_envelopeTime - budget.elapsed)) {
          body.add(input.current);
        }
        return body.takeBytes();
      } finally {
        await input.cancel();
      }
    } on Exception {
      return null;
    }
  }

  static Response _rejected(int status, String outcome) => Delivery.status(
    Response(
      status,
      body: Body.fromString('{"status":"$outcome"}', mimeType: MimeType.json),
      headers: Headers.build((headers) {
        headers['cache-control'] = ['no-store'];
      }),
    ),
  );
}
