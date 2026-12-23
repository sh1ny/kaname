import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/logic/sharing_draft.dart';
import 'package:kaname_app/access_control/logic/sharing_rules.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';
import 'sharing_support.dart';

const skills = SharingKind.skills;
const required = SharingLevel.required;
const optional = SharingLevel.optional;
const never = SharingLevel.never;
const lost =
    "Kaname didn't answer, so it isn't clear whether the policy was saved.";

/// The usual policy with Skills as [level].
List<SharingRule> withSkills(SharingLevel level, [bool everyMember = false]) =>
    usualRules.replacing(ruleOf(skills, level, true, everyMember));

void main() {
  // POL11, POL18, POL21, POL22
  sharingTest('the review names each change and saves once', (t, r) async {
    await r.tap('Edit policy');
    r.focused('Edit the policy');
    expect(find.text('Changed'), findsNothing);
    await r.choose(SharingKind.values[3], optional);
    await r.tick(SharingKind.values[3], 'administrators');
    r.announced('Each member decides.');
    await r.press(find.byTooltip('Remove Data team'));
    r.focused('Add a group');
    expect(find.text('Changed'), findsNWidgets(2));
    r.announced("Your changes aren't saved yet.");
    r.fits();
    await r.tap('Review changes');
    r.focused('Cancel');
    expect(find.text('Save this policy?'), findsOneWidget);
    for (final line in [
      'Asked for: Optional. It was Never.',
      'Who may see it: Administrators. It was only the member.',
      'Who may see it: Administrators. It was Administrators and Data team.',
      "It becomes version 4 and applies at once. Nobody sees another member's "
          'data until members can agree.',
    ]) {
      expect(find.text(line), findsOneWidget);
    }
    expect(find.textContaining('Pilots have to allow'), findsNothing);
    r.fits();

    // Escape is Cancel, and leads back to the button that asked.
    await r.escape();
    r.focused('Review changes');
    await r.tap('Review changes');
    final answer = Completer<http.Response>();
    r.answers.add(() => answer.future);
    await t.tap(find.text('Save policy'));
    await t.pump();
    r.announced('Saving the policy');
    expect(find.text('Saving…'), findsOneWidget);
    await t.tap(find.text('Saving…'), warnIfMissed: false);
    await r.escape();
    expect(find.text('Save this policy?'), findsOneWidget);
    expect(r.saves, hasLength(1));
    expect(r.saves.single['base'], 3);
    answer.complete(saveIs(SharingSaveOutcome.saved, current: versionOf(4)));
    await t.pumpAndSettle();
    expect(find.text('Version 4, saved $versionTime'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    r
      ..announced('Saved. Version 4 is in use.')
      ..focused('Sharing policy');
    r.replies['sharingPolicyVersions'] = (_) => versionsAre([versionOf(4)]);
    await r.tap('Earlier versions');
    expect(find.text('Saved'), findsNothing);
  });

  // POL19, POL20
  sharingTest('the review warns when a Skills change stops permissions and not '
      'from Never', (t, r) async {
    await r.reviewSkills();
    expect(find.text('Pilots have to allow Skills again'), findsOneWidget);
    expect(find.text('Asked for: Optional. It was Required.'), findsOneWidget);
    await r.escape();
    await r.choose(skills, never);
    await r.tap('Review changes');
    expect(find.text('Kaname stops reading skills'), findsOneWidget);
    expect(find.text('Pilots have to allow Skills again'), findsNothing);
    expect(
      find.text('Who may see it: only the member. It was Administrators.'),
      findsOneWidget,
    );
    r.fits();
    await r.escape();

    SkillsWarning? warning(SharingLevel from, SharingLevel to) =>
        skillsWarning(sharingChanges(withSkills(from), withSkills(to)));
    expect(warning(optional, required), SkillsWarning.askedAgain);
    expect(warning(optional, never), SkillsWarning.stopped);
    expect(warning(never, required), isNull);
    expect(warning(never, optional), isNull);
    expect(
      skillsWarning(sharingChanges(null, withSkills(required))),
      isNull,
      reason: 'a first policy stops nothing',
    );
    expect(
      skillsWarning(
        sharingChanges(withSkills(required), withSkills(required, true)),
      ),
      isNull,
      reason: 'who may see it stops nothing',
    );
  });

  // POL13
  sharingTest('Never replaces the boxes and another level restores the ticks', (
    t,
    r,
  ) async {
    await r.tap('Edit policy');
    final box = find.byKey(const ValueKey((skills, 'administrators')));
    final every = find.byKey(const ValueKey((skills, 'every')));
    await r.tick(skills, 'every');
    await r.choose(skills, never);
    expect(box, findsNothing);
    r.announced(
      "Kaname doesn't read skills. Pilots can't read their own here either.",
    );
    final flags = t
        .getSemantics(r.level(skills, never))
        .getSemanticsData()
        .flagsCollection;
    expect(flags.isToggled, Tristate.isTrue);
    expect(flags.isButton, isTrue);
    expect(
      t.getSemantics(r.level(skills, required)).flagsCollection.isToggled,
      Tristate.isFalse,
    );
    await r.choose(skills, required);
    expect(box, findsOneWidget);
    expect(find.semantics.byLabel('Every member'), findsNothing);
    expect(_ticked(t, box), isTrue);
    expect(_ticked(t, every), isTrue);
    // Hidden ticks aren't sent.
    await r.choose(skills, never);
    await r.tap('Review changes');
    r.answers.add(
      () => saveIs(SharingSaveOutcome.saved, current: versionOf(4)),
    );
    await r.tap('Save policy');
    final rule = (r.saves.single['rules']! as List).last as Fields;
    expect(rule['administrators'], isFalse);
    expect(rule['everyMember'], isFalse);
  });

  // POL16
  sharingTest('an unchanged form sends nothing and says so', (t, r) async {
    await r.tap('Edit policy');
    await r.tap('Review changes');
    r
      ..announced('Nothing has changed, so there is nothing to save.')
      ..focused('Review changes');
    expect(find.text('Save this policy?'), findsNothing);
    await r.tick(skills, 'every');
    expect(find.textContaining('Nothing has changed'), findsNothing);
    await r.tick(skills, 'every');
    await r.tap('Cancel');
    expect(find.text('Discard your changes?'), findsNothing);
    r.focused('Edit policy');
    expect(r.saves, isEmpty);
  });

  // POL17
  sharingTest('Cancel asks first and starts on Keep editing', (t, r) async {
    await r.tap('Edit policy');
    await r.choose(skills, optional);
    await r.tap('Cancel');
    r.focused('Keep editing');
    expect(find.text('Discard your changes?'), findsOneWidget);
    expect(find.text('This only clears the form.'), findsOneWidget);
    r.fits();
    await r.escape();
    r.focused('Cancel');
    expect(find.text('Changed'), findsOneWidget);
    await r.tap('Cancel');
    await r.tap('Discard changes');
    r.focused('Edit policy');
    await r.tap('Edit policy');
    expect(find.text('Changed'), findsNothing);
  });

  // POL34
  sharingTest('unsaved changes are back after another page', (t, r) async {
    await r.reviewSkills();
    r.router.go('/');
    await t.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
    r.router.go(policyPage);
    await t.pumpAndSettle();
    r
      ..focused('Edit the policy')
      ..announced("Your changes aren't saved yet.");
    expect(find.text('Changed'), findsOneWidget);
    expect(find.text('Save this policy?'), findsNothing);
  });

  // POL14, POL15
  sharingTest('ticks survive further parts and a failed part, and equal names '
      'are numbered', (t, r) async {
    http.Response first() => groupsAre([
      groupOf('21', 'Data team', ordinal: 1, total: 2),
      groupOf('22', 'Data team', ordinal: 2, total: 2),
    ], 'more');
    r.replies['sharingPolicyGroups'] = (data) =>
        data['after'] == null ? first() : failure();
    await r.tap('Edit policy');
    final add = find.byKey(const ValueKey((skills, 'add')));
    await r.press(add);
    expect(find.text('Groups that may see Skills'), findsOneWidget);
    r.focused('Data team (1 of 2)');
    r.fits();
    await r.tap('Data team (2 of 2)');
    await r.tap('Show more');
    r
      ..announced("Kaname couldn't load the groups.")
      ..focused('Try again');
    expect(find.text('Data team (1 of 2)'), findsOneWidget);
    r.replies['sharingPolicyGroups'] = (data) {
      if (data['after'] == null) return first();
      expect(data['after'], 'more');
      return groupsAre([
        for (var i = 0; i < 20; i++) groupOf('${30 + i}', 'Wing $i'),
      ]);
    };
    await r.tap('Try again');
    r
      ..announced('20 more groups shown.')
      ..focused('Wing 0');
    for (var i = 0; i < 19; i++) {
      await r.tap('Wing $i');
    }
    // Twenty are chosen, so the others wait.
    await r.tap('Wing 19');
    await r.escape();
    expect(
      FocusManager.instance.primaryFocus,
      t
          .widget<ButtonStyleButton>(
            find.descendant(
              of: add,
              matching: find.bySubtype<ButtonStyleButton>(),
              matchRoot: true,
            ),
          )
          .focusNode,
    );
    expect(find.text('Data team (2 of 2)'), findsOneWidget);
    expect(find.text('Data team (1 of 2)'), findsNothing);
    expect(find.text('Wing 18'), findsOneWidget);
    expect(find.text('Wing 19'), findsNothing);
    r.fits();
    await r.press(add);
    expect(_ticked(t, find.byKey(const ValueKey('22'))), isTrue);
    expect(_ticked(t, find.byKey(const ValueKey('21'))), isFalse);
  });

  sharingTest('a Kaname without groups says who can make them', (t, r) async {
    r.replies['sharingPolicyGroups'] = (_) => groupsAre(const []);
    await r.tap('Edit policy');
    await r.press(find.byKey(const ValueKey((skills, 'add'))));
    expect(find.text('No groups yet'), findsOneWidget);
    expect(
      find.text('An admin can make groups in Groups and access.'),
      findsOneWidget,
    );
    r.focused('Done');
  });

  // POL23
  sharingTest(
    'a known failure keeps the review and offers Try again, and after an '
    'unconfirmed try says the first may still arrive',
    (t, r) async {
      await r.reviewSkills();
      r.answers.addAll([
        () => saveIs(SharingSaveOutcome.unavailable),
        () => failure(429),
        () => failure(500),
        () => saveIs(SharingSaveOutcome.unavailable),
      ]);
      await r.tap('Save policy');
      r
        ..announced("The policy wasn't saved.")
        ..focused('Try again')
        ..fits();
      expect(
        find.text('Asked for: Optional. It was Required.'),
        findsOneWidget,
      );
      await r.tap('Try again');
      expect(find.text("The policy wasn't saved."), findsOneWidget);
      await r.tap('Try again');
      expect(find.text(lost), findsOneWidget);
      await r.tap('Check');
      await r.tap('Save policy');
      r
        ..announced("The policy isn't saved yet.")
        ..focused('Try again');
      expect(
        find.text(
          'This try failed, but the first one may still arrive. Your changes '
          'are still here.',
        ),
        findsOneWidget,
      );
      expect(r.saves, hasLength(4));
      expect(r.saves.toSet().map((s) => '$s').toSet(), hasLength(1));
      await r.tap('Cancel');
      r.focused('Review changes');
      expect(find.text('Changed'), findsOneWidget);
    },
  );

  // POL24, POL25
  sharingTest('Check tells saved, not saved yet and changed apart and the form '
      'stays closed until then', (t, r) async {
    await r.reviewSkills();
    r.answers.add(failure);
    await r.tap('Save policy');
    r
      ..announced(lost)
      ..focused('Check')
      ..fits();
    // A failed check changes nothing.
    final working = r.replies['sharingPolicy']!;
    r.replies['sharingPolicy'] = (_) => failure();
    await r.tap('Check');
    r.focused('Check');
    await r.tap('Close');
    r.focused('Check');
    for (final label in ['Review changes', 'Cancel']) {
      expect(t.widget<ButtonStyleButton>(r.button(label)).enabled, isFalse);
    }
    final before = r.container.read(sharingDraftProvider) as SharingDraft;
    await r.choose(skills, required);
    await r.tick(skills, 'every');
    final after = r.container.read(sharingDraftProvider) as SharingDraft;
    expect(after.rules, same(before.rules));
    r.fits();
    r.replies['sharingPolicy'] = working;
    await r.tap('Check');
    r
      ..announced("Checked. The policy isn't saved yet.")
      ..focused('Save policy');

    r.answers.add(failure);
    await r.tap('Save policy');
    r.current = versionOf(4, withSkills(optional));
    await r.tap('Check');
    r
      ..announced('Checked. The policy was saved.')
      ..focused('Sharing policy');
    expect(find.text('Version 4, saved $versionTime'), findsOneWidget);

    await r.tap('Edit policy');
    await r.choose(skills, never);
    await r.tap('Review changes');
    r.answers.add(failure);
    await r.tap('Save policy');
    r.current = versionOf(5, withSkills(required));
    await r.tap('Check');
    r.focused('Keep my changes');
    expect(find.text('The policy has changed'), findsOneWidget);
  });

  sharingTest('Check says not saved yet and the same save can be sent again', (
    t,
    r,
  ) async {
    await r.reviewSkills();
    r.answers.addAll([
      failure,
      () => saveIs(
        SharingSaveOutcome.saved,
        current: versionOf(4, withSkills(optional)),
      ),
    ]);
    await r.tap('Save policy');
    await r.tap('Check');
    expect(
      find.text(
        'The first try may still arrive. You can save again, and it counts '
        'only once.',
      ),
      findsOneWidget,
    );
    expect(find.text('Pilots have to allow Skills again'), findsOneWidget);
    await r.tap('Save policy');
    expect('${r.saves.first}', '${r.saves.last}');
    expect(find.text('Saved'), findsOneWidget);
  });

  // POL26
  sharingTest('a newer version can be opened or reviewed against', (
    t,
    r,
  ) async {
    http.Response newer() => saveIs(
      SharingSaveOutcome.changed,
      current: versionOf(4, withSkills(required, true)),
    );
    await r.reviewSkills();
    r.answers.addAll([newer, newer]);
    await r.tap('Save policy');
    r
      ..announced('The policy has changed')
      ..focused('Keep my changes')
      ..fits();
    expect(
      find.text("Version 4 is in use now, and it's different from yours."),
      findsOneWidget,
    );
    await r.tap('Keep my changes');
    expect(find.text('Compared with version 4:'), findsOneWidget);
    expect(
      find.text(
        'Who may see it: Administrators. It was Administrators and every '
        'member.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('It becomes version 5'), findsOneWidget);
    await r.tap('Save policy');
    expect(r.saves.last['base'], 4);
    await r.tap('Open the new version');
    expect(find.text('Version 4, saved $versionTime'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    r.focused('Sharing policy');
    await r.tap('Edit policy');
    expect(find.text('Changed'), findsNothing);
  });

  for (final reads in ['before', 'after']) {
    sharingTest('a save answered late never hides a newer version: the page '
        'read ends $reads it', (t, r) async {
      final saved = Completer<http.Response>();
      await r.reviewSkills();
      r.answers.add(() => saved.future);
      await t.tap(find.text('Save policy'));
      await t.pump();
      r.router.go('/');
      await t.pumpAndSettle();
      r.current = versionOf(5, withSkills(never));
      final page = Completer<http.Response>();
      if (reads == 'after') r.replies['sharingPolicy'] = (_) => page.future;
      r.router.go(policyPage);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      saved.complete(
        saveIs(
          SharingSaveOutcome.saved,
          current: versionOf(4, withSkills(optional)),
        ),
      );
      await t.pump();
      page.complete(policyIs(r.current));
      await t.pumpAndSettle();
      expect(find.text('Version 5, saved $versionTime'), findsOneWidget);
      expect(find.text('Saved'), findsNothing);
    });
  }

  for (final kept in [true, false]) {
    sharingTest(
      'changes dropped after a conflict leave the version in use on '
      'the page: kept=$kept',
      policy: () => null,
      (t, r) async {
        await r.tap('Make a policy');
        await r.choose(skills, optional);
        await r.tap('Review changes');
        r.answers.add(
          () => saveIs(SharingSaveOutcome.changed, current: versionOf(1)),
        );
        await r.tap('Save policy');
        if (kept) await r.tap('Keep my changes');
        await r.escape();
        await r.tap('Cancel');
        await r.tap('Discard changes');
        expect(find.text('Version 1, saved $versionTime'), findsOneWidget);
        expect(find.text('No sharing policy yet'), findsNothing);
        expect(find.text('Saved'), findsNothing);
      },
    );
  }

  for (final reads in ['before', 'after']) {
    sharingTest('a conflict answered late names the newest version: the page '
        'read ends $reads it', (t, r) async {
      final changed = Completer<http.Response>();
      await r.reviewSkills();
      r.answers.add(() => changed.future);
      await t.tap(find.text('Save policy'));
      await t.pump();
      r.router.go('/');
      await t.pumpAndSettle();
      r.current = versionOf(5, withSkills(never));
      final page = Completer<http.Response>();
      if (reads == 'after') r.replies['sharingPolicy'] = (_) => page.future;
      r.router.go(policyPage);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      changed.complete(
        saveIs(SharingSaveOutcome.changed, current: versionOf(4)),
      );
      await t.pump();
      page.complete(policyIs(r.current));
      await t.pumpAndSettle();
      await r.tap('Keep my changes');
      expect(find.text('Asked for: Optional. It was Never.'), findsOneWidget);
      r.answers.add(
        () => saveIs(
          SharingSaveOutcome.saved,
          current: versionOf(6, withSkills(optional)),
        ),
      );
      await r.tap('Save policy');
      expect(r.saves.last['base'], 5);
    });
  }

  for (final reads in ['before', 'after']) {
    sharingTest('a Check answered late names the newest version: the page read '
        'ends $reads it', (t, r) async {
      await r.reviewSkills();
      r.answers.add(failure);
      await r.tap('Save policy');
      r.router.go('/');
      await t.pumpAndSettle();
      final page = Completer<http.Response>();
      final check = Completer<http.Response>();
      final asked = [page, check];
      http.Response newest() => policyIs(versionOf(5, withSkills(never)));
      r.replies['sharingPolicy'] = (_) =>
          asked.isEmpty ? newest() : asked.removeAt(0).future;
      r.router.go(policyPage);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.ensureVisible(find.text('Check'));
      await t.pump();
      await t.tap(find.text('Check'));
      await t.pump();
      expect(asked, isEmpty);
      final older = policyIs(versionOf(4));
      if (reads == 'before') {
        page.complete(newest());
        await t.pump();
        check.complete(older);
      } else {
        check.complete(older);
        await t.pump();
        page.complete(newest());
      }
      await t.pumpAndSettle();
      await r.tap('Keep my changes');
      expect(find.text('Asked for: Optional. It was Never.'), findsOneWidget);
      r.answers.add(
        () => saveIs(
          SharingSaveOutcome.saved,
          current: versionOf(6, withSkills(optional)),
        ),
      );
      await r.tap('Save policy');
      expect(r.saves.last['base'], 5);
    });
  }

  // POL24, POL26
  for (final mine in [true, false]) {
    sharingTest('a newer version read after Check found the old one replaces '
        '"not saved yet": saved=$mine', (t, r) async {
      await r.reviewSkills();
      r.answers.add(failure);
      await r.tap('Save policy');
      r.router.go('/');
      await t.pumpAndSettle();
      final page = Completer<http.Response>();
      final asked = [page.future, Future.value(policyIs(versionOf(3)))];
      r.replies['sharingPolicy'] = (_) => asked.removeAt(0);
      r.router.go(policyPage);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await r.tap('Check');
      expect(asked, isEmpty);
      r.announced("Checked. The policy isn't saved yet.");
      page.complete(
        policyIs(versionOf(5, withSkills(mine ? optional : never))),
      );
      await t.pumpAndSettle();
      if (mine) {
        r.announced('Checked. The policy was saved.');
        expect(find.text('Version 5, saved $versionTime'), findsOneWidget);
      } else {
        expect(find.text('The policy has changed'), findsOneWidget);
        await r.tap('Keep my changes');
        expect(find.text('Asked for: Optional. It was Never.'), findsOneWidget);
      }
    });
  }

  // POL27
  sharingTest('an archived group leaves the form and is named', (t, r) async {
    await r.tap('Edit policy');
    await r.press(find.byKey(const ValueKey((skills, 'add'))));
    await r.tap('Fitting managers');
    await r.tap('Done');
    await r.tap('Review changes');
    expect(
      find.text(
        'Who may see it: Administrators and Fitting managers. '
        'It was Administrators.',
      ),
      findsOneWidget,
    );
    r.answers.add(
      () => saveIs(
        SharingSaveOutcome.refused,
        faults: {
          skills: [fitting],
        },
      ),
    );
    await r.tap('Save policy');
    const gone =
        "Fitting managers was archived, so it's no longer in your changes.";
    r
      ..announced(gone)
      ..focused(gone);
    expect(
      find.text('This try saved nothing. Look at Skills, then review again.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Remove Fitting managers'), findsNothing);
    r.fits();
  });

  sharingTest('a group that replaces an archived one of the same name is told '
      'apart in the review', (t, r) async {
    const membership = SharingKind.memberStateAndGroups;
    const added = '14';
    r.replies['sharingPolicyGroups'] = (_) =>
        groupsAre([groupOf(added, 'Data team')]);
    await r.tap('Edit policy');
    await r.choose(skills, optional);
    await r.tap('Review changes');
    r.answers.add(
      () => saveIs(
        SharingSaveOutcome.refused,
        faults: {
          membership: [dataTeam],
        },
      ),
    );
    await r.tap('Save policy');
    await r.press(find.byKey(const ValueKey((membership, 'add'))));
    await r.tap('Data team');
    await r.tap('Done');
    await r.tap('Review changes');
    expect(
      find.text(
        'Who may see it: Administrators and Data team. '
        'It was Administrators and Data team (archived).',
      ),
      findsOneWidget,
    );
  });

  // POL5, POL27
  for (final reads in ['before', 'after']) {
    sharingTest('a group archived before the save stays archived after the '
        'changes are dropped: the page read ends $reads the save', (
      t,
      r,
    ) async {
      const membership = SharingKind.memberStateAndGroups;
      final refused = saveIs(
        SharingSaveOutcome.refused,
        faults: {
          membership: [dataTeam],
        },
      );
      await r.reviewSkills();
      if (reads == 'before') {
        r.answers.add(() => refused);
        await r.tap('Save policy');
      } else {
        final saved = Completer<http.Response>();
        r.answers.add(() => saved.future);
        await t.tap(find.text('Save policy'));
        await t.pump();
        r.router.go('/');
        await t.pumpAndSettle();
        // This read began before the group was archived.
        final page = Completer<http.Response>();
        r.replies['sharingPolicy'] = (_) => page.future;
        r.router.go(policyPage);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        saved.complete(refused);
        await t.pump();
        page.complete(policyIs(r.current));
        await t.pumpAndSettle();
      }
      await r.tap('Cancel');
      await r.tap('Discard changes');
      expect(find.text('archived'), findsOneWidget);
      await r.tap('Edit policy');
      expect(find.byTooltip('Remove Data team'), findsNothing);
    });
  }

  // POL9
  sharingTest('losing the right clears the form, the review and the draft', (
    t,
    r,
  ) async {
    await r.reviewSkills();
    r
      ..managesPolicy = false
      ..answers.add(() => saveIs(SharingSaveOutcome.denied));
    await r.tap('Save policy');
    expect(find.text("You can't open this page any more"), findsOneWidget);
    expect(find.text('Save this policy?'), findsNothing);
    expect(find.text('Edit the policy'), findsNothing);
    expect(r.container.read(sharingDraftProvider), isA<SharingIdle>());
  });

  for (final asks in ['the save', 'Check']) {
    sharingTest('the changes go when $asks is denied and access stays '
        'unconfirmed', (t, r) async {
      await r.reviewSkills();
      if (asks == 'Check') {
        r.answers.add(failure);
        await r.tap('Save policy');
      } else {
        r.answers.add(() => saveIs(SharingSaveOutcome.denied));
      }
      final working = r.replies['sharingPolicy']!;
      r.replies['sharingPolicy'] = (_) => denied();
      r.replies['summary'] = (_) => failure();
      await r.tap(asks == 'Check' ? 'Check' : 'Save policy');
      expect(
        r.container.read(connectedAccessProvider),
        isA<AccessUnavailable>(),
      );
      // The right is back before anyone could confirm that it was gone.
      r.replies['sharingPolicy'] = working;
      r.replies['summary'] = (_) => r.summary();
      await r.container.read(connectedAccessProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text('Edit policy'), findsOneWidget);
      expect(find.text('Edit the policy'), findsNothing);
    });
  }

  testWidgets('a right lost on another page takes the draft along', (t) async {
    final r = SharingRig(t)..current = versionOf(3);
    await r.open(policyPage, () async {
      await r.reviewSkills();
      r.router.go('/');
      await t.pumpAndSettle();
      final access = r.container.read(connectedAccessProvider.notifier);
      r.managesPolicy = false;
      await access.refresh();
      await t.pumpAndSettle();
      r.managesPolicy = true;
      await access.refresh();
      await t.pumpAndSettle();
      r.router.go(policyPage);
      await t.pumpAndSettle();
      expect(find.text('Edit policy'), findsOneWidget);
      expect(find.text('Edit the policy'), findsNothing);
    });
  });

  testWidgets('a lost right takes the draft along when the account does not '
      'load', (t) async {
    final r = SharingRig(t)..current = versionOf(3);
    final server = r.web().server;
    r
      ..admin = false
      ..allowed = false;
    await r.open(policyPage, () async {
      await r.reviewSkills();
      final access = r.container.read(connectedAccessProvider.notifier);
      const viewer = '/auth/esi/viewer';
      final reads = server.to(viewer).length;
      server.viewerDown = true;
      r.managesPolicy = false;
      await access.refresh();
      await t.pumpAndSettle();
      expect(server.to(viewer), hasLength(reads + 1));
      expect(r.container.read(sharingDraftProvider), isA<SharingIdle>());
      server.viewerDown = false;
      r.managesPolicy = true;
      await access.refresh();
      await t.pumpAndSettle();
      expect(find.text('Edit policy'), findsOneWidget);
      expect(find.text('Edit the policy'), findsNothing);
    });
  });

  testWidgets(
    'a lost right takes the draft along when the app is hidden before '
    'the account answers',
    (t) async {
      final r = SharingRig(t)..current = versionOf(3);
      final server = r.web().server;
      r
        ..admin = false
        ..allowed = false;
      await r.open(policyPage, () async {
        await r.reviewSkills();
        final access = r.container.read(connectedAccessProvider.notifier);
        final held = server.holdViewer = Completer<void>();
        final arrived = Completer<void>();
        server.viewerArrived = arrived.complete;
        r.managesPolicy = false;
        unawaited(access.refresh());
        await t.pump();
        await t.pump();
        expect(arrived.isCompleted, isTrue);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await t.pump();
        server
          ..holdViewer = null
          ..viewerArrived = null;
        r.managesPolicy = true;
        held.complete();
        await t.pumpAndSettle();
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(find.text('Edit policy'), findsOneWidget);
        expect(find.text('Edit the policy'), findsNothing);
      });
    },
  );

  // POL34
  sharingTest('an action refused elsewhere keeps unsaved changes', (
    t,
    r,
  ) async {
    await r.reviewSkills();
    r.router.go('/');
    await t.pumpAndSettle();
    final access = r.container.read(connectedAccessProvider.notifier);
    access.refuse(r.container.read(connectedAccessProvider) as AccessReady);
    await t.pumpAndSettle();
    r.router.go(policyPage);
    await t.pumpAndSettle();
    expect(find.text('Edit the policy'), findsOneWidget);
    expect(find.text("Your changes aren't saved yet."), findsOneWidget);
  });

  // POL34
  sharingTest('a confirmed recheck keeps unsaved changes', (t, r) async {
    await r.tap('Edit policy');
    await r.choose(skills, optional);
    final late = Completer<http.Response>();
    r.replies['summary'] = (_) => late.future;
    unawaited(r.container.read(connectedAccessProvider.notifier).refresh());
    await t.pump();
    late.complete(r.summary());
    await t.pumpAndSettle();
    expect(find.text('Edit the policy'), findsOneWidget);
    expect(find.text('Changed'), findsOneWidget);
    expect(find.text("Your changes aren't saved yet."), findsOneWidget);
  });
}

bool _ticked(WidgetTester t, Finder box) =>
    t.getSemantics(box).flagsCollection.isChecked.name == 'isTrue';
