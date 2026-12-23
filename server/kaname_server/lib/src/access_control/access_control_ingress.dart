import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../privacy/privacy_scope.dart';

/// Limits Access RPCs from body intake until response, including bearer lookup.
final class AccessControlIngress {
  static const _endpoint = 'accessControl';
  static const _maxBytes = 8 * 1024;
  static const _bodyDeadline = Duration(seconds: 10);
  static const _methods = {
    'summary',
    'installedPolicy',
    'affiliationSweep',
    'groupIndex',
    'groupPeople',
    'groupSearch',
    'groupCreate',
    'groupRename',
    'groupRight',
    'groupArchive',
    'groupCheck',
    'groupAssignment',
    'groupAssignmentCheck',
    'sharingPolicy',
    'sharingPolicyVersions',
    'sharingPolicyGroups',
    'sharingPolicySave',
    'groups',
    'assignments',
    'create',
    'edit',
    'archive',
    'setMember',
    'setManager',
    'setAdministrator',
  };
  var _active = 0;

  /// Refuses excess work before reading the form or calling Serverpod auth.
  Middleware get middleware =>
      (next) => (request) async {
        final first = request.url.pathSegments.firstOrNull;
        if (first == null ||
            (first != _endpoint && !first.startsWith('$_endpoint/'))) {
          return next(request);
        }
        if (_active == 4) return _reply(429, 'busy');
        ++_active;
        try {
          final body = await _boundedBody(request);
          if (body == null) return _reply(400, 'badRequest');
          return await next(
            request.copyWith(
              body: Body.fromData(body, mimeType: MimeType.json),
            ),
          );
        } finally {
          --_active;
        }
      };

  static Future<Uint8List?> _boundedBody(Request request) async {
    final mediaType = request.headers['content-type']?.singleOrNull
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    if (request.method != Method.post ||
        request.url.hasQuery ||
        (mediaType != 'application/json' && mediaType != 'text/plain')) {
      return null;
    }
    final path = request.url.pathSegments.join('/');
    final String? slashMethod;
    if (path == _endpoint) {
      slashMethod = null;
    } else {
      slashMethod = path.substring(_endpoint.length + 1);
      if (!_methods.contains(slashMethod)) return null;
    }
    try {
      final reader = StreamIterator(request.read(maxLength: _maxBytes));
      final buffer = BytesBuilder(copy: false);
      final clock = Stopwatch()..start();
      try {
        while (await reader.moveNext().timeout(_bodyDeadline - clock.elapsed)) {
          buffer.add(reader.current);
        }
      } finally {
        await reader.cancel();
      }
      final bytes = buffer.takeBytes();
      if (bytes.isEmpty) return slashMethod == 'summary' ? bytes : null;
      if (jsonDecode(utf8.decode(bytes)) case final Map<String, Object?> form) {
        final method = form['method'];
        if (slashMethod == null
            ? !_methods.contains(method)
            : method != null && method != slashMethod) {
          return null;
        }
        return bytes;
      }
      return null;
    } on Exception {
      return null;
    }
  }

  static Response _reply(int status, String message) => Delivery.status(
    Response(
      status,
      body: Body.fromString('{"status":"$message"}', mimeType: MimeType.json),
      headers: Headers.build((h) => h['cache-control'] = ['no-store']),
    ),
  );
}
