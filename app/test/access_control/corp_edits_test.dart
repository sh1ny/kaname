import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/ui/sharing_parts.dart';
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';

const _grant = 'static-data.admin',
    _right = 'Manage static data',
    _archive = 'Archive group';
http.Response _ok([String? id = '8', String revision = 'r2']) =>
    reply({'status': 'ok', 'groupId': ?id, 'revision': revision});
void main() {
  final field = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(EditableText),
  );
  Future<void> name(WidgetTester t, String value) async {
    await t.enterText(field, value);
    await t.pumpAndSettle();
  }

  bool focused(WidgetTester t, String label) =>
      Focus.of(t.element(find.text(label).last)).hasFocus;
  testWidgets('trim and create once then open the returned empty group', (
    t,
  ) async {
    final r = CorpRig(t);
    final hold = Completer<http.Response>();
    r.replies['groupCreate'] = (_) => hold.future;
    await r.open(corp, () async {
      await r.tap('New group');
      expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await name(t, '  Fitting managers  ');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.text('Creating…'), findsOneWidget);
      expect(find.text('Create group'), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      final body = r.sent('groupCreate').single;
      expect(body['label'], 'Fitting managers');
      expect(body['revision'], 'r1');
      expect(body['request'], matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(body.keys, unorderedEquals(['request', 'revision', 'label']));
      r.replies['groupIndex'] = (_) =>
          pageOf([groupRow('114', 'Fitting managers')]);
      r.replies['groupPeople'] = (_) => peopleOf([]);
      hold.complete(_ok('114'));
      await t.pumpAndSettle();
      expect(r.location.toString(), '$corp?group=114');
      expect(find.text('Fitting managers'), findsOneWidget);
      expect(find.text('No managers · No members'), findsOneWidget);
    });
  });
  for (final create in [true, false]) {
    testWidgets(
      'invalid unchanged or taken names stay editable without blind submission: create=$create',
      (t) async {
        final r = CorpRig(t);
        final submit = create ? 'Create group' : 'Save name',
            method = create ? 'groupCreate' : 'groupRename';
        r.replies[method] = (_) =>
            reply({'status': 'invalid', 'issue': 'taken'});
        await r.open(create ? corp : detail, () async {
          if (!create) {
            await r.tap('Rename');
            await name(t, '  Data team ');
            await r.tap(submit);
            expect(field, findsNothing);
          }
          await r.tap(create ? 'New group' : 'Rename');
          for (final (text, error) in [
            ('   ', 'Enter a name.'),
            ('x' * 81, 'Use at most 80 characters.'),
          ]) {
            await name(t, text);
            await r.tap(submit);
            expect(find.text(error), findsOneWidget);
            expect(t.widget<EditableText>(field).focusNode.hasFocus, isTrue);
            expect(r.sent(method), isEmpty);
          }
          await name(t, '  ${'\u{10300}' * 80} ');
          await r.tap(submit);
          expect(r.sent(method).single['label'], '\u{10300}' * 80);
          expect(find.text('Another group has this name.'), findsOneWidget);
          expect(
            t.widget<EditableText>(field).controller.text,
            '  ${'\u{10300}' * 80} ',
          );
          await name(t, 'Other');
          expect(find.text('Another group has this name.'), findsNothing);
          await r.tap('Cancel');
          expect(r.sent(method), hasLength(1));
        });
      },
    );
  }
  testWidgets(
    'Check compares a lost rename with the original name even when the first reload saw it',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupRename'] = (_) => failure();
      r.replies['groupCheck'] = (_) => _ok();
      await r.open(detail, () async {
        await r.tap('Rename');
        await name(t, 'Maps');
        r.replies['groupIndex'] = (_) =>
            pageOf([groupRow('8', 'Maps')], revision: 'r2');
        await r.tap('Save name');
        await r.tap('Check');
        expect(find.text('Renamed to Maps.'), findsOneWidget);
        expect(find.text("The name wasn't changed."), findsNothing);
        expect(field, findsNothing);
        expect(r.sent('groupRename'), hasLength(1));
      });
    },
  );
  testWidgets(
    'confirmed edits retain the saved name and right when the detail refresh fails',
    (t) async {
      final r = CorpRig(t);
      await r.open(detail, () async {
        r.replies['groupIndex'] = (_) => failure();
        r.replies['groupRename'] = (_) => reply({
          'status': 'ok',
          'groupId': '8',
          'revision': 'r2',
          'group': groupRow('8', 'Maps'),
        });
        r.replies['groupRight'] = (_) => reply({
          'status': 'ok',
          'groupId': '8',
          'revision': 'r3',
          'group': groupRow('8', 'Maps', grants: [_grant]),
        });
        await r.tap('Rename');
        await name(t, 'Maps');
        await r.tap('Save name');
        expect(find.text('Renamed to Maps.'), findsOneWidget);
        await r.tap(_right);
        expect(find.text('Saved'), findsOneWidget);
        expect(t.widget<SharingTick>(find.byType(SharingTick)).value, isTrue);
        expect(r.sent('groupRight').single['revision'], 'r2');
        expect(find.text('Check'), findsNothing);
      });
    },
  );
  testWidgets('rename never resubmits old grants', (t) async {
    final r = CorpRig(t);
    var title = 'Data team';
    r.replies['groupIndex'] = (_) => pageOf([
      groupRow('8', title, count: 1, grants: [_grant]),
    ]);
    r.replies['groupRename'] = (body) {
      title = body['label']! as String;
      return _ok();
    };
    await r.open(detail, () async {
      await r.tap('Rename');
      expect(
        t.widget<EditableText>(field).controller.selection.textInside(title),
        title,
      );
      await name(t, 'Maps');
      await r.tap('Save name');
      expect(r.sent('groupRename').single, {
        'groupId': '8',
        'label': 'Maps',
        'revision': 'r1',
      });
      expect(find.text('Renamed to Maps.'), findsOneWidget);
      expect(find.text('First member'), findsOneWidget);
      expect(focused(t, 'Rename'), isTrue);
      expect(find.bySemanticsLabel(_right), findsOneWidget);
      expect(r.sent('groupRight'), isEmpty);
    });
  });
  for (final create in [true, false]) {
    for (final committed in [false, true]) {
      testWidgets(
        'Check identifies the submitted creation or rename even after another edit: create=$create, committed=$committed',
        (t) async {
          final r = CorpRig(t);
          final method = create ? 'groupCreate' : 'groupRename';
          r.replies[method] = (_) => failure();
          r.replies['groupCheck'] = (_) => failure();
          await r.open(create ? corp : detail, () async {
            await r.tap(create ? 'New group' : 'Rename');
            await name(t, 'Fleet');
            await r.tap(create ? 'Create group' : 'Save name');
            expect(focused(t, 'Check'), isTrue);
            await r.tap('Check');
            expect(find.text('Check'), findsOneWidget);
            expect(r.sent(method), hasLength(1));
            r.replies['groupCheck'] = (_) =>
                _ok(create ? (committed ? '88' : null) : '8', 'r7');
            r.replies['groupIndex'] = (_) => pageOf([
              groupRow(
                create ? '88' : '8',
                committed ? 'Changed elsewhere' : 'Data team',
              ),
            ], revision: 'r7');
            await r.tap('Check');
            expect(r.sent(method), hasLength(1));
            for (final q in r.sent('groupCheck')) {
              expect(q['revision'], 'r1');
              expect(q['request'], r.sent(method).single['request']);
              expect(q['groupId'], create ? null : '8');
            }
            if (committed) {
              expect(find.text('Changed elsewhere'), findsOneWidget);
              expect(field, findsNothing);
            } else {
              expect(
                find.text(
                  create
                      ? "The group wasn't created."
                      : "The name wasn't changed.",
                ),
                findsOneWidget,
              );
              expect(find.text('Try again'), findsOneWidget);
              r.replies[method] = (_) => reply({'status': 'busy'});
              await r.tap('Try again');
              expect(r.sent(method).last['revision'], 'r7');
              expect(
                find.text("Kaname couldn't do it right now."),
                findsOneWidget,
              );
            }
          });
        },
      );
    }
  }
  for (final archive in [false, true]) {
    testWidgets(
      'a change to another right does not lose a confirmed ${archive ? 'archive' : 'rename'}',
      (t) async {
        final r = CorpRig(t);
        await r.open(detail, () async {
          await r.tap(archive ? _archive : 'Rename');
          if (!archive) await name(t, 'Maps');
          r.replies['summary'] = (_) => reply({
            'status': 'ok',
            'accountId': viewerId,
            'capabilityIds': ['access.admin', _grant],
            'ordinaryCapabilities': [_grant],
            'groupProtocol': 1,
            'managesGroups': true,
          });
          r.replies[archive ? 'groupArchive' : 'groupRename'] = (_) => _ok();
          r.replies['groupIndex'] = (_) => archive
              ? failure()
              : pageOf([groupRow('8', 'Maps')], revision: 'r2');
          await r.tap(archive ? _archive : 'Save name');
          expect(
            find.text(archive ? 'Data team was archived.' : 'Renamed to Maps.'),
            findsOneWidget,
          );
          if (archive) expect(find.text('Try again'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('archive focuses Cancel and leaves the group intact on refusal', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies['groupIndex'] = (_) => pageOf([
      groupRow('8', 'Data team', managers: 2, count: 14, grants: [_grant]),
    ]);
    r.replies['groupArchive'] = (_) => failure(429);
    await r.open(detail, () async {
      await r.tap(_archive);
      expect(focused(t, 'Cancel'), isTrue);
      expect(find.text('Archive Data team?'), findsOneWidget);
      expect(
        find.textContaining('14 members manage static data'),
        findsOneWidget,
      );
      expect(find.text('Its 2 managers lose the group.'), findsOneWidget);
      expect(
        find.textContaining('lists of members and managers are deleted'),
        findsOneWidget,
      );
      await r.tap('Cancel');
      expect(r.sent('groupArchive'), isEmpty);
      await r.tap(_archive);
      await r.tap(_archive);
      expect(r.sent('groupArchive').single, {'groupId': '8', 'revision': 'r1'});
      expect(find.text("Data team wasn't archived."), findsOneWidget);
      final hold = Completer<http.Response>();
      r.replies['groupArchive'] = (_) => hold.future;
      await r.tap('Try again');
      expect(find.text('Archiving…'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(r.sent('groupArchive'), hasLength(2));
      r.replies['groupIndex'] = (_) => pageOf([]);
      hold.complete(_ok());
      await t.pumpAndSettle();
      expect(r.location.toString(), corp);
      expect(find.text('Data team was archived.'), findsOneWidget);
      expect(find.text('Data team'), findsNothing);
    });
  });
  for (final action in ['Close', 'Check', 'still present']) {
    testWidgets(
      'an uncertain archive allows only Check until its outcome is known: $action',
      (t) async {
        final r = CorpRig(t);
        r.replies['groupArchive'] = (_) => reply({'status': 'notConfirmed'});
        r.replies['groupCheck'] = (_) =>
            _ok(action == 'still present' ? '8' : null);
        await r.open(detail, () async {
          await r.tap(_archive);
          expect(find.textContaining('managers lose'), findsNothing);
          expect(find.textContaining('lets its'), findsNothing);
          await r.tap(_archive);
          expect(
            find.text('It may already give nobody rights.'),
            findsOneWidget,
          );
          expect(focused(t, 'Check'), isTrue);
          await r.tap(action == 'Close' ? 'Close' : 'Check');
          expect(r.sent('groupArchive'), hasLength(1));
          if (action == 'still present') {
            expect(find.text('Try again'), findsOneWidget);
            expect(r.location.toString(), detail);
          } else {
            expect(r.location.toString(), corp);
            expect(r.sent('groupIndex').last['groupId'], isNull);
          }
        });
      },
    );
  }
  testWidgets(
    'one right changes at a time with confirmed saved or restored state',
    (t) async {
      final r = CorpRig(t);
      final hold = Completer<http.Response>();
      r.replies['groupRight'] = (_) => hold.future;
      await r.open(detail, () async {
        await r.tap(_right);
        expect(find.text('Saving…'), findsOneWidget);
        await r.tap(_right);
        expect(r.sent('groupRight').single, {
          'groupId': '8',
          'right': _grant,
          'enabled': true,
          'revision': 'r1',
        });
        expect(t.widget<SharingTick>(find.byType(SharingTick)).value, isTrue);
        hold.complete(reply({'status': 'busy'}));
        await t.pumpAndSettle();
        expect(t.widget<SharingTick>(find.byType(SharingTick)).value, isFalse);
        expect(find.text('The box shows what is in force.'), findsOneWidget);
        r.replies['groupRight'] = (_) => _ok();
        r.replies['groupIndex'] = (_) => pageOf([
          groupRow('8', 'Data team', grants: [_grant]),
        ], revision: 'r2');
        await r.tap('Try again');
        expect(find.text('Saved'), findsOneWidget);
        expect(r.sent('groupRight'), hasLength(2));
        r.replies['groupIndex'] = (_) =>
            pageOf([groupRow('8', 'Data team')], revision: 'r3');
        await r.tap(_right);
        expect(t.widget<SharingTick>(find.byType(SharingTick)).value, isFalse);
        expect(r.sent('groupRight').last['enabled'], isFalse);
        expect(r.sent('groupRight').last['revision'], 'r2');
      });
    },
  );
  testWidgets(
    'the sharing policy box saves, undoes and checks a lost reply on its own',
    (t) async {
      const label = 'Manage sharing policy';
      final r = CorpRig(t)..offersPolicy = true;
      void now(List<String> grants) =>
          r.replies['groupIndex'] = (_) =>
              pageOf([groupRow('8', 'Data team', grants: grants)]);
      List<bool?> boxes() => [
        for (final box in t.widgetList<SharingTick>(find.byType(SharingTick)))
          box.value,
      ];
      now([_grant]);
      r.replies['groupRight'] = (_) => _ok();
      await r.open(detail, () async {
        expect(boxes(), [false, true]);
        now([_grant, policyRight]);
        await r.tap(label);
        expect(r.sent('groupRight').single, {
          'groupId': '8',
          'right': policyRight,
          'enabled': true,
          'revision': 'r1',
        });
        expect(find.text('Saved'), findsOneWidget);
        expect(boxes(), [true, true]);
        expect(focused(t, label), isTrue);
        now([_grant]);
        await r.tap(label);
        expect(r.sent('groupRight').last['enabled'], isFalse);
        expect(boxes(), [false, true]);
        r.replies['groupRight'] = (_) => failure();
        await r.tap(label);
        expect(
          find.bySemanticsLabel('Manage sharing policy, not known'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Data team may or may not be able to manage the sharing policy now.',
          ),
          findsOneWidget,
        );
        expect(boxes(), [true]);
        await r.tap(_right);
        expect(r.sent('groupRight'), hasLength(3));
        now([_grant, policyRight]);
        r.replies['groupCheck'] = (_) => _ok();
        await r.tap('Check');
        expect(find.text('Checked. The change was saved.'), findsOneWidget);
        expect(boxes(), [true, true]);
        expect(r.sent('groupRight'), hasLength(3));
      });
    },
  );
  testWidgets('a retired right is not offered again after refresh', (t) async {
    final r = CorpRig(t);
    r.replies['groupRight'] = (_) {
      r.replies['summary'] = (_) => reply({
        'status': 'ok',
        'accountId': viewerId,
        'capabilityIds': ['access.admin'],
        'ordinaryCapabilities': <String>[],
        'groupProtocol': 1,
        'managesGroups': true,
      });
      return reply({'status': 'invalid'});
    };
    await r.open(detail, () async {
      await r.tap(_right);
      expect(find.text('The server refused this change.'), findsOneWidget);
      expect(find.text(_right), findsNothing);
      expect(find.byType(SharingTick), findsNothing);
      expect(focused(t, 'What this group may do'), isTrue);
    });
  });
  for (final saved in [true, false]) {
    testWidgets(
      'an uncertain grant remains disabled through a failed Check: saved=$saved',
      (t) async {
        final r = CorpRig(t);
        r.replies['groupRight'] = (_) => failure();
        r.replies['groupCheck'] = (_) => failure();
        await r.open(detail, () async {
          await r.tap(_right);
          expect(
            find.bySemanticsLabel('Manage static data, not known'),
            findsOneWidget,
          );
          await r.tap('Check');
          expect(find.text('Check'), findsOneWidget);
          expect(r.sent('groupRight'), hasLength(1));
          r.replies['groupCheck'] = (_) => _ok('8', 'r4');
          r.replies['groupIndex'] = (_) => pageOf([
            groupRow('8', 'Maps', grants: [if (saved) _grant]),
          ], revision: 'r4');
          await r.tap('Check');
          expect(
            find.text(
              saved
                  ? 'Checked. The change was saved.'
                  : "Checked. The change wasn't saved.",
            ),
            findsOneWidget,
          );
          expect(t.widget<SharingTick>(find.byType(SharingTick)).value, saved);
          expect(r.sent('groupRight'), hasLength(1));
          expect(find.text('Maps'), findsOneWidget);
        });
      },
    );
  }
  testWidgets(
    'a stale revision refreshes both the name and grants before retry',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupRight'] = (_) =>
          reply({'status': 'invalid', 'issue': 'stale'});
      await r.open(detail, () async {
        r.replies['groupIndex'] = (_) => pageOf([
          groupRow('8', 'Other', grants: [_grant]),
        ], revision: 'r9');
        await r.tap(_right);
        expect(find.text('Other'), findsOneWidget);
        expect(t.widget<SharingTick>(find.byType(SharingTick)).value, isTrue);
        expect(r.sent('groupRight'), hasLength(1));
        await r.tap(_right);
        expect(r.sent('groupRight').last['revision'], 'r9');
        expect(r.sent('groupRight').last['enabled'], isFalse);
      });
    },
  );
  testWidgets(
    'a lost right during confirmation closes the question and all names',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupArchive'] = (_) {
        r.allowed = false;
        return reply({'status': 'denied'});
      };
      await r.open(detail, () async {
        await r.tap(_archive);
        await r.tap(_archive);
        expect(find.textContaining('Data team'), findsNothing);
        expect(find.text('Cancel'), findsNothing);
        expect(
          find.textContaining("can't open this page any more"),
          findsOneWidget,
        );
      });
    },
  );
}
