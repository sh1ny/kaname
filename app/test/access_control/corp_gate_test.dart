import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/logic/corp.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart'
    show AppLifecycleState, Size, ValueKey;

import '../support/install_admin_harness.dart';
import '../support/test_sessions.dart';
import 'corp_support.dart';

void main() {
  testWidgets(
    'a delegate reaches only their groups from rail palette and old address',
    (t) async {
      await withInstallAdmin(
        t,
        grants: [],
        location: '/settings/access',
        run: (f) async {
          await t.pumpAndSettle();
          expect(f.shell.router.routerDelegate.state.uri.path, corp);
          for (final palette in [false, true]) {
            await t.tap(find.text('Data team'));
            await t.pumpAndSettle();
            expect(find.text('First member'), findsOneWidget);
            expect(find.text('Managers'), findsNothing);
            expect(find.text('Rename'), findsNothing);
            if (palette) {
              await t.tap(find.byKey(QuickSearchKeys.field));
              await t.pump();
              await t.enterText(
                find.byKey(QuickSearchKeys.field),
                'management',
              );
              await t.pumpAndSettle();
              await t.tap(
                find.byKey(QuickSearchKeys.page('access-management')),
              );
            } else {
              await t.tap(find.byKey(ShellKeys.rail('corp')));
            }
            await t.pumpAndSettle();
            expect(f.shell.router.routerDelegate.state.uri.toString(), corp);
            expect(find.text('Data team'), findsOneWidget);
          }
          expect(
            f.requests
                .where((r) => r.method == 'groupPeople')
                .map((r) => r.body['role']),
            ['member', 'member'],
          );
        },
      );
    },
  );
  const title = 'Groups and access';
  const checking = 'Checking your access';
  const unavailable = "Kaname couldn't check your access";
  const denied = "You can't open this page";
  const update = "This Kaname server can't manage groups from this app yet.";
  void closed() {
    for (final label in [
      title,
      'Data team',
      'First member',
      'Remove',
      'New group',
    ]) {
      expect(find.text(label), findsNothing);
      expect(
        find.bySemanticsLabel(label == title ? title : RegExp(label)),
        findsNothing,
      );
    }
  }

  testWidgets(
    'a cold protected address waits without disclosing its title or losing the target',
    (t) async {
      final r = CorpRig(t);
      final pending = Completer<http.Response>();
      r.replies['summary'] = (_) => pending.future;
      await r.open(detail, () async {
        expect(find.text(checking), findsOneWidget);
        closed();
        expect(r.methods, ['summary']);
        pending.complete(r.summary());
        await t.pumpAndSettle();
        expect(find.text('First member'), findsOneWidget);
        expect(r.location.toString(), detail);
        r.router.go('$detail&tab=1#hi');
        await t.pumpAndSettle();
        expect(r.methods, [
          'summary',
          'groupIndex',
          'groupPeople',
          'groupPeople',
        ]);
        r.router.go('$corp?group=9');
        await t.pumpAndSettle();
        expect(r.sent('summary'), hasLength(2));
        expect(r.sent('groupIndex').last['groupId'], '9');
      });
    },
  );
  for (final standalone in [false, true]) {
    testWidgets(
      'a disconnected address has an actionable explanation, not a dead retry: standalone=$standalone',
      (t) async {
        final r = CorpRig(t)
          ..standalone = standalone
          ..server = Uri.parse('http://remote.test/api/');
        await r.open(detail, () async {
          closed();
          expect(
            find.text(
              standalone ? 'Sign in to a secure server to check access.' : 'Sign-in needs a secure address (https). Change the server to sign in.',
            ),
            findsOneWidget,
          );
          expect(find.text('Try again'), findsNothing);
          expect(r.methods, isEmpty);
        });
      },
    );
  }
  for (final at in ['delay', 'retry', 'twice']) {
    testWidgets(
      'the shared deadline expires across busy and retry and drops late replies: $at',
      (t) async {
        final r = CorpRig(t);
        final first = Completer<http.Response>();
        final second = Completer<http.Response>();
        r.replies['summary'] = (_) =>
            r.methods.length == 1 ? first.future : second.future;
        await r.open(detail, () async {
          await t.pump(Duration(seconds: at == 'delay' ? 9 : 5));
          first.complete(failure(429));
          await t.pump();
          await t.pump(const Duration(seconds: 1));
          expect(r.methods, ['summary']);
          if (at != 'delay') {
            await t.pump(const Duration(seconds: 1));
            expect(r.methods, ['summary', 'summary']);
            if (at == 'twice') second.complete(failure(429));
            await t.pump(const Duration(seconds: 3));
          }
          await t.pumpAndSettle();
          closed();
          expect(find.text(unavailable), findsOneWidget);
          await t.pump(const Duration(seconds: 3));
          expect(r.methods, hasLength(at == 'delay' ? 1 : 2));
          r.replies.remove('summary');
          r.allowed = false;
          await r.tap('Try again');
          if (!second.isCompleted) second.complete(r.summary());
          await t.pumpAndSettle();
          expect(find.text(denied), findsOneWidget);
          expect(r.sent('groupIndex'), isEmpty);
        });
      },
    );
  }
  testWidgets(
    'a viewer without Corp keeps an unnamed refusal at the requested address',
    (t) async {
      final r = CorpRig(t)
        ..allowed = false
        ..modern = false;
      await r.open(detail, () async {
        closed();
        expect(find.text(denied), findsOneWidget);
        expect(r.location.toString(), detail);
        expect(r.methods, ['summary']);
        await r.tap('Go to the start page');
        expect(r.location.path, '/');
      });
    },
  );
  for (final admin in [false, true]) {
    testWidgets(
      'a missing or inaccessible group reveals no stale details and allows return: admin=$admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        r.replies['groupIndex'] = (_) => reply({
          'status': admin ? 'notFound' : 'denied',
          'groups': <Fields>[],
        });
        await r.open(detail, () async {
          closed();
          expect(
            find.text(
              admin ? "This group isn't here" : "You can't open this group",
            ),
            findsOneWidget,
          );
          r.replies.remove('groupIndex');
          await r.tap('Go to Groups and access');
          expect(r.location.toString(), corp);
          expect(find.text('Data team'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('an old summary offers an update only to an authorized viewer', (
    t,
  ) async {
    final r = CorpRig(t)..modern = false;
    await r.open(corp, () async {
      expect(find.text(update), findsOneWidget);
      closed();
      expect(find.text('Try again'), findsNothing);
      r.router.go(detail);
      await t.pumpAndSettle();
      expect(find.text(update), findsOneWidget);
      expect(r.methods, ['summary', 'summary']);
    });
  });
  testWidgets(
    'a missing version differs from a failed check and from a failed list',
    (t) async {
      final r = CorpRig(t);
      r.replies['summary'] = (_) => failure(404);
      await r.open(corp, () async {
        expect(find.text(unavailable), findsOneWidget);
        closed();
        r.replies.remove('summary');
        r.replies['groupIndex'] = (_) => failure(404);
        await r.tap('Try again');
        expect(find.text("Kaname couldn't load the groups."), findsOneWidget);
        expect(find.text(update), findsNothing);
        expect(r.methods, ['summary', 'summary', 'groupIndex']);
      });
    },
  );
  for (final method in ['groupIndex', 'groupPeople']) {
    testWidgets('a denied $method rechecks remaining access before return', (
      t,
    ) async {
      final r = CorpRig(t);
      final browser = r.web();
      r.replies[method] = (_) {
        r.allowed = false;
        browser.server.standings[browser.server.cookie!] = 'noAccess';
        return reply({
          'status': 'denied',
          (method == 'groupIndex' ? 'groups' : 'people'): <Fields>[],
        });
      };
      await r.open(detail, () async {
        closed();
        expect(r.container.read(gateProvider), isA<GateNoAccess>());
        expect(find.text('First member'), findsNothing);
      });
    });
  }

  testWidgets('a contradictory summary cannot keep retrying a refused list', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies['groupIndex'] = (_) =>
        reply({'status': 'denied', 'groups': <Fields>[]});
    await r.open(corp, () async {
      expect(find.text(unavailable), findsOneWidget);
      expect(r.methods, ['summary', 'groupIndex', 'summary']);
      r.replies.remove('groupIndex');
      await r.tap('Try again');
      expect(find.text('Data team'), findsOneWidget);
    });
  });

  for (final block in [true, false]) {
    testWidgets(
      'losing authority dismisses the active question and refreshes standing: no access=$block',
      (t) async {
        final r = CorpRig(t);
        final browser = r.web();
        await r.open(detail, () async {
          await r.tap('Remove');
          expect(find.text('Cancel'), findsOneWidget);
          final initialReads = browser.server.to('/auth/esi/viewer').length;
          browser.server.standings[browser.server.cookie!] = block
              ? 'noAccess'
              : 'member';
          r.allowed = false;
          await r.container.read(connectedAccessProvider.notifier).refresh();
          await t.pumpAndSettle();
          closed();
          expect(find.text('Cancel'), findsNothing);
          expect(r.sent('groupAssignment'), isEmpty);
          expect(
            browser.server.to('/auth/esi/viewer').length,
            initialReads + 1,
          );
          if (block) {
            expect(r.container.read(gateProvider), isA<GateNoAccess>());
          } else {
            expect(
              find.textContaining("can't open this page any more"),
              findsOneWidget,
            );
          }
        });
      },
    );
  }
  for (final loss in ['revoked', 'replacement', 'foreground', 'group']) {
    testWidgets(
      'an old assignment reply cannot restore data after same-bearer revocation: $loss',
      (t) async {
        final r = CorpRig(t);
        final old = Completer<http.Response>();
        r.replies['groupPeople'] = (_) => old.future;
        await r.open(detail, () async {
          expect(r.methods, ['summary', 'groupIndex', 'groupPeople']);
          r.replies.remove('groupPeople');
          r.allowed = loss == 'group';
          switch (loss) {
            case 'replacement':
              r.replace(await testSession(token: 'c' * 43));
            case 'group':
              r.router.go('$corp?group=9');
            case 'foreground':
              t.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.inactive,
              );
              t.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.hidden,
              );
              // A hidden app cannot paint. Check authority now and the
              // rendered page at the first resumed frame, before admission.
              expect(r.container.read(corpScopeProvider), isNull);
              final recheck = Completer<http.Response>();
              r.replies['summary'] = (_) => recheck.future;
              t.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.inactive,
              );
              t.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.resumed,
              );
              await t.pumpAndSettle();
              closed();
              expect(find.text(checking), findsOneWidget);
              recheck.complete(r.summary());
            default:
              await r.container
                  .read(connectedAccessProvider.notifier)
                  .refresh();
          }
          await t.pumpAndSettle();
          old.complete(peopleOf([person('Secret')]));
          await t.pumpAndSettle();
          expect(find.text('Secret'), findsNothing);
          expect(r.sent('summary'), hasLength(2));
          if (loss == 'group') {
            expect(r.sent('groupPeople').skip(1).map((e) => e['groupId']), [
              '9',
              '9',
            ]);
          } else {
            closed();
            expect(r.sent('groupPeople'), hasLength(1));
          }
        });
      },
    );
  }

  testWidgets(
    'the policy address without the right gives the unnamed refusal',
    (t) async {
      await withInstallAdmin(
        t,
        grants: [],
        location: policyPage,
        configure: (f) => f.summary = () => f.accessAnswer(manages: false),
        run: (f) async {
          await t.pumpAndSettle();
          expect(find.text(denied), findsOneWidget);
          expect(find.text('Sharing policy'), findsNothing);
          expect(find.bySemanticsLabel(RegExp('[Ss]haring')), findsNothing);
          expect(f.count('sharingPolicy'), 0);
          expect(find.byKey(ShellKeys.rail('corp')), findsNothing);
          await t.tap(find.text('Go to the start page'));
          await t.pumpAndSettle();
          expect(
            f.shell.router.routerDelegate.state.uri.path,
            '/settings/appearance',
          );
        },
      );
    },
  );
  for (final phone in [false, true]) {
    testWidgets(
      'losing the last Corp right on the policy page removes Corp: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          grants: [policyRight],
          location: policyPage,
          size: phone ? const Size(390, 844) : const Size(1440, 900),
          configure: (f) =>
              f.summary = () =>
                  f.accessAnswer(manages: false, rights: [policyRight]),
          run: (f) async {
            await t.pumpAndSettle();
            final nav = find.byKey(
              phone ? ShellKeys.bar('corp') : ShellKeys.rail('corp'),
            );
            if (phone) {
              await t.tap(find.byKey(ShellKeys.drawerToggle));
              await t.pumpAndSettle();
            }
            expect(nav, findsOneWidget);
            expect(find.byKey(const ValueKey(policyPage)), findsOneWidget);
            final waiting = Completer<http.Response>();
            f.summary = () => waiting.future;
            final check = f.shell.container
                .read(connectedAccessProvider.notifier)
                .refresh();
            await t.pumpAndSettle();
            expect(nav, findsOneWidget);
            expect(find.text(checking), findsOneWidget);
            expect(find.text('Sharing policy'), findsNothing);
            waiting.complete(f.accessAnswer(manages: false));
            await check;
            await t.pumpAndSettle();
            expect(nav, findsNothing);
            expect(find.byKey(ShellKeys.more('corp')), findsNothing);
            expect(find.byKey(const ValueKey(policyPage)), findsNothing);
            expect(find.text('Sharing policy'), findsNothing);
            expect(
              find.text("You can't open this page any more"),
              findsOneWidget,
            );
          },
        );
      },
    );
  }
  for (final keepsGroups in [false, true]) {
    testWidgets(
      'losing the policy right reads the account again only when no Corp right is left: keepsGroups=$keepsGroups',
      (t) async {
        final r = CorpRig(t)
          ..admin = false
          ..allowed = keepsGroups
          ..managesPolicy = true;
        final server = r.web().server;
        await r.open(policyPage, () async {
          final before = server.to('/auth/esi/viewer').length;
          r.managesPolicy = false;
          await r.container.read(connectedAccessProvider.notifier).refresh();
          await t.pumpAndSettle();
          expect(
            find.textContaining("can't open this page any more"),
            findsOneWidget,
          );
          expect(
            server.to('/auth/esi/viewer').length,
            before + (keepsGroups ? 0 : 1),
          );
        });
      },
    );
  }
}
