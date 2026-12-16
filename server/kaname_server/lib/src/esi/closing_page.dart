import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'sso_held_outcomes.dart';

/// The page the browser's EVE tab shows when the callback finishes a web
/// sign-in attempt (design D5).
///
/// The page's script is a constant compiled into the server, served inline
/// under a `script-src` hash, so the server image needs no extra file. The
/// page's data sits in a JSON block that cannot end its own element, and the
/// character name is HTML-escaped text. The message the script broadcasts
/// carries the attempt's notice and its outcome kind, never a secret.
abstract final class ClosingPage {
  /// The page's script.
  ///
  /// It reads the data block, broadcasts `{type: 'kaname-sign-in', notice,
  /// outcome}` on the `kaname-sign-in` channel, and records an answer
  /// `{type: 'kaname-sign-in-seen', notice}` carrying the same notice. After
  /// a sign-in success with no such answer within two seconds it writes
  /// `{sessionRef, name}` under `kaname-landing` in its own tab's
  /// `sessionStorage` and replaces the address with the stored return
  /// address. Every other outcome never navigates.
  static const script = r'''
(function () {
  var data = JSON.parse(document.getElementById('kaname-data').textContent);
  var answered = false;
  var channel = null;
  try {
    channel = new BroadcastChannel('kaname-sign-in');
  } catch (error) {
    channel = null;
  }
  if (channel !== null) {
    channel.onmessage = function (event) {
      var message = event.data;
      if (message && message.type === 'kaname-sign-in-seen' &&
          message.notice === data.notice) {
        answered = true;
      }
    };
    if (data.outcome !== 'busy') {
      channel.postMessage({
        type: 'kaname-sign-in',
        notice: data.notice,
        outcome: data.outcome
      });
    }
  }
  var signedIn = data.outcome === 'signedIn' || data.outcome === 'guest' ||
      data.outcome === 'noAccess';
  if (!signedIn || typeof data.returnTo !== 'string') return;
  setTimeout(function () {
    if (answered) return;
    try {
      sessionStorage.setItem('kaname-landing', JSON.stringify({
        sessionRef: data.sessionRef,
        name: data.name
      }));
    } catch (error) {
    }
    location.replace(data.returnTo);
  }, 2000);
})();
''';

  /// The CSP source of [script]: its SHA-256 as `'sha256-...'`.
  static final scriptSource =
      "'sha256-${base64.encode(sha256.convert(utf8.encode(script)).bytes)}'";

  /// The policy the page is served under: no source but its one script.
  static final contentSecurityPolicy =
      "default-src 'none'; frame-ancestors 'none'; base-uri 'none'; "
      'script-src $scriptSource';

  static const _escape = HtmlEscape(HtmlEscapeMode.element);

  /// The data block's JSON: [jsonEncode] with the characters that could end
  /// the element or the line written as `\u` escapes.
  static String safeJson(Map<String, Object?> data) =>
      jsonEncode(data)
          .replaceAll('<', r'\u003c')
          .replaceAll('>', r'\u003e')
          .replaceAll('&', r'\u0026')
          .replaceAll('\u2028', r'\u2028')
          .replaceAll('\u2029', r'\u2029');

  /// ` for NAME` as escaped text, or nothing when the name is unknown.
  static String _for(String? name) =>
      name == null ? '' : ' for ${_escape.convert(name)}';

  /// ` NAME` as escaped text, or nothing when the name is unknown.
  static String _named(String? name) =>
      name == null ? '' : ' ${_escape.convert(name)}';

  /// Renders the page for a settled [outcome], or the busy page when
  /// [outcome] is `null`.
  ///
  /// [name] is the character's name, and [returnTo] and [sessionRef] belong to
  /// a sign-in success only: the page carries them as data for its landing
  /// entry. [notice] is the attempt's notice, never a secret.
  static String render({
    required String notice,
    SsoOutcomeKind? outcome,
    bool alreadyLinked = false,
    String? name,
    String? returnTo,
    String? sessionRef,
  }) {
    final kind = outcome?.name ?? 'busy';
    final data = <String, Object?>{
      'notice': notice,
      'outcome': kind,
      'name': ?name,
      'returnTo': ?returnTo,
      'sessionRef': ?sessionRef,
    };
    final words = switch (outcome) {
      SsoOutcomeKind.signedIn => 'Signed in as ${_escape.convert(name ?? '')}.',
      SsoOutcomeKind.guest =>
        'Signed in as ${_escape.convert(name ?? '')} as a guest.',
      SsoOutcomeKind.noAccess =>
        'Signed in as ${_escape.convert(name ?? '')}. '
            'This account has no access yet. Ask your Kaname admin to give you access.',
      SsoOutcomeKind.cancelled => 'Sign-in cancelled. Nothing changed.',
      SsoOutcomeKind.failed =>
        "Kaname couldn't finish signing you in. Nothing was saved.",
      SsoOutcomeKind.eveDown =>
        "EVE Online's sign-in isn't answering. Try again when it's back.",
      SsoOutcomeKind.ended =>
        'This sign-in ended before it finished. Nothing changed.',
      SsoOutcomeKind.granted =>
        'The permission was granted for ${_escape.convert(name ?? '')}.',
      SsoOutcomeKind.wrongCharacter => 'You approved as another character, so go back to Kaname and try again there.',
      SsoOutcomeKind.missingSkills =>
        "EVE didn't give Kaname the Skills permission. Nothing was saved.",
      SsoOutcomeKind.notGranted =>
        "The permission wasn't granted${_for(name)}. Sign in and try again.",
      SsoOutcomeKind.linked when alreadyLinked =>
        '${_escape.convert(name ?? '')} is already on this account. Nothing changed.',
      SsoOutcomeKind.linked =>
        'The character was added: ${_escape.convert(name ?? '')}.',
      SsoOutcomeKind.notLinked =>
        "The character${_named(name)} wasn't added. Sign in and try again.",
      SsoOutcomeKind.onAnotherAccount =>
        "The character${_named(name)} is already on another Kaname account "
            "and wasn't added.",
      SsoOutcomeKind.ownershipChanged =>
        'The character${_named(name)} changed EVE accounts, so it was '
            'neither added nor granted anything.',
      SsoOutcomeKind.unconfirmed =>
        "Kaname couldn't confirm the result. It may or may not have been "
            'saved. Check in Kaname.',
      null => 'Kaname is busy. Try again in a moment.',
    };
    final closing = switch (outcome) {
      SsoOutcomeKind.signedIn ||
      SsoOutcomeKind.guest ||
      SsoOutcomeKind.noAccess ||
      SsoOutcomeKind.granted ||
      SsoOutcomeKind.linked ||
      SsoOutcomeKind.wrongCharacter ||
      SsoOutcomeKind.missingSkills ||
      SsoOutcomeKind.notGranted ||
      SsoOutcomeKind.notLinked ||
      SsoOutcomeKind.onAnotherAccount ||
      SsoOutcomeKind.ownershipChanged => '<p>You can close this tab.</p>',
      _ => '',
    };
    return '<!doctype html><html lang="en"><meta charset="utf-8">'
        '<title>Kaname sign-in</title>'
        '<main data-outcome="$kind"><p>$words</p>$closing</main>'
        '<script type="application/json" id="kaname-data">'
        '${safeJson(data)}</script><script>$script</script></html>';
  }
}
