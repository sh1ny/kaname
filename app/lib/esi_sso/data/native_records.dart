import 'dart:convert';

/// The action the pilot started. A return URI never selects it.
enum NativeAction {
  /// Start or replace a connected session.
  signIn,

  /// Add a character to the current account.
  link,

  /// Renew EVE authorization for the signer.
  renew,

  /// Grant Skills for the selected character revision.
  permission,
}

/// An OS-protected value. Deliberately has no credential-bearing toString.
sealed class SavedEntry {
  const SavedEntry(this.base);

  /// Full configured API base, never chosen by a browser return.
  final Uri base;

  static final _proof = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _decimal = RegExp(r'^[1-9][0-9]{0,18}$');
  static const _limit = 16 * 1024;

  /// Checks the generation format without interpreting any authority.
  static bool validGeneration(String value) => _proof.hasMatch(value);

  /// Encodes only the listed fields. Validate before replacing any old entry.
  String encode(String generation) {
    final encoded = jsonEncode({
      'version': 1,
      'generation': generation,
      'base': base.toString(),
      ...switch (this) {
        SavedSession(:final bearer) => {'bearer': bearer},
        final SavedApproval a => {
          'id': a.id,
          'proof': a.proof,
          'launch': a.launch.toString(),
          'action': a.action.name,
          'typed': a.typed,
          'started': a.started.millisecondsSinceEpoch,
          'deadline': a.deadline.millisecondsSinceEpoch,
          'sessionGeneration': a.sessionGeneration,
          'character': a.character,
          'revision': a.revision,
          'destination': a.destination,
        },
      },
    });
    decode(encoded, approval: this is SavedApproval);
    return encoded;
  }

  /// Rejects unrecognized, noncanonical or malformed bytes without repair.
  /// Never include any portion of the protected input in a diagnostic.
  static (String, SavedEntry) decode(String raw, {required bool approval}) {
    const invalid = FormatException('Invalid saved entry');
    if (raw.length > _limit || utf8.encode(raw).length > _limit) throw invalid;
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      throw invalid;
    }
    if (json is! Map<String, Object?> ||
        json.length != (approval ? 14 : 4) ||
        json['version'] is! int ||
        json['version'] != 1 ||
        jsonEncode(json) != raw) {
      throw invalid;
    }
    if (json case {
      'generation': final String generation,
      'base': final String address,
    }) {
      final base = Uri.tryParse(address);
      if (!_proof.hasMatch(generation) ||
          base == null ||
          base.host.isEmpty ||
          base.userInfo.isNotEmpty ||
          base.hasQuery ||
          base.hasFragment ||
          !base.path.endsWith('/') ||
          base.toString() != address ||
          !(base.scheme == 'https' ||
              !approval &&
                  base.scheme == 'http' &&
                  base.origin == 'http://localhost')) {
        throw invalid;
      }
      if (json['bearer'] case final String bearer
          when !approval && _proof.hasMatch(bearer)) {
        return (generation, SavedSession(base, bearer));
      }
      if (json case {
        'id': final String id,
        'proof': final String proof,
        'launch': final String url,
        'action': final String kind,
        'typed': final bool typed,
        'started': final int start,
        'deadline': final int end,
        'sessionGeneration': final String? actor,
        'character': final String? character,
        'revision': final String? revision,
        'destination': final String destination,
      }) {
        final action = NativeAction.values.asNameMap()[kind];
        final launch = Uri.tryParse(url);
        final local = Uri.tryParse(destination);
        if (action == null ||
            !_proof.hasMatch(id) ||
            !_proof.hasMatch(proof) ||
            launch == null ||
            launch.scheme != 'https' ||
            launch.host != 'login.eveonline.com' ||
            launch.port != 443 ||
            launch.userInfo.isNotEmpty ||
            launch.hasFragment ||
            launch.toString() != url ||
            start < 0 ||
            end <= start ||
            end > 8640000000000000 ||
            end - start > const Duration(minutes: 5).inMilliseconds ||
            local == null ||
            !destination.startsWith('/') ||
            local.hasAuthority ||
            local.hasScheme ||
            destination.contains(r'\') ||
            local.path.startsWith('//') ||
            local.toString() != destination ||
            (action == NativeAction.signIn
                ? actor != null
                : !_proof.hasMatch(actor ?? '')) ||
            (action == NativeAction.permission || action == NativeAction.renew
                ? !_decimal.hasMatch(character ?? '') ||
                      !_decimal.hasMatch(revision ?? '')
                : character != null || revision != null)) {
          throw invalid;
        }
        return (
          generation,
          SavedApproval(
            base,
            id: id,
            proof: proof,
            launch: launch,
            action: action,
            typed: typed,
            started: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
            deadline: DateTime.fromMillisecondsSinceEpoch(end, isUtc: true),
            sessionGeneration: actor,
            character: character,
            revision: revision,
            destination: destination,
          ),
        );
      }
    }
    throw invalid;
  }
}

/// A credential to confirm with the server, not a cached viewer.
final class SavedSession extends SavedEntry {
  /// Couples the credential to the server which issued it.
  const SavedSession(super.base, this.bearer);

  /// Send only to the same configured base after the eligibility check.
  final String bearer;
}

/// A phone wait. Neither a typed nor an automatic answer is durable.
final class SavedApproval extends SavedEntry {
  /// Captures the initial request, before launching the browser.
  const SavedApproval(
    super.base, {
    required this.id,
    required this.proof,
    required this.launch,
    required this.action,
    required this.typed,
    required this.started,
    required this.deadline,
    required this.destination,
    this.sessionGeneration,
    this.character,
    this.revision,
  });

  /// Opaque attempt ID, distinct from OAuth state.
  final String id;

  /// Independent app secret, never in the browser return.
  final String proof;

  /// The original EVE page for a retry of the same request.
  final Uri launch;

  /// Requested action and whether the pilot asked for code entry.
  final NativeAction action;

  /// True only on a fresh code request.
  final bool typed;

  /// Start of the original approval window.
  final DateTime started;

  /// Reopening the browser never advances this deadline.
  final DateTime deadline;

  /// The original local app location.
  final String destination;

  /// Mandatory for every action other than sign-in.
  final String? sessionGeneration;

  /// Selected character for Skills, never a returned name.
  final String? character;

  /// Authority revision at the start of the Skills request.
  final String? revision;
}
