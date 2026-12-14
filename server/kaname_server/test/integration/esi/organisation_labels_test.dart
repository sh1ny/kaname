import 'dart:async';

import 'package:kaname_server/src/esi/organisation_labels.dart';
import 'package:test/test.dart';

void main() {
  const corp = (alliance: false, id: 42);
  const alliance = (alliance: true, id: 42);
  test('Only a fifth live reference evicts the account’s oldest', () async {
    final held = Completer<PublicLabel?>();
    final labels = OrganisationLabels(
      now: () => DateTime.utc(2026),
      lookup: (_) => held.future,
    );
    final refs = [
      for (var i = 1; i <= 5; i++) labels.start(1, i, {corp}).reference!,
    ];
    expect(labels.start(1, 6, {}).reference, isNull);
    held.complete((name: 'North', ticker: 'N'));
    expect(await labels.collect(1, 1, refs.first), isNull);
    for (var i = 2; i <= 5; i++) {
      expect((await labels.collect(1, i, refs[i - 1]))!.single.name, 'North');
    }
  });
  test('128 live references never let another account evict one', () async {
    final held = Completer<PublicLabel?>();
    final labels = OrganisationLabels(
      now: () => DateTime.utc(2026),
      lookup: (_) => held.future,
    );
    final refs = [
      for (var i = 1; i <= 128; i++) labels.start(i, i, {corp}).reference!,
    ];
    expect(labels.start(129, 129, {corp}).reference, isNull);
    final latest = labels.start(128, 130, {corp}).reference!;
    held.complete((name: 'North', ticker: 'N'));
    expect(await labels.collect(128, 128, refs.last), isNull);
    expect((await labels.collect(128, 130, latest))!.single.name, 'North');
    for (var i = 1; i < 128; i++) {
      expect((await labels.collect(i, i, refs[i - 1]))!.single.name, 'North');
    }
  });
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
