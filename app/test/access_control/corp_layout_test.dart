import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';

void main() {
  for (final dark in [true, false]) {
    for (final phone in [true, false]) {
      testWidgets(
        'long names and failed images fit both themes at phone width and large text: dark=$dark phone=$phone',
        (t) async {
          final r = CorpRig(t)
            ..dark = dark
            ..textScale = 2
            ..surface = phone ? const Size(390, 844) : const Size(1280, 920);
          final group = 'W' * 64;
          const name = 'Wandering Pilot Olkan Liss';
          r.replies['groupIndex'] = (_) =>
              pageOf([groupRow('8', group, count: 1, managers: 1)]);
          r.replies['groupPeople'] = (q) => peopleOf([
            person(
              q['role'] == 'member' ? name : 'Orrin',
              own: q['role'] == 'manager',
              state: 'none',
            ),
          ]);
          r.replies['groupSearch'] = (_) => found([
            hit(
              'A wandering duplicate',
              number: 1,
              main: 'Another exceptionally big name',
              status: 'none',
            ),
          ]);
          await r.open(corp, () async {
            await r.tap(group);
            expect(r.location.toString(), detail);
            expect(find.text(group), phone ? findsNothing : findsOneWidget);
            expect(find.bySemanticsLabel(group), findsOneWidget);
            await t.scrollUntilVisible(
              find.text(name),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pumpAndSettle();
            expect(r.pictures, isNotEmpty);
            expect(
              t.getRect(find.text(name)).right,
              lessThanOrEqualTo(r.surface.width),
            );
            await t.ensureVisible(find.text('Remove').first);
            await t.pumpAndSettle();
            await t.tap(find.text('Remove').first);
            await t.pumpAndSettle();
            expect(find.text('Remove $name from $group?'), findsOneWidget);
            await r.tap('Cancel');
            expect(r.sent('groupAssignment'), isEmpty);
            await t.scrollUntilVisible(
              find.byType(EditableText),
              -150,
              scrollable: find.byType(Scrollable).first,
            );
            await t.pumpAndSettle();
            await t.enterText(find.byType(EditableText).first, 'wan');
            await t.pump(const Duration(milliseconds: 300));
            await t.pumpAndSettle();
            await t.ensureVisible(find.text('Add'));
            await t.pumpAndSettle();
            expect(find.text('Add').hitTestable(), findsOneWidget);
            expect(
              find.bySemanticsLabel(
                RegExp(
                  '^Add A wandering duplicate, alt of Another exceptionally big name, neither member nor guest, 1 of 2',
                ),
              ),
              findsOneWidget,
            );
          });
        },
      );
    }
  }
  testWidgets(
    'phone puts members before rights and managers and group edits last',
    (t) async {
      final r = CorpRig(t)..surface = const Size(390, 844);
      await r.open(detail, () async {
        expect(find.text('Back to Groups and access'), findsOneWidget);
        expect(find.text('Data team'), findsNothing);
        final scroll = find.byType(Scrollable).first;
        var previous = double.negativeInfinity;
        for (final label in [
          'Members',
          'What this group may do',
          'Managers',
          'Rename',
          'Archive group',
        ]) {
          final item = find.text(label);
          await t.scrollUntilVisible(item, 100, scrollable: scroll);
          await t.pumpAndSettle();
          // The preceding section can be outside the sliver viewport now.
          final y =
              t.state<ScrollableState>(scroll).position.pixels +
              t.getTopLeft(item).dy;
          expect(y, greaterThan(previous), reason: label);
          previous = y;
        }
        await r.tap('Archive group');
        expect(find.text('Archive Data team?'), findsOneWidget);
        final submit = find.widgetWithText(FilledButton, 'Archive group');
        final cancel = find.widgetWithText(OutlinedButton, 'Cancel');
        expect(t.getSize(submit).height, greaterThanOrEqualTo(48));
        expect(t.getBottomLeft(cancel).dy, lessThan(t.getTopLeft(submit).dy));
        expect(submit.hitTestable(), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(
          Focus.of(t.element(find.text('Archive group'))).hasFocus,
          isTrue,
        );
      });
    },
  );
  testWidgets(
    'focus and spoken state follow the current action without leaking identifiers: failures and recovery',
    (t) async {
      final r = CorpRig(t);
      final loading = Completer<http.Response>();
      r.replies['groupPeople'] = (q) =>
          q['role'] == 'member' ? loading.future : peopleOf([]);
      await r.open(detail, () async {
        bool live(String label) => t
            .getSemantics(find.bySemanticsLabel(label))
            .flagsCollection
            .isLiveRegion;
        expect(live('Loading members'), isTrue);
        loading.complete(failure());
        await t.pumpAndSettle();
        expect(live("Kaname couldn't load the members."), isTrue);
        r.replies.remove('groupPeople');
        await r.tap('Try again');
        expect(Focus.of(t.element(find.text('Members'))).hasFocus, isTrue);
        r.replies['groupSearch'] = (_) => failure();
        await r.typeName('Pil');
        expect(live("Kaname couldn't search."), isTrue);
        expect(
          t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
          isTrue,
        );
        final choice = Completer<http.Response>();
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies['groupAssignment'] = (_) => choice.future;
        await r.tap('Try again');
        expect(live('1 person found.'), isTrue);
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        expect(Focus.of(t.element(find.text('Add'))).hasFocus, isTrue);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(live('Adding Pilot.'), isTrue);
        expect(
          find.bySemanticsLabel(
            RegExp('choice-Pilot|remove-First|$viewerId|111'),
          ),
          findsNothing,
        );
        choice.complete(changed(row: person('Pilot'), inserted: true));
        await t.pumpAndSettle();
        expect(
          t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
          isTrue,
        );
        expect(find.text('Undo'), findsOneWidget);
      });
    },
  );
  testWidgets(
    'focus and spoken state follow the current action without leaking identifiers: keyboard dismissal and protected semantics',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupIndex'] = (_) =>
          pageOf([groupRow('8', 'Administrators', count: 2, protected: true)]);
      r.replies['groupPeople'] = (_) =>
          peopleOf([person('Pilot'), person('Manager')]);
      await r.open(detail, () async {
        for (final right in [
          'Manage groups and access',
          'Manage static data',
          'See the health of this install',
          'See EVE request totals',
        ]) {
          final flags = t.getSemantics(find.text(right)).flagsCollection;
          expect(flags.isChecked, CheckedState.isTrue);
          expect(flags.isEnabled, Tristate.isFalse);
        }
        await r.tap('Remove');
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(find.text('Cancel'), findsNothing);
        expect(r.sent('groupAssignment'), isEmpty);
        expect(Focus.of(t.element(find.text('Remove').last)).hasFocus, isTrue);
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
        expect(find.text('Cancel'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(find.text('Cancel'), findsNothing);
        expect(r.sent('groupAssignment'), isEmpty);
      });
    },
  );
}
