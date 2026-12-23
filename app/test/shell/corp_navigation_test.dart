import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../access_control/corp_support.dart';
import '../support/install_admin_harness.dart';

const _title = 'Groups and access';
const _old = '/settings/access';
const _start = '/settings/appearance';
const _phone = Size(390, 844);
const _wide = Size(1440, 900);
Uri _uri(InstallAdminHarness f) => f.shell.router.routerDelegate.state.uri;
void main() {
  testWidgets(
    'a delegate gets Corp but neither an Admin link nor an Admin read',
    (t) async {
      await withInstallAdmin(
        t,
        location: corp,
        grants: [],
        run: (f) async {
          await t.pumpAndSettle();
          expect(find.text('Data team'), findsOneWidget);
          expect(find.byKey(ShellKeys.rail('corp')), findsOneWidget);
          expect(find.byKey(ShellKeys.rail('admin')), findsNothing);
          expect(find.text('New group'), findsNothing);
          f.shell.router.go('/admin/health');
          await t.pumpAndSettle();
          expect(find.text("You can't open this page"), findsOneWidget);
          expect(f.count('affiliationSweep'), 0);
          expect(f.count('installedPolicy'), 0);
        },
      );
    },
  );
  for (final phone in [true, false]) {
    final nav = find.byKey(
      phone ? ShellKeys.bar('corp') : ShellKeys.rail('corp'),
    );
    testWidgets(
      'Corp lands on Groups and access on rail and phone only with a grant: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: '/',
          size: phone ? _phone : _wide,
          run: (f) async {
            await t.pumpAndSettle();
            expect(_uri(f).path, _start);
            expect(find.byKey(const ValueKey(_old)), findsNothing);
            expect(find.byKey(const ValueKey(corp)), findsNothing);
            await t.tap(nav);
            await t.pumpAndSettle();
            expect(_uri(f).path, corp);
            expect(find.text('New group'), findsOneWidget);
            await t.tap(find.text('Data team'));
            await t.pumpAndSettle();
            expect(_uri(f).toString(), detail);
            if (phone) {
              await t.binding.handlePopRoute();
            } else {
              await t.tap(nav);
            }
            await t.pumpAndSettle();
            expect(_uri(f).path, corp);
            expect(_uri(f).query, isEmpty);
            expect(find.text('New group'), findsOneWidget);
            f.shell.router.go('/');
            await t.pumpAndSettle();
            expect(_uri(f).path, _start);
          },
        );
      },
    );
    testWidgets(
      'same viewer keeps Corp selected but cannot act during the recheck; denying the recheck removes Corp from open navigation and clears detail: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: detail,
          size: phone ? _phone : _wide,
          run: (f) async {
            await t.pumpAndSettle();
            expect(find.text('First member'), findsOneWidget);
            if (phone) {
              await t.tap(find.byKey(ShellKeys.drawerToggle));
              await t.pumpAndSettle();
            }
            final sidebar = find.byKey(const ValueKey(corp));
            expect(sidebar, findsOneWidget);
            expect(find.text('People'), findsOneWidget);
            final select = t.widget<TextButton>(sidebar).onPressed!;
            final waiting = Completer<http.Response>();
            f.summary = () => waiting.future;
            final refresh = f.shell.container
                .read(connectedAccessProvider.notifier)
                .refresh();
            await t.pumpAndSettle();
            expect(nav, findsOneWidget);
            expect(find.text('Checking your access'), findsOneWidget);
            expect(find.text('Data team'), findsNothing);
            expect(find.text('First member'), findsNothing);
            expect(find.text('Remove'), findsNothing);
            select();
            await t.pumpAndSettle();
            expect(_uri(f).toString(), detail);
            waiting.complete(f.accessAnswer(manages: false));
            await refresh;
            await t.pumpAndSettle();
            expect(nav, findsNothing);
            expect(sidebar, findsNothing);
            expect(find.byKey(ShellKeys.more('corp')), findsNothing);
            expect(find.text(_title), findsNothing);
            expect(
              find.text("You can't open this page any more"),
              findsOneWidget,
            );
            expect(f.count('groupIndex'), 1);
          },
        );
      },
    );
    testWidgets(
      'Corp links home on desktop and has only one phone heading: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: corp,
          size: phone ? _phone : _wide,
          run: (f) async {
            await t.pumpAndSettle();
            Finder title(int i) =>
                find.byKey(phone ? ShellKeys.pageTitle : ShellKeys.crumb(i));
            Finder named(int i, String text) => find.descendant(
              of: title(i),
              matching: find.text(text),
              matchRoot: true,
            );
            expect(named(1, _title), findsOneWidget);
            if (phone) expect(find.text(_title), findsOneWidget);
            await t.tap(find.text('Data team'));
            await t.pumpAndSettle();
            expect(named(2, 'Data team'), findsOneWidget);
            if (!phone) expect(named(1, _title), findsOneWidget);
            if (phone) {
              expect(find.text('Data team'), findsOneWidget);
              await t.tap(find.text('Back to Groups and access'));
            } else {
              await t.tap(named(0, 'Corp'));
            }
            await t.pumpAndSettle();
            expect(_uri(f).toString(), corp);
          },
        );
      },
    );
    testWidgets(
      'a failed direct detail uses Group without guessing the name: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: detail,
          size: phone ? _phone : _wide,
          configure: (f) => f.group = (_, _) => failure(),
          run: (f) async {
            await t.pumpAndSettle();
            expect(
              find.text('Group'),
              phone ? findsOneWidget : findsNWidgets(2),
            );
            expect(
              find.text("Kaname couldn't load this group."),
              findsOneWidget,
            );
            if (phone) {
              expect(find.text('Back to Groups and access'), findsOneWidget);
            }
          },
        );
      },
    );
  }
  for (final policy in [true, false]) {
    testWidgets(
      'each single right lists and opens only its own Corp page: policy=$policy',
      (t) async {
        final (own, other) = policy ? (policyPage, corp) : (corp, policyPage);
        await withInstallAdmin(
          t,
          location: '/',
          grants: [if (policy) policyRight],
          configure: (f) => f.summary = () => f.accessAnswer(
            manages: !policy,
            rights: [if (policy) policyRight],
          ),
          run: (f) async {
            await t.pumpAndSettle();
            await t.tap(find.byKey(ShellKeys.rail('corp')));
            await t.pumpAndSettle();
            expect(_uri(f).path, own);
            expect(find.byKey(ValueKey(own)), findsOneWidget);
            expect(find.byKey(ValueKey(other)), findsNothing);
            expect(find.text('Rules'), policy ? findsOneWidget : findsNothing);
            expect(find.text('People'), policy ? findsNothing : findsOneWidget);
            f.shell.router.go(other);
            await t.pumpAndSettle();
            expect(find.text("You can't open this page"), findsOneWidget);
            expect(find.text(policy ? _title : 'Sharing policy'), findsNothing);
            expect(find.byKey(ValueKey(other)), findsNothing);
            expect(f.count('groupIndex'), policy ? 0 : 1);
            await t.tap(find.byKey(ShellKeys.rail('corp')));
            await t.pumpAndSettle();
            expect(_uri(f).path, own);

            // A refusal isn't the place to come back to.
            f.shell.router.go(other);
            await t.pumpAndSettle();
            await t.tap(find.byKey(ShellKeys.rail('settings')));
            await t.pumpAndSettle();
            await t.tap(find.byKey(ShellKeys.rail('corp')));
            await t.pumpAndSettle();
            expect(_uri(f).path, own);
          },
        );
      },
    );
  }
  for (final phone in [true, false]) {
    testWidgets(
      'the sharing policy right alone lists Corp and never Admin: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: '/',
          size: phone ? _phone : _wide,
          grants: [policyRight],
          configure: (f) =>
              f.summary = () =>
                  f.accessAnswer(manages: false, rights: [policyRight]),
          run: (f) async {
            await t.pumpAndSettle();
            Finder nav(String id) =>
                find.byKey(phone ? ShellKeys.bar(id) : ShellKeys.rail(id));
            expect(nav('corp'), findsOneWidget);
            expect(nav('admin'), findsNothing);
            expect(find.byKey(ShellKeys.more('admin')), findsNothing);
            await t.tap(nav('corp'));
            await t.pumpAndSettle();
            expect(_uri(f).path, policyPage);
            expect(
              find.byKey(phone ? ShellKeys.pageTitle : ShellKeys.crumb(1)),
              findsOneWidget,
            );
          },
        );
      },
    );
  }
  testWidgets('both rights list both Corp pages under their sections', (
    t,
  ) async {
    await withInstallAdmin(
      t,
      location: corp,
      grants: ['access.admin', policyRight],
      run: (f) async {
        await t.pumpAndSettle();
        final rules = find.byKey(const ValueKey(policyPage));
        expect(
          [
            for (final entry in [
              find.text('People'),
              find.byKey(const ValueKey(corp)),
              find.text('Rules'),
              rules,
            ])
              t.getTopLeft(entry).dy,
          ],
          orderedEquals(
            [
              for (final entry in [
                find.text('People'),
                find.byKey(const ValueKey(corp)),
                find.text('Rules'),
                rules,
              ])
                t.getTopLeft(entry).dy,
            ]..sort(),
          ),
        );
        await t.tap(rules);
        await t.pumpAndSettle();
        expect(_uri(f).path, policyPage);
        await t.tap(find.byKey(ShellKeys.rail('settings')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(ShellKeys.rail('corp')));
        await t.pumpAndSettle();
        expect(_uri(f).path, policyPage);
        await t.tap(find.byKey(ShellKeys.rail('corp')));
        await t.pumpAndSettle();
        expect(_uri(f).path, corp);
      },
    );
  });
  for (final accepted in [false, true]) {
    testWidgets(
      'the old address never names a restricted destination before admission: accepted=$accepted',
      (t) async {
        const tail = '?group=8&other=a&other=b#members';
        final waiting = Completer<http.Response>();
        await withInstallAdmin(
          t,
          location: '$_old$tail',
          grants: [],
          configure: (f) => f.summary = () => waiting.future,
          run: (f) async {
            await t.pumpAndSettle();
            expect(_uri(f).toString(), '$corp$tail');
            expect(find.text(_title), findsNothing);
            expect(find.text('Data team'), findsNothing);
            expect(find.text('Checking your access'), findsOneWidget);
            expect(find.byKey(ShellKeys.crumb(1)), findsNothing);
            expect(f.count('groupIndex'), 0);
            waiting.complete(f.accessAnswer(manages: accepted));
            await t.pumpAndSettle();
            expect(
              find.text('First member'),
              accepted ? findsOneWidget : findsNothing,
            );
            expect(f.count('groupIndex'), accepted ? 1 : 0);
            expect(_uri(f).toString(), '$corp$tail');
          },
        );
      },
    );
  }
  for (final query in [
    'group=',
    'group=0',
    'group=-8',
    'group=8&group=9',
    'group=9&group=9',
    'group=08',
    'group=9223372036854775808',
  ]) {
    testWidgets('an invalid selection never opens another group: $query', (
      t,
    ) async {
      await withInstallAdmin(
        t,
        location: '$_old?$query',
        run: (f) async {
          await t.pumpAndSettle();
          expect(_uri(f).toString(), '$corp?$query');
          expect(find.text("This group isn't here"), findsOneWidget);
          expect(f.count('groupIndex'), 0);
          expect(f.count('groupPeople'), 0);
        },
      );
    });
  }
}
