import 'dart:async';

import 'package:kaname_server/src/esi/organisation_labels.dart';
import 'package:test/test.dart';

void main() {
  const corp = (alliance: false, id: 42);
  const alliance = (alliance: true, id: 42);
  test('Partial public data or picture failure', () async {
    var now = DateTime.utc(2026);
    var lookup = Completer<PublicLabel?>();
    final calls = <OrganisationKey>[];
    final labels = OrganisationLabels(
      now: () => now,
      lookup: (key) {
        calls.add(key);
        return key == corp ? lookup.future : Future.value(null);
      },
    );
    final batch = labels.start(1, 11, {corp, alliance});
    expect(batch.labels, isEmpty);
    final ref = batch.reference!;
    expect(await labels.collect(1, 12, ref), isNull);
    final same = labels.start(2, 12, {corp});
    lookup.complete((name: 'North', ticker: 'N'));
    expect((await labels.collect(1, 11, ref))!.single.name, 'North');
    expect(await labels.collect(1, 11, ref), isNull);
    expect((await labels.collect(2, 12, same.reference!))!.single.ticker, 'N');
    expect(calls, [corp, alliance]);
    now = now.add(const Duration(hours: 24));
    lookup = Completer<PublicLabel?>();
    final refresh = labels.start(1, 11, {corp});
    expect(refresh.labels.single.name, 'North');
    lookup.complete((name: 'New name', ticker: 'NN'));
    expect(
      (await labels.collect(1, 11, refresh.reference!))!.single.name,
      'New name',
    );
  });
  test(
    'a cancelled visit and overflow never enlarge the lookup queue',
    () async {
      var now = DateTime.utc(2026);
      final held = Completer<PublicLabel?>();
      final calls = <OrganisationKey>[];
      final labels = OrganisationLabels(
        now: () => now,
        lookup: (key) {
          calls.add(key);
          return held.future;
        },
      );
      final initial = labels.start(1, 11, {
        for (var i = 1; i <= 128; i++) (alliance: false, id: i),
      });
      expect(calls, hasLength(4));
      expect(labels.start(2, 12, {alliance}).reference, isNull);
      now = now.add(const Duration(seconds: 30));
      expect(await labels.collect(1, 11, initial.reference!), isNull);
      held.complete(null);
    },
  );
}
