import 'dart:convert';

import 'package:crypto/crypto.dart';

part 'native_return_font.dart';

/// The verified failure kind. Neither diagnostics nor an unexpected pilot's
/// name can travel to the browser through a refusal.
enum NativeRefusal {
  /// All server exchange slots were occupied.
  busy('Kaname is busy. Try again.'),

  /// EVE returned a cancellation.
  cancelled('Sign-in cancelled. Nothing changed.'),

  /// EVE could not be contacted.
  unavailable(
    "EVE Online's sign-in isn't answering. Try again when it's back.",
  ),

  /// No verified outcome can be published.
  refused("Kaname couldn't finish signing you in. Nothing was saved."),

  /// The verified pilot was not the selected one.
  wrongCharacter('You approved as another character.'),

  /// The grant did not contain the requested scope.
  missingSkills("EVE didn't give Kaname the Skills permission.");

  const NativeRefusal(this.message);

  /// Public text only, not the private result returned to the actor.
  final String message;
}

/// Facts a desktop listener can assert after consulting the app.
enum NativeDesktopResult {
  /// Session and standing confirmed.
  signedIn(true),

  /// Session confirmed as a guest.
  guest(true),

  /// Session confirmed without access to the application.
  noAccess(true),

  /// The named character was added.
  added(true),

  /// The named permission was granted.
  granted(true),

  /// The browser wait ended before viewer confirmation.
  uncertain(),

  /// A character write may have happened. Do not promise rollback.
  uncertainChange(),

  /// A tab from a cancelled or expired wait.
  ended(),

  /// The user cancelled on EVE.
  cancelled(),

  /// EVE could not answer.
  unavailable(),

  /// The server could not verify the sign-in.
  refused(),

  /// The wrong pilot approved the change.
  wrongCharacter(),

  /// The pilot did not authorize Skills.
  missingSkills();

  const NativeDesktopResult([this.named = false]);

  /// Only a confirmed named result is allowed to include a character name.
  final bool named;
}

/// A scriptless closing page shared by connected callbacks and loopback.
/// Invalid combinations degrade to [ended], never to a partial success.
final class NativeReturnPage {
  NativeReturnPage._(
    String title,
    String help, {
    String? link,
    String? code,
    bool refresh = false,
  }) {
    final href = link == null
        ? null
        : const HtmlEscape(HtmlEscapeMode.attribute).convert(link);
    final body = StringBuffer(
      '<!doctype html><html lang="en"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>Kaname sign-in</title><style>$_style</style>',
    );
    if (refresh) {
      body.write('<meta http-equiv="refresh" content="0;url=$href">');
    }
    const text = HtmlEscape(HtmlEscapeMode.element);
    body.write(
      '</head><body><main><p>${text.convert(title)}</p><p>${text.convert(help)}</p>',
    );
    if (href != null) {
      body.write(
        '<a href="$href">Open Kaname</a>'
        "<p class=help>If Kaname doesn't open by itself, press Open Kaname. Once it's open, you can close this tab.</p>",
      );
    } else if (code != null) {
      body.write(
        '<code>${text.convert(code)}</code>'
        '<p class=help>Enter this code only in the Kaname app that started sign-in. Do not share it.</p>',
      );
    }
    body.write('</main></body></html>');
    html = body.toString();
  }

  /// UTF-8 response body. Fixed assets and bounded text keep it below 128 KiB.
  late final String html;

  /// No external resources, inline handlers, framing or form submissions.
  String get policy => _policy;
  static final _policy =
      "default-src 'none'; script-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; style-src 'sha256-${base64Encode(sha256.convert(utf8.encode(_style)).bytes)}'; font-src data:";
  static final _id = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _code = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static bool _valid(String? value) =>
      value != null && value.length <= 200 && value.trim().isNotEmpty;

  /// No live attempt means no disclosure of approval, identity or destination.
  static final ended = NativeReturnPage._(
    'This sign-in has already finished or ended.',
    'Go back to Kaname to see. You can close this tab.',
  );

