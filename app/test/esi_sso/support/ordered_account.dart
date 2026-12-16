import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_client/kaname_client.dart';

import 'web_session_support.dart';

const orderedPath = '/api/memberRoster/ordered';
const legacyPath = '/api/memberRoster/page';

FakeBrowserServer accountServer() => FakeBrowserServer()
  ..accountVersion = 1
  ..signIn(refOf('a'), characterId: '1');

OrderedCharacter accountCard(
  int id, {
  String? name,
  bool rejected = false,
  bool device = false,
  String generation = '5',
  String revision = '0',
}) => OrderedCharacter(
  characterId: '$id',
  name: name ?? (id == 1 ? 'Aster Vey' : 'Pilot $id'),
  blocked: false,
  state: MemberState.member,
  revision: revision,
  reading: RosterReading(
    phase: device ? 'deviceReserved' : 'serverHeld',
    generation: generation,
    policy: 'optional',
    permission: device
        ? 'none'
        : rejected
        ? 'renew'
        : 'saved',
    canRead: !device && !rejected,
    needsRenewal: rejected,
  ),
);

OrderedRosterPage accountBatch(
  int start, {
  int total = 101,
  int renewals = 0,
  String run = 'one',
  OrderedCharacter Function(int)? card,
  int signer = 1,
}) {
  final make = card ?? accountCard;
  return OrderedRosterPage(
    status: OrderedRosterStatus.ok,
    main: make(1),
    signing: make(signer),
    characters: [
      for (var n = start; n < start + 50 && n <= total; n++) make(n),
    ],
    total: total,
    renewals: renewals,
    next: start + 50 <= total ? '$run.${start + 50}' : null,
    access: RosterAccess(
      rank: MemberState.member,
      tree: 'corporation',
      treeId: '20',
      contributors: [
        MemberCharacter(characterId: '1', name: 'Aster Vey', blocked: false),
      ],
      contributorCount: 1,
      corporationCount: 1,
      groupCount: 0,
      groups: [],
    ),
  );
}

extension AccountTab on WebTab {
  MemberRosterState get roster => container.read(memberRosterProvider);
  MemberRosterReady get loaded => roster as MemberRosterReady;
  MemberRosterNotifier get reader =>
      container.read(memberRosterProvider.notifier);
  Future<void> startRoster() async {
    container.listen(memberRosterProvider, (_, _) {});
    await settle();
  }
}
