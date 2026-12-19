// Each delivering scope is made from a lookup the path already does (design
// D6): no path gains a live-session lookup. The counts here come from the
// session store's lookup hook, so they include authentication and the
// stale-session middleware.
import 'package:kaname_client/kaname_client.dart' as wire;
import 'package:kaname_server/src/esi/member_roster_store.dart';
import 'package:kaname_server/src/esi/organisation_labels.dart';
import 'package:test/test.dart';

import '../support/cookie_session_pod.dart';
import '../support/test_access.dart';

const _hangGuard = Timeout(Duration(minutes: 3));

Matcher _http(int status) => isA<wire.ServerpodClientHttpException>().having(
  (e) => e.statusCode,
  'statusCode',
  status,
);

void main() {
  late CookiePod cookies;
  var lookups = 0;

  setUp(() async {
    lookups = 0;
    cookies = await CookiePod.start(onLiveLookup: () => lookups++);
    addTearDown(cookies.stop);
    addTearDown(cookies.close);
    MemberRosterStore.install(
      cookies.pod.pod,
      null,
      OrganisationLabels(
        now: () => cookies.now,
        lookup: (_) async => (name: 'North', ticker: 'N'),
      ),
    );
  });

  /// The headers a native app sends: a bearer and no cookie.
  Map<String, List<String>> bearer(CookiePilot pilot) => {
    'authorization': ['Bearer ${pilot.bearer}'],
    'x-forwarded-proto': ['https'],
    'x-forwarded-host': ['kaname.test'],
    'x-forwarded-for': ['192.0.2.1'],
  };

  /// Signs [character] in with an affiliation, so its roster starts a label
  /// batch, and returns the batch's reference.
  Future<({CookiePilot pilot, String reference})> batch(
    int character, {
    CookiePilot? signed,
  }) async {
    final pilot = signed ?? await cookies.signIn(character);
    await cookies.pod.pod.withSession(
      (s) => s.db.unsafeExecute('''
        INSERT INTO character_affiliation
          ("identityId", "corporationId", "observedAt", "lookupOrder")
        SELECT id, 42, '2026-12-09 10:00:00', 1 FROM esi_identity
        WHERE "characterId" = $character
        ON CONFLICT ("identityId") DO NOTHING
      '''),
      enableLogging: false,
    );
    // A fresh resolver per batch: a cached label would start no batch.
    MemberRosterStore.install(
      cookies.pod.pod,
      null,
      OrganisationLabels(
        now: () => cookies.now,
        lookup: (_) async => (name: 'North', ticker: 'N'),
      ),
    );
    final page = await cookies.client(bearer(pilot)).memberRoster.ordered(null);
    expect(page.status, wire.OrderedRosterStatus.ok);
    return (pilot: pilot, reference: page.labelRequest!);
  }

  test('roster labels make one lookup for a bearer request', () async {
    final (:pilot, :reference) = await batch(410);
    lookups = 0;

    final labels = await cookies
        .client(bearer(pilot))
        .memberRoster
        .labels(reference);

    expect(labels.single.name, 'North');
    // Authentication's lookup only: the label store and resolver add none.
    expect(lookups, 1);

    // A spent reference returns nothing, still with one lookup.
    lookups = 0;
    expect(
      await cookies.client(bearer(pilot)).memberRoster.labels(reference),
      isEmpty,
    );
    expect(lookups, 1);
  }, timeout: _hangGuard);

  test('roster labels make two lookups for a cookie request', () async {
    final (:pilot, :reference) = await batch(410);
    lookups = 0;

    final labels = await cookies
        .client(cookies.browserHeaders(pilot))
        .memberRoster
        .labels(reference);

    expect(labels.single.name, 'North');
    // The stale-session middleware's check stays, and authentication makes
    // the scope; the label store and resolver add none.
    expect(lookups, 2);
  }, timeout: _hangGuard);

  test('roster labels go only to the session that started them', () async {
    final (:pilot, :reference) = await batch(410);
    // Another session of the same account.
    final sibling = await cookies.signIn(410);
    expect(sibling.accountId, pilot.accountId);
    expect(
      await cookies.client(bearer(sibling)).memberRoster.labels(reference),
      isEmpty,
    );
    // Another account.
    final stranger = await cookies.signIn(411, owner: 'other');
    expect(stranger.accountId, isNot(pilot.accountId));
    expect(
      await cookies.client(bearer(stranger)).memberRoster.labels(reference),
      isEmpty,
    );
    // The original session still collects its batch once.
    final labels = await cookies
        .client(bearer(pilot))
        .memberRoster
        .labels(reference);
    expect(labels.single.name, 'North');
  }, timeout: _hangGuard);

  test('roster labels are denied to a revoked session', () async {
    final (:pilot, :reference) = await batch(410);
    await cookies.end(pilot);
    lookups = 0;

    await expectLater(
      cookies.client(bearer(pilot)).memberRoster.labels(reference),
      throwsA(_http(401)),
    );
    expect(lookups, 1);
  }, timeout: _hangGuard);

  test('each migrated read keeps its live-lookup count', () async {
    final pilot = await cookies.signIn(410);
    await cookies.pod.pod.withSession(
      (s) => s.db.transaction(
        (tx) => assignTestAdministrator(s, tx, pilot.accountId),
      ),
      enableLogging: false,
    );
    final client = cookies.client(bearer(pilot));
    // Authentication's lookup plus the path's own, as before the change:
    // the store's viewerById for call-log rows and the roster page, and the
    // capability gate's exact projection for the others; the group index
    // also takes its permit's projection (design D6). The benchmark measured
    // the same esi_session reads on main and on this branch.
    final reads = <String, (int, Future<Object?> Function())>{
      'call log rows': (2, () => client.esiCallLog.ownRows(null)),
      'route totals': (2, client.esiCallLog.routeCounts),
      'roster page': (2, () => client.memberRoster.ordered(null)),
      'group index': (3, () => client.accessControl.groupIndex(null, null)),
      'capability summary': (2, client.accessControl.summary),
    };
    for (final MapEntry(key: name, value: (expected, read)) in reads.entries) {
      lookups = 0;
      final reply = await read();
      expect('$reply', contains('"status":"ok"'), reason: name);
      expect(lookups, expected, reason: name);
    }
  }, timeout: _hangGuard);
}
