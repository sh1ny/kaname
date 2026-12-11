import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:kaname_server/src/esi/closing_page.dart';
import 'package:kaname_server/src/esi/sso_held_outcomes.dart';
import 'package:test/test.dart';

/// The text between the page's data block tags, parsed as the script does.
Map<String, Object?> dataOf(String html) {
  final block = RegExp(
    r'<script type="application/json" id="kaname-data">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  expect(block, isNotNull);
  return jsonDecode(block!.group(1)!) as Map<String, Object?>;
}

void main() {
  const hostile = '/a?x=</script><b>&y=1#\u2028\u2029"\\';

  test('an address with markup', () {
    final html = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.signedIn,
      name: 'Pilot',
      returnTo: hostile,
      sessionRef: 'r' * 32,
    );
    // The address is data: it round-trips exactly through the block.
    expect(dataOf(html)['returnTo'], hostile);
    // Nothing in it can end the element, open markup or break the line.
    final block = RegExp(
      r'<script type="application/json" id="kaname-data">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html)!.group(1)!;
    for (final char in ['<', '>', '&', '\u2028', '\u2029']) {
      expect(block.contains(char), isFalse, reason: 'U+${char.codeUnitAt(0)}');
    }
    // Only the page's own two script elements exist.
    expect('</script>'.allMatches(html), hasLength(2));
    expect(html.contains('<b>'), isFalse);
  });

  test('the character name is escaped text', () {
    final html = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.signedIn,
      name: 'Synthetic <Pilot> & "Co"',
      returnTo: '/',
      sessionRef: 'r' * 32,
    );
    expect(html.contains('<Pilot>'), isFalse);
    expect(html, contains('Synthetic &lt;Pilot&gt; &amp; "Co"'));
    expect(dataOf(html)['name'], 'Synthetic <Pilot> & "Co"');
  });

  test('the granted page names the character as escaped text', () {
    final html = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.granted,
      name: 'Synthetic <Pilot> & "Co"',
    );
    final visible = RegExp(r'<main[^>]*>(.*?)</main>').firstMatch(html)!;
    expect(visible.group(1), contains('Synthetic &lt;Pilot&gt; &amp; "Co"'));
    expect(visible.group(1), contains('You can close this tab.'));
  });

  test('every settled refusal names the escaped character and closes', () {
    for (final outcome in [
      SsoOutcomeKind.notGranted,
      SsoOutcomeKind.notLinked,
      SsoOutcomeKind.onAnotherAccount,
      SsoOutcomeKind.ownershipChanged,
    ]) {
      final html = ClosingPage.render(
        notice: 'n',
        outcome: outcome,
        name: 'Synthetic <Pilot> & "Co"',
      );
      final visible = RegExp(r'<main[^>]*>(.*?)</main>').firstMatch(html)!;
      final reason = outcome.name;
      expect(
        visible.group(1),
        contains('Synthetic &lt;Pilot&gt; &amp; "Co"'),
        reason: reason,
      );
      expect(visible.group(1), isNot(contains('<Pilot>')), reason: reason);
      expect(
        visible.group(1),
        contains('You can close this tab.'),
        reason: reason,
      );
    }
  });

  test('the CSP hash equals the served script', () {
    final html = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.signedIn,
      name: 'Pilot',
      returnTo: '/',
      sessionRef: 'r' * 32,
    );
    final served = RegExp(
      r'</script><script>(.*?)</script></html>$',
      dotAll: true,
    ).firstMatch(html)!.group(1)!;
    final hash = base64.encode(sha256.convert(utf8.encode(served)).bytes);
    expect(ClosingPage.contentSecurityPolicy, contains("'sha256-$hash'"));
    expect(
      ClosingPage.contentSecurityPolicy,
      allOf(contains("default-src 'none'"), contains("frame-ancestors 'none'")),
    );
  });

  test('only a sign-in success carries a return address and landing', () {
    final granted = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.cancelled,
    );
    final data = dataOf(granted);
    expect(data.keys, unorderedEquals(['notice', 'outcome']));
    expect(data['outcome'], 'cancelled');
    expect(dataOf(ClosingPage.render(notice: 'n'))['outcome'], 'busy');
  });

  test('an unconfirmed write carries its outcome and never navigates', () {
    final html = ClosingPage.render(
      notice: 'n',
      outcome: SsoOutcomeKind.unconfirmed,
    );
    final data = dataOf(html);
    expect(data['outcome'], 'unconfirmed');
    expect(data.containsKey('returnTo'), isFalse);
    expect(data.containsKey('sessionRef'), isFalse);
  });
}
