import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:material_ui/material_ui.dart';

ShellPage _page(String id, [String? path]) => ShellPage(
  id: id,
  path: path ?? '/$id',
  label: (_) => id,
  builder: (_) => const SizedBox(),
);

ShellCommand _command(String id) =>
    ShellCommand(id: id, label: (_) => id, offer: (_) => null);

DeclaredArea _declared(String id) =>
    DeclaredArea(id: id, label: (_) => id, icon: Icons.circle_outlined);

Matcher _stateError(List<String> named) => throwsA(
  isA<StateError>().having(
    (error) => error.message,
    'message',
    allOf([for (final name in named) contains(name)]),
  ),
);

void main() {
  test('an area with no registered module is never visible', () {
    final registry = AreaRegistry(modules: [settingsModule]);

    expect(registry.areas.map((area) => area.id), ['settings']);
    expect(registry.areaOf('/today'), isNull);
  });

  test('a declared area sorts after the built-ins and before the foot, in '
      'registration order', () {
    final registry = AreaRegistry(
      modules: [
        ShellModule(
          id: 'logistics',
          area: _declared('logistics'),
          pages: [_page('haul')],
        ),
        settingsModule,
        ShellModule(
          id: 'mining',
          area: _declared('mining'),
          pages: [_page('ore')],
        ),
        ShellModule(
          id: 'market',
          area: BuiltInArea.market,
          pages: [_page('orders')],
        ),
        ShellModule(
          id: 'admin',
          area: BuiltInArea.admin,
          pages: [
            ShellPage(
              id: 'a',
              path: '/admin/a',
              capability: 'access.admin',
              label: (_) => 'a',
              builder: (_) => const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    );

    expect(registry.areas.map((area) => area.id), [
      'market',
      'logistics',
      'mining',
      'admin',
      'settings',
    ]);
    expect(registry.areas.last.landing.path, settingsPath);
  });

  group('clashes fail at startup naming the duplicate', () {
    test('two modules with one id', () {
      expect(
        () => AreaRegistry(
          modules: [
            settingsModule,
            ShellModule(
              id: 'settings',
              area: BuiltInArea.market,
              pages: [_page('m')],
            ),
          ],
        ),
        _stateError(['"settings"']),
      );
    });

    test('two pages with one id', () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'a',
              area: BuiltInArea.market,
              pages: [_page('dup', '/a')],
            ),
            ShellModule(
              id: 'b',
              area: BuiltInArea.market,
              pages: [_page('dup', '/b')],
            ),
          ],
        ),
        _stateError(['"dup"', '"a"', '"b"']),
      );
    });

    test('two pages with one path', () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'a',
              area: BuiltInArea.market,
              pages: [_page('one', '/same')],
            ),
            ShellModule(
              id: 'b',
              area: BuiltInArea.fleet,
              pages: [_page('two', '/same')],
            ),
          ],
        ),
        _stateError(['"/same"']),
      );
    });

    for (final path in [
      'settings',
      '/market/',
      '/market//orders',
      '/market?tab=1',
      '/market#orders',
      '/:name',
      '/market/:id',
      '/sett%69ngs',
      '/market orders',
    ]) {
      test('a page path not in canonical form: $path', () {
        expect(
          () => AreaRegistry(
            modules: [
              ShellModule(
                id: 'a',
                area: BuiltInArea.market,
                pages: [_page('p', path)],
              ),
            ],
          ),
          _stateError(['"a"', '"$path"']),
        );
      });
    }

    test('a page claiming Settings with a trailing slash', () {
      expect(
        () => AreaRegistry(
          modules: [
            settingsModule,
            ShellModule(
              id: 'a',
              area: BuiltInArea.market,
              pages: [_page('p', '$settingsPath/')],
            ),
          ],
        ),
        _stateError(['"a"', '"$settingsPath/"']),
      );
    });

    for (final path in ['/', '/not-found', '/not-found/deeper']) {
      test('a page claiming the shell address $path', () {
        expect(
          () => AreaRegistry(
            modules: [
              ShellModule(
                id: 'a',
                area: BuiltInArea.market,
                pages: [_page('p', path)],
              ),
            ],
          ),
          _stateError(['"$path"']),
        );
      });
    }

    test('two commands with one id, naming both owners', () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'a',
              area: BuiltInArea.market,
              pages: [_page('p')],
              commands: [_command('go')],
            ),
          ],
          shellCommands: [_command('go')],
        ),
        _stateError(['"go"', 'the shell', '"a"']),
      );
    });

    test('a declared area reusing a built-in id', () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'a',
              area: _declared('market'),
              pages: [_page('p')],
            ),
          ],
        ),
        _stateError(['"market"']),
      );
    });

    test('two modules declaring one area id', () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(id: 'a', area: _declared('x'), pages: [_page('p')]),
            ShellModule(id: 'b', area: _declared('x'), pages: [_page('q')]),
          ],
        ),
        _stateError(['"x"']),
      );
    });
  });

  test(
    'an area whose modules bring no page fails at startup naming the area',
    () {
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'tools',
              area: _declared('workshop'),
              commands: [_command('craft')],
            ),
          ],
        ),
        _stateError(['"workshop"']),
      );
      expect(
        () => AreaRegistry(
          modules: [
            ShellModule(
              id: 'm',
              area: BuiltInArea.market,
              commands: [_command('buy')],
            ),
          ],
        ),
        _stateError(['"market"']),
      );
    },
  );

  test('a page-less module is accepted in an area another module gives a '
      'page, in either order', () {
    final pageModule = ShellModule(
      id: 'orders',
      area: BuiltInArea.market,
      pages: [_page('orders')],
    );
    final commandModule = ShellModule(
      id: 'quick-buy',
      area: BuiltInArea.market,
      commands: [_command('buy')],
    );
    for (final modules in [
      [pageModule, commandModule],
      [commandModule, pageModule],
    ]) {
      final registry = AreaRegistry(modules: modules);
      expect(registry.areas.single.landing.path, '/orders');
      expect(registry.commands.map((c) => c.id), ['buy']);
    }

    // The declaring module may itself bring no page.
    final declared = AreaRegistry(
      modules: [
        ShellModule(
          id: 'declare',
          area: _declared('workshop'),
          commands: [_command('craft')],
        ),
        ShellModule(
          id: 'join',
          area: const AreaById('workshop'),
          pages: [_page('bench')],
        ),
      ],
    );
    expect(declared.areas.single.landing.path, '/bench');
  });

  test('registering into an undeclared area fails at startup naming it', () {
    expect(
      () => AreaRegistry(
        modules: [
          ShellModule(
            id: 'stray',
            area: const AreaById('nowhere'),
            pages: [_page('p')],
          ),
        ],
      ),
      _stateError(['"stray"', '"nowhere"']),
    );
  });
}
