import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/install_admin_harness.dart';

const _tree = '/admin/organisation';
const _rules = '/admin/member-states';

typedef _Row = Map<String, Object?>;

_Row _subject(
  String id, {
  String kind = 'alliance',
  String? name,
  String? state,
  String? nameState,
}) => {
  'selector': kind,
  'subject': id,
  'nameState': nameState ?? (name == null ? 'pending' : 'available'),
  if (name != null) ...{'name': name, 'ticker': 'FIX'},
  'state': ?state,
};

Object _page(
  List<_Row> rows, {
  String boot = 'boot-a',
  String kind = 'alliance',
  int? coalitionSize,
  String? next,
}) => {
  'status': 'ok',
  'boot': boot,
  'tree': kind,
  'rows': rows,
  'next': next,
  'coalitionSize': coalitionSize,
};

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A configured corporation, alliance or coalition', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (body) => adminReply(
        body['kind'] == 'tree'
            ? _page([_subject('99000123', name: 'Quiet Ember')])
            : _page([
                _subject(
                  '98000999',
                  kind: 'corporation',
                  name: 'Lamp',
                  state: 'guest',
                ),
                _subject('99000123', name: 'Quiet Ember', state: 'member'),
                _subject(
                  '99000123',
                  kind: 'inTree',
                  name: 'Quiet Ember',
                  state: 'none',
                ),
              ]),
      ),
      run: (f) async {
        expect(find.text('Your organisation is an alliance'), findsOneWidget);
        expect(find.text('Quiet Ember'), findsOneWidget);
        expect(find.textContaining('KANAME_ORG_TREE'), findsOneWidget);
        expect(find.textContaining('99000123'), findsNothing);
        f.shell.router.go(_rules);
        await tester.pumpAndSettle();
        expect(find.text('1. Corporations'), findsOneWidget);
        expect(find.text('2. Alliances'), findsOneWidget);
        expect(find.text('3. The rest of your organisation'), findsOneWidget);
        expect(find.text('Anyone else in Quiet Ember'), findsOneWidget);
        expect(
          find.textContaining(
            'Only a character inside your organisation can be a member.',
          ),
          findsOneWidget,
        );
        expect(find.text('Everyone else'), findsOneWidget);
        expect(
          find.textContaining('KANAME_MEMBER_STATE_RULES'),
          findsOneWidget,
        );
        expect(find.text('Edit'), findsNothing);
        f.policy = (_) => adminReply(
          _page([
            _subject('98000700', kind: 'corporation', name: 'Lamp'),
          ], kind: 'corporation'),
        );
        f.shell.router.go(_tree);
        await tester.pumpAndSettle();
        expect(find.text('Your organisation is a corporation'), findsOneWidget);
        expect(find.text('Quiet Ember'), findsNothing);
      },
    );
  });

  testWidgets('No rules, no tree or no known names', (tester) async {
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (body) => adminReply(
        body['kind'] == 'tree'
            ? _page([], kind: 'unconfigured')
            : _page([
                _subject(
                  '98000410',
                  kind: 'corporation',
                  state: 'guest',
                  nameState: 'unavailable',
                ),
                _subject(
                  '98000411',
                  kind: 'corporation',
                  name: 'Lamp',
                  state: 'member',
                ),
                {'selector': 'inTree', 'state': 'guest'},
              ], kind: 'unconfigured'),
      ),
      run: (f) async {
        expect(find.text('No organisation is set'), findsOneWidget);
        f.shell.router.go(_rules);
        await tester.pumpAndSettle();
        expect(find.text('Guest'), findsOneWidget);
        expect(find.text('No effect'), findsNWidgets(2));
        expect(find.text('A corporation without a known name'), findsOneWidget);
        expect(find.textContaining('EVE Online gave no name'), findsNothing);
        expect(find.text('Refresh names'), findsNothing);
        expect(find.textContaining('98000410'), findsNothing);
        f.policy = (_) => adminReply(_page([]));
        f.shell.router.go(_tree);
        await tester.pumpAndSettle();
        f.shell.router.go(_rules);
        await tester.pumpAndSettle();
        expect(find.text('No rules are set'), findsOneWidget);
      },
    );
  });

  testWidgets('A missing organisation name becomes available', (tester) async {
    final refreshed = Completer<Object>();
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (_) => adminReply(
        _page(
          [_subject('99000123'), _subject('99000456')],
          kind: 'coalition',
          coalitionSize: 2,
        ),
      ),
      run: (f) async {
        expect(
          find.text('Your organisation is a coalition of 2 alliances'),
          findsOneWidget,
        );
        expect(find.text('Some names are still loading.'), findsOneWidget);
        expect(find.text('An alliance'), findsNWidgets(2));
        f.policy = (_) async => adminReply(await refreshed.future);
        await _press(tester, 'Refresh names');
        expect(find.text('Refreshing…'), findsOneWidget);
        expect(find.textContaining('99000123'), findsNothing);
        refreshed.complete(
          _page(
            [
              _subject('99000123', name: 'Quiet Ember'),
              _subject('99000456', nameState: 'missing'),
            ],
            kind: 'coalition',
            coalitionSize: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Quiet Ember'), findsOneWidget);
        expect(
          find.text(
            'EVE Online gave no name for it. The setting works all the same.',
          ),
          findsOneWidget,
        );
        expect(find.text('Refresh names'), findsNothing);
        expect(find.textContaining('99000456'), findsNothing);
        expect(f.count('installedPolicy'), 2);
      },
    );
  });

  testWidgets('Refreshing names fails without losing the list', (tester) async {
    final calls = <String?>[];
    final firstRefresh = Completer<Object>();
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (body) async {
        calls.add(body['after'] as String?);
        return switch (calls.length) {
          1 => adminReply(
            _page([
              _subject('99000123', name: 'First'),
              _subject('99000456'),
            ], next: 'more'),
          ),
          2 => adminReply(
            _page([
              _subject('99000789', name: 'Second'),
              _subject('99000888'),
            ], next: 'unloaded'),
          ),
          3 => adminReply(await firstRefresh.future),
          _ => adminReply({}, status: 500),
        };
      },
      run: (f) async {
        await _press(tester, 'Show more');
        await _press(tester, 'Refresh names');
        expect(calls, [null, 'more', null]);
        firstRefresh.complete(
          _page([
            _subject('99000123', name: 'Changed First'),
            _subject('99000456', name: 'New One'),
          ], next: 'more'),
        );
        await tester.pumpAndSettle();
        expect(calls, [null, 'more', null, 'more']);
        expect(find.text('First'), findsOneWidget);
        expect(find.text('Second'), findsOneWidget);
        expect(find.text('Changed First'), findsNothing);
        expect(find.text("Kaname couldn't refresh the names."), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
      },
    );
  });

  testWidgets('A long policy or invalid continuation', (tester) async {
    final calls = <String?>[];
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (body) {
        calls.add(body['after'] as String?);
        return switch (calls.length) {
          1 => adminReply({}, status: 500),
          2 => adminReply(
            _page(
              [
                for (var i = 1; i <= 50; i++)
                  _subject('${99000000 + i}', name: 'Alliance $i'),
              ],
              kind: 'coalition',
              coalitionSize: 53,
              next: 'from-50',
            ),
          ),
          3 => adminReply({'status': 'invalid', 'rows': <Object>[]}),
          4 => adminReply({'status': 'notFound', 'rows': <Object>[]}),
          _ => adminReply(
            _page([_subject('99000123', name: 'New install')], boot: 'boot-b'),
          ),
        };
      },
      run: (f) async {
        expect(
          find.text("Kaname couldn't load the organisation tree."),
          findsOneWidget,
        );
        expect(find.text('No organisation is set'), findsNothing);
        await _press(tester, 'Try again');
        expect(
          find.text('Your organisation is a coalition of 53 alliances'),
          findsOneWidget,
        );
        await _press(tester, 'Show more');
        expect(
          find.text("Kaname couldn't load the rest of the list."),
          findsOneWidget,
        );
        expect(find.text('Alliance 50'), findsOneWidget);
        await _press(tester, 'Try again');
        expect(calls, [null, null, 'from-50', 'from-50', null]);
        expect(
          find.text(
            'The settings on the server changed, so the list starts again from the top.',
          ),
          findsOneWidget,
        );
        expect(find.text('New install'), findsOneWidget);
        expect(find.text('Alliance 50'), findsNothing);
      },
    );
  });

  testWidgets(
    'A restart partway through Refresh names discards every earlier slice',
    (tester) async {
      final calls = <String?>[];
      await withInstallAdmin(
        tester,
        location: _tree,
        configure: (f) => f.policy = (body) {
          calls.add(body['after'] as String?);
          return adminReply(switch (calls.length) {
            1 => _page([_subject('99000123')], next: 'more'),
            2 => _page([_subject('99000456')]),
            3 => _page([
              _subject('99000123', name: 'Never mix this name'),
            ], next: 'more'),
            4 => {'status': 'notFound', 'rows': <Object>[]},
            _ => _page([
              _subject('99000789', name: 'New policy'),
            ], boot: 'boot-b'),
          });
        },
        run: (f) async {
          await _press(tester, 'Show more');
          await _press(tester, 'Refresh names');
          expect(calls, [null, 'more', null, 'more', null]);
          expect(
            find.text(
              'The settings on the server changed, so the list starts again from the top.',
            ),
            findsOneWidget,
          );
          expect(find.text('New policy'), findsOneWidget);
          expect(find.text('Never mix this name'), findsNothing);
          expect(find.text('Refresh names'), findsNothing);
        },
      );
    },
  );

  testWidgets('A visible desktop window loses focus', (tester) async {
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (_) => adminReply(
        _page([_subject('99000123', name: 'Quiet Ember')], next: 'next'),
      ),
      run: (f) async {
        expect(find.text('Quiet Ember'), findsOneWidget);
        final summaries = f.count('summary');
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        expect(find.text('Quiet Ember'), findsOneWidget);
        expect(find.text('Show more'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(f.count('summary'), summaries);
        expect(f.count('installedPolicy'), 1);
      },
    );
  });

  testWidgets('A delayed Admin answer is no longer applicable', (tester) async {
    final old = Completer<Object>();
    await withInstallAdmin(
      tester,
      location: _tree,
      configure: (f) => f.policy = (_) async => adminReply(await old.future),
      run: (f) async {
        expect(f.count('installedPolicy'), 1);
        f.policy = (_) => adminReply(
          _page([_subject('99000123', name: 'Current')], boot: 'boot-b'),
        );
        await f.replaceViewer();
        await tester.pumpAndSettle();
        expect(find.text('Current'), findsOneWidget);
        old.complete(
          _page([_subject('99000456', name: 'Earlier')], next: 'old-cursor'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Current'), findsOneWidget);
        expect(find.text('Earlier'), findsNothing);
        expect(find.text('Show more'), findsNothing);
        f.shell.router.go('/settings/keyboard');
        await tester.pumpAndSettle();
        expect(find.text('Current'), findsNothing);
      },
    );
  });
}
