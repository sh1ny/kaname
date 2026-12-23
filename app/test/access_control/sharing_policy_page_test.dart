import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';
import 'sharing_support.dart';

void main() {
  // POL2
  sharingTest('every kind shows level, audience and lifetime under the notice', (
    t,
    r,
  ) async {
    r.focused('Sharing policy');
    expect(
      find.text('What this Kaname asks members to share, and who may see it.'),
      findsOneWidget,
    );
    expect(find.text("Nobody sees another member's data yet"), findsOneWidget);
    expect(find.text('Version 3, saved $versionTime'), findsOneWidget);
    expect(find.text('Kind of data'), r.phone ? findsNothing : findsOneWidget);
    expect(find.text('Asked for'), r.phone ? findsNWidgets(5) : findsOneWidget);
    for (final row in [
      ['Characters and alts', 'Required', 'Administrators', 'Current only'],
      ['Corporation and alliance', 'Required', 'Every member', 'Current only'],
      [
        'Member state and groups',
        'Required',
        'Administrators, Data team',
        'Current only',
      ],
      ['EVE request history', 'Never', 'Only the member', '7 days'],
      ['Skills', 'Required', 'Administrators', 'Current only'],
      [
        'Never shared',
        'Signed-in devices and EVE permissions. Only the pilot sees their own.',
      ],
    ]) {
      expect(_rows(), contains(orderedEquals(row)));
    }
    r.fits();
  });

  // POL1
  sharingTest(
    'no policy says what that means and offers Make a policy',
    policy: () => null,
    (t, r) async {
      r.focused('Sharing policy');
      expect(find.text('No sharing policy yet'), findsOneWidget);
      expect(
        find.text(
          'Kaname asks for no EVE permissions, and nobody sees another '
          "member's data. Make a policy to choose what members are asked to "
          'share.',
        ),
        findsOneWidget,
      );
      expect(find.text('Edit policy'), findsNothing);
      expect(find.text('Earlier versions'), findsNothing);
      r.fits();
      await r.tap('Make a policy');
      // POL12
      r.focused('Make a policy');
      expect(
        find.text("Members aren't asked for it, and nobody else sees it."),
        findsNWidgets(4),
      );
      expect(
        find.text(
          "Kaname doesn't read skills. Pilots can't read their own here "
          'either.',
        ),
        findsOneWidget,
      );
      // All Never is a policy too.
      await r.tap('Review changes');
      expect(find.text('Asked for: Never.'), findsNWidgets(5));
      expect(find.textContaining('It was'), findsNothing);
      expect(find.textContaining('It becomes version 1'), findsOneWidget);
    },
  );

  // POL3
  sharingTest(
    'a copied version says so with its date',
    policy: () => versionOf(
      1,
      rulesOf([ruleOf(SharingKind.skills, SharingLevel.required)]),
      SharingPolicySource.imported,
    ),
    (t, r) async {
      expect(
        find.text(
          "Version 1, taken over from this server's settings on $versionTime",
        ),
        findsOneWidget,
      );
      expect(
        _rows(),
        contains(
          orderedEquals([
            'Skills',
            'Required',
            'Only the member',
            'Current only',
          ]),
        ),
      );
      r.replies['sharingPolicyVersions'] = (_) => versionsAre([r.current!]);
      await r.tap('Earlier versions');
      expect(
        find.text(
          "Taken over from this server's settings. Skills was Required, and "
          'everything else Never.',
        ),
        findsOneWidget,
      );
      r.fits();
    },
  );

  // POL4
  for (final phone in [false, true]) {
    testWidgets('a failed read offers Try again and no edit command'
        '${phone ? ' on a phone' : ''}', (t) async {
      final r = SharingRig(t, phone: phone)..current = versionOf(3);
      final working = r.replies['sharingPolicy']!;
      r.replies['sharingPolicy'] = (_) => failure();
      await r.open(policyPage, () async {
        r.announced("Kaname couldn't load the sharing policy.");
        expect(find.text('Edit policy'), findsNothing);
        expect(find.text('Earlier versions'), findsNothing);
        r.fits();
        await r.tap('Try again');
        r.focused('Try again');
        final late = Completer<http.Response>();
        r.replies['sharingPolicy'] = (_) => late.future;
        await t.tap(find.text('Try again'));
        await t.pump();
        r
          ..focused('Try again')
          ..announced('Loading the sharing policy');
        late.complete(working({}));
        await t.pumpAndSettle();
        r.focused('Sharing policy');
        expect(find.text('Edit policy'), findsOneWidget);
      });
    });
  }

  // POL5
  for (final phone in [false, true]) {
    testWidgets('an archived group keeps its name and its tag'
        '${phone ? ' on a phone' : ''}', (t) async {
      final r = SharingRig(t, phone: phone);
      r.replies['sharingPolicy'] = (_) => policyIs(versionOf(3), [
        groupOf(dataTeam, 'Data team', archived: true),
      ]);
      await r.open(policyPage, () async {
        expect(find.text('archived'), findsOneWidget);
        expect(
          _rows(),
          contains(contains('Administrators, Data team, archived')),
        );
        expect(
          find.text(
            'An archived group is still named here. Nobody gets access '
            'through it.',
          ),
          findsOneWidget,
        );
        await r.tap('Edit policy');
        expect(find.text('Data team'), findsNothing);
      });
    });
  }

  // POL28, POL29
  sharingTest('twenty versions show their changes and Show more reaches the '
      'first', (t, r) async {
    r.current = versionOf(23);
    // Odd versions show Data team, even ones don't.
    SharingPolicyVersion numbered(int n) => versionOf(
      n,
      rulesOf([
        ruleOf(SharingKind.skills, SharingLevel.required, true, false, [
          if (n.isOdd) dataTeam,
        ]),
      ]),
    );
    r.replies['sharingPolicyVersions'] = (data) => switch (data['before']) {
      null => versionsAre([
        for (var n = 23; n > 3; n--) numbered(n),
      ], numbered(3)),
      4 => versionsAre([for (var n = 3; n > 0; n--) numbered(n)]),
      final other => throw StateError('asked before $other'),
    };
    await r.tap('Earlier versions');
    r.focused('Versions');
    expect(find.text('Hide earlier versions'), findsOneWidget);
    expect(
      find.text(
        'Who may see it: Administrators and Data team. '
        'It was Administrators.',
      ),
      findsNWidgets(10),
    );
    expect(find.text('Version 4'), findsOneWidget);
    expect(find.text('Version 3'), findsNothing);
    expect(find.textContaining('Asked for:'), findsNothing);
    r.fits();
    await r.tap('Show more');
    r
      ..announced('3 more versions shown.')
      ..focused('Version 3');
    expect(find.text('The first policy.'), findsOneWidget);
    expect(find.text('Asked for: Required.'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    await r.tap('Hide earlier versions');
    r.focused('Earlier versions');
    expect(find.text('Version 3'), findsNothing);
  });

  sharingTest('an archived group is marked in the versions too', (t, r) async {
    SharingPolicyVersion named(int n, List<String> groups) => versionOf(
      n,
      rulesOf([
        ruleOf(SharingKind.skills, SharingLevel.required, true, false, groups),
      ]),
    );
    r.replies['sharingPolicyVersions'] = (_) => reply(
      SharingPolicyVersions(
        status: AccessStatus.ok,
        versions: [
          named(3, ['21']),
          named(2, [dataTeam]),
        ],
        previous: named(1, []),
        groups: [
          groupOf(dataTeam, 'Data team', archived: true),
          groupOf('21', 'Data team'),
        ],
      ).toJson(),
    );
    await r.tap('Earlier versions');
    for (final line in [
      'Who may see it: Administrators and Data team. '
          'It was Administrators and Data team (archived).',
      'Who may see it: Administrators and Data team (archived). '
          'It was Administrators.',
    ]) {
      expect(find.text(line), findsOneWidget);
    }
    r.fits();
  });

  sharingTest('a failed part keeps the listed versions', (t, r) async {
    r.replies['sharingPolicyVersions'] = (_) => failure();
    await r.tap('Earlier versions');
    r
      ..announced("Kaname couldn't load the earlier versions.")
      ..focused('Try again');
    r.replies['sharingPolicyVersions'] = (data) => data['before'] == null
        ? versionsAre([versionOf(3)], versionOf(2))
        : failure();
    await r.tap('Try again');
    expect(find.text('Version 3'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await r.tap('Show more');
    expect(find.text('Version 3'), findsOneWidget);
    r
      ..announced("Kaname couldn't load the earlier versions.")
      ..focused('Try again')
      ..fits();
  });

  testWidgets('both themes and large text fit a phone', (t) async {
    final r = SharingRig(t, phone: true)
      ..dark = true
      ..textScale = 2
      ..current = versionOf(3);
    await r.open(policyPage, () async {
      r.fits();
      await r.tap('Edit policy');
      r.fits();
    });
  });
}

/// The table's rows as a screen reader finds them, without the muted lines.
List<List<String>> _rows() {
  final rows = <List<String>>[];
  for (final row
      in find
          .byWidgetPredicate(
            (w) => w is Semantics && w.properties.role?.name == 'row',
          )
          .evaluate()) {
    rows.add([
      for (final cell
          in find
              .descendant(
                of: find.byElementPredicate((e) => e == row),
                matching: find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.role?.name == 'cell',
                ),
              )
              .evaluate())
        (cell.widget as Semantics).properties.label!,
    ]);
  }
  return rows;
}
