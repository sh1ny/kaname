import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/account_destination.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';

final class _Holder implements DesktopAccount {
  @override
  String? clientId;
  @override
  AccountPilot? get pilot => _skills == null
      ? null
      : AccountPilot(
          characterId: '4',
          name: 'Local Pilot',
          holder: 'solo',
          desktopSkills: _skills!,
        );
  DesktopSkills? _skills;
  var result = DesktopRegistrationResult.saved;
  var cancellations = 0;
  var authorizations = 0;
  var disabled = false;
  final browser = Completer<AccountNotice>();
  final reading = Completer<SkillsRead>();

  @override
  DesktopRegistrationResult configure(String value) {
    if (result == DesktopRegistrationResult.saved) clientId = value;
    return result;
  }

  @override
  void cancel() {
    cancellations++;
    if (!browser.isCompleted) browser.complete(AccountNotice.cancelled);
  }

  @override
  Future<AccountNotice> identify() => browser.future;

  @override
  Future<AccountNotice> authorizeSkills({SavedTakeSource? source}) async {
    authorizations++;
    _skills = DesktopSkills.authorized;
    return AccountNotice.none;
  }

  @override
  Future<AccountNotice> disableSkills() async {
    disabled = true;
    _skills = DesktopSkills.notAllowed;
    return AccountNotice.none;
  }

  @override
  Future<SkillsRead> skills() async {
    final answer = await reading.future;
    if (answer.$1 == AccountNotice.reauthorize) {
      _skills = DesktopSkills.reauthorize;
    }
    return answer;
  }

  @override
  Never noSuchMethod(Invocation invocation) =>
      fail('Unexpected desktop operation: ${invocation.memberName}');
}

Future<ShellHarness> _open(
  WidgetTester tester,
  _Holder holder, {
  String location = '/settings#account',
}) => pumpShell(
  tester,
  location: location,
  size: const Size(1440, 900),
  extraOverrides: [
    desktopHolderSupportedProvider.overrideWithValue(true),
    desktopAccountProvider.overrideWith((_) async => holder),
  ],
);

Finder get _registration => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      widget.decoration?.labelText == 'Native SSO client ID',
);

Future<void> _press(WidgetTester tester, String label) async {
  final action = find.text(label);
  await tester.ensureVisible(action);
  await tester.tap(action);
  await tester.pump();
}

void main() {
  testWidgets('A disabled solo pilot can authorize skills again', (
    tester,
  ) async {
    final holder = _Holder()
      ..clientId = 'installed-id'
      .._skills = DesktopSkills.authorized;
    await _open(tester, holder);
    expect(find.text('Allow and authorize solo skills'), findsNothing);
    await _press(tester, 'Disable solo skills');
    await tester.pumpAndSettle();
    expect(holder.disabled, isTrue);
    expect(find.text('Read skills in solo mode'), findsNothing);
    expect(find.text('Disable solo skills'), findsNothing);
    await _press(tester, 'Allow and authorize solo skills');
    expect(holder.authorizations, 1);
  });

  for (final reopened in [false, true]) {
    testWidgets(
      'A ${reopened ? 'reopened' : 'running'} desktop can recover from EVE rejecting its grant',
      (tester) async {
        final holder = _Holder()
          ..clientId = 'installed-id'
          .._skills = DesktopSkills.authorized;
        await _open(tester, holder);
        if (reopened) {
          await tester.pumpWidget(const SizedBox.shrink());
          await _open(tester, holder);
        }
        await _press(tester, 'Read skills in solo mode');
        holder.reading.complete((AccountNotice.reauthorize, null, null));
        await tester.pumpAndSettle();
        expect(
          find.text('Authorize skills access again before reading skills.'),
          findsOne,
        );
        expect(find.textContaining("Skills aren't allowed yet"), findsNothing);
        expect(find.text('Read skills in solo mode'), findsNothing);
        expect(find.text('Disable solo skills'), findsOne);
        if (reopened) {
          await _press(tester, 'Disable solo skills');
          await tester.pumpAndSettle();
          expect(holder.disabled, isTrue);
        }
        await _press(tester, 'Allow and authorize solo skills');
        await tester.pumpAndSettle();
        expect(holder.authorizations, 1);
        expect(find.text('Read skills in solo mode'), findsOne);
      },
    );
  }

  testWidgets('A standalone desktop pilot opens their old account bookmark', (
    tester,
  ) async {
    final shell = await _open(tester, _Holder());
    expect(
      shell.router.routeInformationProvider.value.uri.path,
      thisComputerPath,
    );
    expect(find.text('Save the client ID first.'), findsOne);
    expect(find.text('Sign in with EVE Online'), findsNothing);
  });

  testWidgets('An approval or a solo skills read is pending', (tester) async {
    final holder = _Holder()
      ..clientId = 'installed-id'
      .._skills = DesktopSkills.authorized;
    await _open(tester, holder);
    await _press(tester, 'Sign in on this device');
    expect(find.text('Approve in your browser, then return here.'), findsOne);
    expect(find.text('Cancel'), findsOne);
    expect(tester.widget<TextField>(_registration).enabled, false);
    await _press(tester, 'Cancel');
    await tester.pumpAndSettle();
    expect(holder.cancellations, 1);

    await _press(tester, 'Read skills in solo mode');
    expect(
      find.text('Reading skills from EVE Online. Wait until it has finished.'),
      findsOne,
    );
    expect(find.text('Cancel'), findsNothing);
    expect(tester.widget<TextField>(_registration).enabled, false);
    holder.reading.complete((AccountNotice.none, (count: 2, totalSp: 3), null));
    await tester.pumpAndSettle();
    expect(find.text('2 skills, 3 skill points'), findsOne);
    expect(holder.cancellations, 1);
  });

  testWidgets(
    'An invalid or in-use client ID keeps the entered value selected',
    (tester) async {
      final holder = _Holder()..clientId = 'original';
      await _open(tester, holder);
      final field = _registration;
      for (final (result, hint) in const [
        (DesktopRegistrationResult.invalid, "This can't be a client ID."),
        (
          DesktopRegistrationResult.inUse,
          'A character on this computer still uses the saved client ID.',
        ),
        (
          DesktopRegistrationResult.unconfirmed,
          "Kaname couldn't save the client ID on this computer.",
        ),
      ]) {
        holder.result = result;
        await tester.enterText(field, 'typed-value');
        await _press(tester, 'Save client ID');
        await tester.pumpAndSettle();
        final value = tester.widget<TextField>(field).controller!.value;
        expect(value.selection.textInside(value.text), 'typed-value');
        expect(find.textContaining(hint), findsOne);
        expect(find.text('Saved on this computer'), findsNothing);
        expect(holder.clientId, 'original');
      }
    },
  );

  testWidgets(
    'The registration handoff succeeds without starting an approval',
    (tester) async {
      final holder = _Holder();
      final shell = await _open(tester, holder, location: settingsPath);
      shell.router.go(
        thisComputerPath,
        extra: EveRegistrationEntry.characterDetails,
      );
      await tester.pumpAndSettle();
      final field = _registration;
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.enterText(field, 'new-registration');
      await _press(tester, 'Save client ID');
      await tester.pumpAndSettle();
      expect(find.text('Saved on this computer'), findsOne);
      expect(
        shell.router.routeInformationProvider.value.uri.path,
        thisComputerPath,
      );
      expect(
        find.text('Approve in your browser, then return here.'),
        findsNothing,
      );
      expect(find.text('Open Account and characters'), findsOne);
    },
  );
}
