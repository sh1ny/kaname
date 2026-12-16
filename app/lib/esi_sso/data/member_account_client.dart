import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';

import 'character_access.dart';
import 'credential_client.dart';
import 'session_credential.dart';

/// What one roster read says.
sealed class RosterRead {
  const RosterRead();
}

/// The server answered with a typed page, which can itself be a refusal.
final class RosterAnswered extends RosterRead {
  /// Wraps the typed page.
  const RosterAnswered(this.page);

  /// The page, with its status.
  final MemberRosterPage page;
}

/// The ordered interface returns an authenticated run or a typed restart.
final class OrderedAnswer extends RosterRead {
  const OrderedAnswer(this.page);

  /// One bounded response, never a mixture of two runs.
  final OrderedRosterPage page;
}

/// HTTP 401 or 409: the tab's session is not what the server has. The page
/// says nothing about the roster (design D8).
final class RosterSessionCheck extends RosterRead {
  /// The read needs the viewer checked.
  const RosterSessionCheck();
}

/// HTTP 403: the account has no capability for the roster. The session is
/// untouched (design D8).
final class RosterRefused extends RosterRead {
  /// The read was refused for this account.
  const RosterRefused();
}

/// Generated account client bound to the verified viewer and server origin.
final class MemberAccountClient {
  /// [credential] must already have been matched to [base]'s verified origin.
  MemberAccountClient(
    Uri base,
    SessionCredential credential, {
    KanameClientFactory factory = const KanameClientFactory(),
  }) : _client = factory.build(
         base,
         credential,
         connectionTimeout: const Duration(seconds: 30),
         httpClient: credential is BearerCredential
             ? _OriginClient(base.origin, http.Client())
             : null,
       );

  final Client _client;

  /// A general proxy 429 is not evidence that a roster slot was busy.
  static bool _busy(ServerpodClientHttpException error) {
    if (error.statusCode != 429) return false;
    const prefix = 'Unknown error, data: ';
    final message = error.message;
    try {
      final Object? body = jsonDecode(
        message.startsWith(prefix) ? message.substring(prefix.length) : message,
      );
      return switch (body) {
        {'status': 'busy'} && Map(length: 1) => true,
        _ => false,
      };
    } on FormatException {
      return false;
    }
  }

  /// Fetch a negotiated ordered page. Never retry this as a legacy read.
  Future<RosterRead> ordered(String? after) async {
    try {
      return OrderedAnswer(await _client.memberRoster.ordered(after));
    } on ServerpodClientHttpException catch (error) {
      return switch (sessionRefusalOf(error.statusCode)) {
        SessionRefusal.checkSession => const RosterSessionCheck(),
        SessionRefusal.capability => const RosterRefused(),
        null => OrderedAnswer(
          OrderedRosterPage(
            status: _busy(error)
                ? OrderedRosterStatus.busy
                : OrderedRosterStatus.unavailable,
            characters: [],
          ),
        ),
      };
    } on Object {
      return OrderedAnswer(
        OrderedRosterPage(
          status: OrderedRosterStatus.unavailable,
          characters: [],
        ),
      );
    }
  }

  /// Collect just the public names associated with this page. The roster
  /// itself remains valid if a batch expires or EVE is unavailable.
  Future<List<OrganisationLabel>> labels(String reference) async {
    try {
      return await _client.memberRoster.labels(reference);
    } on Object {
      return const [];
    }
  }

  /// Reads one bounded page. Ingress busy has the same result as account busy.
  Future<RosterRead> page(String? after) async {
    try {
      return RosterAnswered(await _client.memberRoster.page(after));
    } on ServerpodClientHttpException catch (error) {
      return switch (sessionRefusalOf(error.statusCode)) {
        SessionRefusal.checkSession => const RosterSessionCheck(),
        SessionRefusal.capability => const RosterRefused(),
        null => RosterAnswered(
          MemberRosterPage(
            status: _busy(error)
                ? MemberRosterStatus.busy
                : MemberRosterStatus.unavailable,
            characters: [],
          ),
        ),
      };
    } on Object {
      return RosterAnswered(
        MemberRosterPage(
          status: MemberRosterStatus.unavailable,
          characters: [],
        ),
      );
    }
  }

  /// Selects a different main. `null` means HTTP 401 or 409, so the caller
  /// must check the viewer. HTTP 403 is a refusal and leaves the session
  /// alone.
  Future<MemberAccountStatus?> makeMain(
    String character, {
    String? revision,
    String? expectedMain,
  }) => _mutate(
    () => revision == null
        ? _client.memberAccount.makeMain(character)
        : _client.memberAccount.chooseMain(character, revision, expectedMain!),
  );

  /// Detaches a character. An outcome from a different mutation does not
  /// settle the unlink, even if the reply decodes.
  Future<MemberAccountStatus> unlink(
    String character, {
    required CharacterInfo? checked,
    required bool removePermissions,
    String? expectedMain,
  }) async {
    if (checked == null && removePermissions ||
        checked != null && checked.pilot.characterId != character) {
      return MemberAccountStatus.refused;
    }
    // Only the explicit keep-only confirmation on an older server has no
    // snapshot. A failed new request is never retried on the old endpoint.
    return switch (await _mutate(
      () => checked == null
          ? _client.callServerEndpoint<MemberAccountMutation>(
              'memberAccount',
              'unlink',
              {'characterId': character},
            )
          : expectedMain != null
          ? _client.memberAccount.removeCharacter(
              character,
              checked.revision,
              checked.generation,
              checked.phase.name,
              removePermissions,
              expectedMain,
              checked.consequence!.rank,
              checked.consequence!.remaining,
              checked.consequence!.name,
            )
          : _client.memberAccount.unlinkCharacter(
              character,
              checked.revision,
              checked.generation,
              checked.phase.name,
              removePermissions,
            ),
    )) {
      final MemberAccountStatus status &&
          (MemberAccountStatus.unlinked ||
              MemberAccountStatus.selfUnlinked ||
              MemberAccountStatus.mainRequired ||
              MemberAccountStatus.refused ||
              MemberAccountStatus.denied) =>
        status,
      MemberAccountStatus.mainChanged ||
      MemberAccountStatus.unavailable ||
      null => MemberAccountStatus.unavailable,
    };
  }

  Future<MemberAccountStatus?> _mutate(
    Future<MemberAccountMutation> Function() send,
  ) async {
    try {
      return (await send()).status;
    } on ServerpodClientHttpException catch (error) {
      return switch (sessionRefusalOf(error.statusCode)) {
        SessionRefusal.checkSession => null,
        SessionRefusal.capability => MemberAccountStatus.refused,
        null => MemberAccountStatus.unavailable,
      };
    } on Object {
      return MemberAccountStatus.unavailable;
    }
  }

  /// Discards the viewer-specific client when the session no longer matches.
  void close() => _client.close();
}

final class _OriginClient extends http.BaseClient {
  _OriginClient(this._origin, this._client);

  final String _origin;
  final http.Client _client;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.origin != _origin) {
      throw http.ClientException('Unexpected account server origin.');
    }
    request.followRedirects = false;
    return _client.send(request);
  }

  @override
  void close() => _client.close();
}