  /// Shows the app's confirmation, not a result inferred from the callback.
  factory NativeReturnPage.desktop(NativeDesktopResult result, {String? name}) {
    if (result.named ? !_valid(name) : name != null) return ended;
    final title = switch (result) {
      NativeDesktopResult.signedIn => 'Signed in as $name.',
      NativeDesktopResult.guest => 'Signed in as $name as a guest.',
      NativeDesktopResult.noAccess =>
        'Signed in as $name. This account has no access yet. Ask your Kaname admin to give you access.',
      NativeDesktopResult.added => 'The character was added: $name.',
      NativeDesktopResult.granted => 'The permission was granted for $name.',
      NativeDesktopResult.uncertain => "Kaname couldn't confirm the sign-in. Go back to Kaname to see what to do next.",
      NativeDesktopResult.uncertainChange => "Kaname couldn't confirm the change. Go back to Kaname to see what to do next.",
      NativeDesktopResult.ended =>
        'This sign-in ended before it finished. Nothing changed.',
      NativeDesktopResult.cancelled => NativeRefusal.cancelled.message,
      NativeDesktopResult.unavailable => NativeRefusal.unavailable.message,
      NativeDesktopResult.refused => NativeRefusal.refused.message,
      NativeDesktopResult.wrongCharacter =>
        NativeRefusal.wrongCharacter.message,
      NativeDesktopResult.missingSkills => NativeRefusal.missingSkills.message,
    };
    return NativeReturnPage._(
      title,
      'You can close this tab and go back to Kaname.',
    );
  }

  /// A verified approval attempts the fixed app link once. A refusal offers
  /// the link without opening it. Neither result proves the app received it.
  factory NativeReturnPage.phone({
    required String attemptId,
    required String code,
    String? name,
    NativeRefusal? refusal,
  }) {
    if (!_id.hasMatch(attemptId) ||
        !_code.hasMatch(code) ||
        (refusal == null ? !_valid(name) : name != null)) {
      return ended;
    }
    return NativeReturnPage._(
      refusal?.message ?? 'Approved as $name.',
      refusal == null
          ? 'Open Kaname to finish.'
          : 'Go back to Kaname to try again.',
      link:
          'io.github.sh1ny.kaname://signin/return?attempt=$attemptId&code=$code',
      refresh: refusal == null,
    );
  }

  /// A user-requested code appears only as text. Failed verification cannot
  /// produce an answer or a link into an application.
  factory NativeReturnPage.typed({
    String? name,
    String? code,
    NativeRefusal? refusal,
  }) {
    if (refusal != null && code == null && name == null) {
      return NativeReturnPage._(
        refusal.message,
        'In Kaname, press Cancel, then sign in again.',
      );
    }
    if (code == null || !_code.hasMatch(code)) return ended;
    if (refusal == null
        ? !_valid(name)
        : name != null ||
              !(refusal == NativeRefusal.wrongCharacter ||
                  refusal == NativeRefusal.missingSkills)) {
      return ended;
    }
    return NativeReturnPage._(
      refusal == null
          ? 'Approved as $name.'
          : '${refusal.message} Enter this code in Kaname, then try again there.',
      'Copy this code and enter it in the Kaname app that started this.',
      code: code,
    );
  }
}

const _style = '''$_geist
:root{color-scheme:light dark;--bg:#f7f6f3;--ink:#1d1b18;--secondary:#565149;--help:#635e55;--raised:#fff;--line:rgba(30,24,16,.15);--accent:#d98a2b;--on:#1d1206;--focus:#8a4c05}
@media (prefers-color-scheme: dark){:root{--bg:#0c0c0e;--ink:#e8e6e1;--secondary:#aaa69f;--help:#918d86;--raised:#18181c;--line:rgba(255,255,255,.12);--accent:#e9a14b;--on:#1a1206;--focus:#e9a14b}}
body{margin:0;padding:36px 24px 44px;background:var(--bg);color:var(--ink);font:14px/1.5 Geist,system-ui,sans-serif}
@media(max-width:600px){body{padding:28px 20px 36px}}
main{max-width:440px;margin:auto;display:grid;gap:12px;overflow-wrap:anywhere}
p{margin:0;text-wrap:pretty;color:var(--secondary)}
p:first-child{color:var(--ink);font:500 19px/1.2 Literata,Georgia,serif}
.help{font-size:12.5px;color:var(--help)}
a{display:grid;place-items:center;min-height:44px;background:var(--accent);color:var(--on);border-radius:999px;font:500 12.5px/1.45 Geist,system-ui,sans-serif;text-decoration:none}
a:focus-visible{outline:2px solid var(--focus);outline-offset:3px}
code{font:500 16px/1.5 ui-monospace,Consolas,monospace;padding:12px;border:1px solid var(--line);border-radius:8px;background:var(--raised);-webkit-user-select:all;user-select:all}
''';
