import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';

const dataTeam = '11', fitting = '12', fleet = '13';

SharingGroup groupOf(
  String id,
  String label, {
  bool archived = false,
  int? ordinal,
  int? total,
}) => SharingGroup(
  id: id,
  label: label,
  archived: archived,
  ordinal: ordinal,
  total: total,
);

final knownGroups = [
  groupOf(dataTeam, 'Data team'),
  groupOf(fitting, 'Fitting managers'),
  groupOf(fleet, 'Fleet commanders'),
];

SharingRule ruleOf(
  SharingKind kind, [
  SharingLevel level = SharingLevel.never,
  bool administrators = false,
  bool everyMember = false,
  List<String> groupIds = const [],
]) => SharingRule(
  kind: kind,
  level: level,
  administrators: administrators,
  everyMember: everyMember,
  groupIds: groupIds,
);

/// All five kinds: those in [changed], and Never for the rest.
List<SharingRule> rulesOf([List<SharingRule> changed = const []]) => [
  for (final kind in SharingKind.values)
    changed.where((rule) => rule.kind == kind).firstOrNull ?? ruleOf(kind),
];

/// The policy of the approved screens.
final usualRules = rulesOf([
  ruleOf(SharingKind.values[0], SharingLevel.required, true),
  ruleOf(SharingKind.values[1], SharingLevel.required, false, true),
  ruleOf(SharingKind.values[2], SharingLevel.required, true, false, [dataTeam]),
  ruleOf(SharingKind.skills, SharingLevel.required, true),
]);

SharingPolicyVersion versionOf(
  int version, [
  List<SharingRule>? rules,
  SharingPolicySource source = SharingPolicySource.saved,
]) => SharingPolicyVersion(
  version: version,
  createdAt: DateTime(2026, 12, 22, 14, 5),
  source: source,
  rules: rules ?? usualRules,
);

/// The words for [versionOf]'s time.
const versionTime = 'Dec 22, 2026 14:05';

http.Response policyIs(
  SharingPolicyVersion? current, [
  List<SharingGroup>? groups,
]) => reply(
  SharingPolicyPage(
    status: AccessStatus.ok,
    current: current,
    groups: groups ?? knownGroups,
    historyDays: 7,
  ).toJson(),
);

http.Response saveIs(
  SharingSaveOutcome outcome, {
  SharingPolicyVersion? current,
  Map<SharingKind, List<String>> faults = const {},
}) => reply(
  SharingPolicySave(
    outcome: outcome,
    current: current,
    groups: knownGroups,
    faults: faults,
  ).toJson(),
);

http.Response versionsAre(
  List<SharingPolicyVersion> versions, [
  SharingPolicyVersion? previous,
]) => reply(
  SharingPolicyVersions(
    status: AccessStatus.ok,
    versions: versions,
    previous: previous,
    groups: knownGroups,
  ).toJson(),
);

http.Response groupsAre(List<SharingGroup> groups, [String? next]) => reply(
  SharingGroupPage(
    status: AccessStatus.ok,
    groups: groups,
    next: next,
  ).toJson(),
);

http.Response denied() => reply(
  SharingPolicyPage(status: AccessStatus.denied, groups: const []).toJson(),
);

/// Every text of a screen, in reading order.
List<String> textsOnScreen() => [
  for (final e in find.byType(RichText).evaluate())
    (e.widget as RichText).text.toPlainText(includePlaceholders: false),
];

/// Runs [body] on a desktop and, as "… on a phone", at 390 px.
void sharingTest(
  String name,
  Future<void> Function(WidgetTester t, SharingRig r) body, {
  SharingPolicyVersion? Function()? policy,
}) {
  for (final phone in [false, true]) {
    testWidgets(phone ? '$name on a phone' : name, (t) async {
      final rig = SharingRig(t, phone: phone)
        ..current = policy == null ? versionOf(3) : policy();
      await rig.open(policyPage, () => body(t, rig));
    });
  }
}

/// The policy page for a viewer who has the right, on a server in memory.
final class SharingRig extends CorpRig {
  SharingRig(super.t, {this.phone = false}) {
    offersPolicy = managesPolicy = true;
    surface = phone ? const Size(390, 844) : const Size(1440, 1080);
    replies['sharingPolicy'] = (_) => policyIs(current);
    replies['sharingPolicySave'] = (data) {
      saves.add(data);
      return answers.removeAt(0)();
    };
    replies['sharingPolicyGroups'] = (_) => groupsAre(knownGroups);
  }

  final bool phone;
  SharingPolicyVersion? current;

  /// What was sent to be saved.
  final saves = <Fields>[];

  /// What the next saves are answered with.
  final answers = <FutureOr<http.Response> Function()>[];

  Finder button(String label) => find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<ButtonStyleButton>(),
  );

  /// The segment of [level] in the panel of [kind].
  Finder level(SharingKind kind, SharingLevel level) =>
      find.byKey(ValueKey((kind, level)));

  Future<void> press(Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> choose(SharingKind kind, SharingLevel to) =>
      press(level(kind, to));

  Future<void> tick(SharingKind kind, String box) =>
      press(find.byKey(ValueKey((kind, box))));

  Future<void> escape() async {
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
  }

  /// Opens the form, asks for Optional skills and opens the review.
  Future<void> reviewSkills() async {
    await tap('Edit policy');
    await choose(SharingKind.skills, SharingLevel.optional);
    await tap('Review changes');
  }

  /// Whether the focus is on, or inside, the control that shows [label].
  void focused(String label) {
    final node = FocusManager.instance.primaryFocus!;
    final inside = find.descendant(
      of: find.byElementPredicate((e) => e == node.context),
      matching: find.text(label),
      matchRoot: true,
    );
    final spoken = find.descendant(
      of: find.byElementPredicate((e) => e == node.context),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label,
      ),
    );
    expect(
      inside.evaluate().isNotEmpty || spoken.evaluate().isNotEmpty,
      isTrue,
      reason: 'the focus is on ${node.context?.widget}, not on "$label"',
    );
  }

  /// The one live region that says [words].
  void announced(Pattern words) {
    final node = find.semantics
        .byPredicate(
          (node) =>
              node.getSemanticsData().flagsCollection.isLiveRegion &&
              node.getSemanticsData().label.contains(words),
        )
        .evaluate();
    expect(node, hasLength(1), reason: 'announces "$words"');
  }

  /// Every control is large enough on a phone, and nothing leaves the screen.
  void fits() {
    expect(t.takeException(), isNull);
    for (final e
        in find
            .byWidgetPredicate(
              (w) =>
                  w is ButtonStyleButton ||
                  w is IconButton ||
                  (w is Semantics && w.properties.checked != null) ||
                  (w is Semantics && w.properties.toggled != null),
            )
            .hitTestable()
            .evaluate()) {
      final box = e.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      expect(rect.left, greaterThanOrEqualTo(0), reason: '${e.widget}');
      expect(rect.right, lessThanOrEqualTo(surface.width));
      if (phone) {
        expect(rect.height, greaterThanOrEqualTo(44), reason: '${e.widget}');
      }
    }
  }
}
