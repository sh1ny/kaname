# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | A new policy store that the grant checks, the roster, the access endpoint and start-up depend on, and a new Corp page. |
| T2 State (persistent state, caches, 3+ state machine) | yes | A new append-only table. The editor moves between reading, editing, reviewing, saving, unknown and conflict. |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Two editors can save at once, a policy can change while a pilot is at EVE, and session ends race stream deliveries. |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | A migration, four endpoint methods, and an operator setting that turns into stored data. |
| T5 Volume (grows without a fixed bound) | no | A version is added only by a person's confirmed save. Reads are paged (D6). |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | The policy decides which EVE permissions Kaname holds and will decide who sees members' data. |

TIER: FULL

## Context

The proposal says why. What the approach builds on, under `server/kaname_server/lib/src/` unless a full path is given:

- **One parsed setting decides permissions today.** `ScopePolicy.parse(env['KANAME_ESI_SCOPE_POLICY'])` runs once at start (`esi/server_sso.dart:132`) and `ServerSsoGrants` keeps the result in a field (`esi/server_sso_grants.dart:37`). The roster gets the same object through an `Expando` (`esi/member_roster_store.dart:60`, `86`, `142-147`).
- **A permission is tied to a fingerprint.** The fingerprint is a hash of the revision number, the enabled modules and the level of each permission class (`packages/kaname_esi_sso/lib/src/scope_policy.dart:47-63`). A saved permission works only while its stored fingerprint equals the current one (`server_sso_grants.dart:529-560`), and an approval that comes back under a different fingerprint is refused (`server_sso_grants.dart:349-355`).
- **A refresh under a changed policy retires the credential.** `refresh` checks the policy before and after it calls EVE, and a mismatch returns `VaultRefreshUnverifiedGrant` (`server_sso_grants.dart:566-650`). The vault then marks the credential dead (`packages/kaname_esi_vault/lib/src/vault.dart:309`), and a dead credential shows as needing sign-in again (`esi/character_permission.dart:62-75`). Until now the policy couldn't change while the server ran.
- **Capabilities are declared, then granted.** `Capability(id, kind, {protectedGroupGrant})` (`access_control/capability_catalogue.dart:16`) covers "administrators hold it, and a group can get it" without new code. `AccessGroupStore.right` accepts any ordinary capability (`access_control/access_group_store.dart:634-667`). `CapabilityGate.authorize` checks the live session and the right inside the caller's transaction (`access_control/capability_gate.dart:123`).
- **The access endpoint has its own limits.** Four calls at a time, 8 KB per body and an allow-list of methods (`access_control/access_control_ingress.dart:11-36`).
- **Groups are archived, never deleted.** `AccessGroupRow` keeps its name and an `archivedAt` time, so a policy can always name a group it mentions.
- **The send-time check misses a rejoin.** `SubjectsCurrentQuery` compares the character, its ownership generation and the blocked flag, but not `membershipRevision` (`esi/sso_sessions.dart:107-136`), which goes up on every link and unlink (`esi/sso_sessions.dart:889-892`).
- **A refresh can find a transfer.** It then runs `transferRefresh` through `CharacterRead.write`, which owns its transaction and has no wake list (`esi/server_sso_grants.dart:594-614`, `privacy/character_read.dart:133-168`).
- **No production code queues a wake.** `SessionEnd` deletes a session and publishes nothing (`privacy/session_end.dart:10-40`). `Opener.wakeAfterCommit` works only in a run that owns its transaction (`privacy/privacy_scope.dart:557-567`). Remote sign-out, unlink and undo link run inside a transaction their caller owns (`esi/session_management.dart:220-268`, `esi/member_accounts.dart:434`, `635`). Sign-in evicts the oldest sessions inside `Issuance.run`, which has no wake list (`privacy/issuance.dart:36-66`, `esi/sso_sessions.dart:1069-1080`).
- **The app assumes one Corp page and one right.** Corp is listed by `managesGroups` (`app/lib/shell/logic/area_visibility.dart:37-46`), the only Corp path is a constant (`app/lib/access_control/logic/access_visibility.dart:7`), and the static-data right is named in the rights box, the editor, the list subtitle and the removal texts (`app/lib/access_control/ui/corp_rights.dart`, `logic/corp_edit.dart:155-202`, `ui/corp_lists.dart:372-379`, `ui/corp_confirmation.dart:213-278`).

## Decisions

### D1: One append-only table of versions

- **Choice:** The table `sharing_policy_version` has `version` (unique), `createdAt`, `source` (`imported` or `saved`), `esiRevision` and `rules`. `rules` is a list of the serializable model `SharingRule`: `kind`, `level`, `administrators`, `everyMember` and `groupIds`. Serverpod stores such a list as JSON. The row with the highest version is current. No code updates or deletes a row. `kind` is a server enum with five values, and an exhaustive switch maps each to its `DataClass`. A test fails when a shareable `DataClass` has no kind. A kind missing from an older row reads as Never with an empty audience. The privacy catalogue lists the table as an org record. The table holds no person.
- **Rejected:** One row per kind and version with a group link table, because every read needs the whole version, and the foreign keys buy nothing when groups are never deleted. A separate "current" pointer, because it could disagree with the highest version.
- **Reversal cost:** medium
- **Important:** yes, `member-consent` will refer to these version numbers
- **Chosen by:** agent

### D2: Read the current policy in the transaction that decides

- **Choice:** `SharingPolicyStore.scopePolicy(session, tx)` reads the current version by its unique index and returns the matching `ScopePolicy`. The parsed setting is kept only as the answer while no version exists. There is no cache. The callers read it at these points:

| Decision | Where the policy is read |
|---|---|
| Start an Allow | the transaction that builds the request (`ServerSsoGrants.request`) |
| Save a returned approval | inside `_activate`, in its write transaction. The comparison before that transaction goes away. |
| Old-client opt-in | inside `_optIn`'s transaction |
| Skills read | the admission transaction (`ServerSsoSkills._admit`) |
| Token refresh | the pin step, just before EVE is called (D3) |
| Handover to or from a computer, of the character that signed in as of any other | inside the transactions of `prepareTake`, `takeIntent` and `canJoin`. The `permitsJoin` check moves from the route into `canJoin`. |
| Roster and account details | the read's own transaction |

- **A read that was admitted may finish.** A Skills read is decided in its admission transaction. If the level changes after that, this one read of the pilot's own skills can still go to EVE. The next one is refused. An approval that commits in the same instant as a policy change is stored under the old fingerprint, so it is unusable until that level returns.
- **A new EVE owner comes first.** When a returned approval proves that the character changed EVE accounts, that is recorded even if the level changed meanwhile. The approval itself is refused either way.
- **Rejected:** A cached policy with invalidation, because a missed invalidation would keep asking for a permission the organisation stopped. One indexed row costs less than the reads around it.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D3: The fingerprint depends only on the Skills level

- **Choice:** `ScopePolicy.forSkills(revision, level)` builds the policy with the `personalSkills` module enabled and the given level. `revision` is the version row's `esiRevision`. The import copies the number from the setting, a new install uses 1, and every later version copies it from the version before. So saving another kind, an audience, or the same Skills level keeps every permission, and any change of the Skills level stops them until the level is restored (S5).
- **The parser keeps what it read.** `ScopePolicy` gains a readable `revision` and Skills level, so the import copies the real revision (37 stays 37). The fingerprint and the saved opt-ins stay the same, for Required and for Optional.
- **A policy change is never an EVE rejection.** `esi-sso` forbids counting it as one. Refresh changes in two places:
  - At the pin, when the holder row and credential still match and only the policy or the opt-in no longer fits, refresh returns the existing `VaultRefreshTemporaryFailure`. EVE isn't called, and the credential stays saved.
  - After the exchange, the second check compares these fields with what was pinned: the authorization (character, vault generation, holder), the phase, the blocked mark, the grant fingerprint and the requested scopes. The granted scopes must match the pinned ones. It no longer asks the current policy, and it ignores the bookkeeping of an unfinished handover (`takeClosures`, `lastTakeClosureAt`), which can change during the exchange. So a token that EVE rotated is stored and the admitted read finishes. A changed holder, owner, generation or scope is refused as today.
- **Rejected:** Marking the credential dead when the level changes during a refresh, because the pilot would be told that EVE rejected it.
- **Rejected:** The version number as the revision, because any save would stop every permission.
- **Reversal cost:** medium
- **Important:** yes, decides when members must approve again
- **Chosen by:** user for the behaviour (S5), agent for the mechanism

### D4: The setting is copied once, by whoever comes first

- **Choice:** `SharingPolicyStore.ensureImported` runs after the server starts and before the editor reads or saves a policy. When no version exists and the setting parses, it inserts version 1 with `insert(..., ignoreConflicts: true)`, so two servers make one row. Skills becomes Required or Optional when the module is enabled with that level, else Never. The other kinds are Never with an empty audience. A failure at start is logged and doesn't stop the server. When a version exists, start-up logs one line saying the setting is ignored and can be removed. The line that says the setting can be removed is logged only after the insert's commit is confirmed. An invalid setting logs one line without its value. With no version and no setting, start-up logs that no sharing policy exists. Neither a missing nor an invalid setting makes a version.
- **Given permissions stay valid**, because version 1 gives the same fingerprint as the setting (D3). The migration only creates an empty table and touches no permission, opt-in or credential row. The production install is live since 2026-12-22 with Skills at Required, so real pilots depend on this. Task 3.1 tests it with rows as today's build writes them: the test holds the expected fingerprints as literal values taken from the code before this change, so a change in how they are computed fails it. The test also reads with an expired token, and again after the setting is removed.
- **What the operator does at the upgrade:**
  1. Keep a copy of the setting and the vault key. Leave the setting in the environment.
  2. Stop `caddy`, so nobody can use the site, then stop `server`.
  3. Back up Postgres.
  4. Run the new `migrate` service and start the new `server`, with `caddy` still stopped. Server and app builds go together, as for the last upgrade.
  5. Look for the log line that says the setting became version 1, and go on only when it is there. If the log says the copy failed, leave the setting in place and start `server` again. If it says the setting is missing or invalid, correct it and start `server` again. No version was made, so nothing is lost, and the permissions work once the setting is right.
  6. Start `caddy`. Open the skills of a character that had allowed them. They load without a visit to EVE. Then open Corp, Sharing policy, and check that Skills has the level the setting had, which is Required on the production install.
  7. Remove the setting at the next planned restart.
- **Going back is supported only while the site is still closed**, so before step 6. The older release's `migrate` step refuses a newer database. Going back therefore means `caddy` still stopped, the older builds, the backup from step 3, the same vault key and the setting. Nobody has used the new server by then, so no pilot loses anything. The operator first follows the README's existing rule about computers that control reading. The next upgrade starts from the setting again and makes version 1 again.
- **After the site has opened, a fault is repaired with a corrected build** on the current database. The README tells the operator not to restore the backup from step 3 then, because that would bring back rights and sessions removed since, and lose links and permissions made since.
- **Accepted:** a serious fault found after opening can't be undone quickly. It lasts until a corrected build is ready, and the operator can stop `caddy` meanwhile. Before opening, the log line is the operator's only proof, because the skills check in step 6 needs the open site. If that check fails, the saved permissions are still in the database for the corrected build.
- **Rejected:** Importing inside the migration, because SQL can't read the server's environment. Refusing to start when the copy fails, because sign-in would stop for a setting that still works. Restoring the backup after the site has opened, because removed rights and sessions would come back.
- **Reversal cost:** medium
- **Important:** yes, changes a running install
- **Chosen by:** agent (S7) for the copy, user for the limit on going back (owner, 2026-12-22)

### D5: A save names its base version

- **Choice:** `save(base, rules)` works in this order. `base` is 0 when the editor saw no policy.
  1. Check the right.
  2. Check the content: exactly five kinds, no duplicates, at most 20 distinct groups per kind, an empty audience at Never. Wrong content is `invalid`.
  3. Run `ensureImported`.
  4. If the content equals the current version, the reply is `saved` with that version, whatever `base` is. Nothing is added.
  5. If `base` isn't the current version, the reply is `changed` with the current policy.
  6. Check that every chosen group is active and ordinary. If not, the reply is `refused` with the kinds and groups at fault.
  7. Insert `base + 1` with `ignoreConflicts`. An empty result means another save won, and the server continues at step 4.

  A failure before the commit is `unavailable`. When the commit's own answer is lost, the reply is `unconfirmed`, as group changes already do (`access_group_store.dart:1183-1186`), and the app treats it like a lost reply. A missing right is the ordinary refusal. The Administrators group as a chosen group is `refused` in step 6, because only the database knows which group it is. The order of kinds and groups doesn't matter in a comparison. "No policy" equals nothing, so a first policy with every kind at Never is saved as version 1. Step 4 comes before step 6, so a repeated save still reports success when one of its groups was archived meanwhile.
- **After a lost reply** the form can't be edited until Check has an answer, so what was sent and what is on screen stay the same. Check reads the current policy and says only what that proves:
  - The content is equal: it is in use, and the page shows the version.
  - The version is still `base`: it isn't saved yet. The first try may still commit, so the text says "yet". Saving the same content again is safe, because only one row can hold `base + 1`. If the editor changes the form and saves, a late first try makes that save `changed`. If that second save fails, its failure proves nothing about the first try. So until a newer version is seen, the message is the second text of POL23.
  - Anything else: the policy is another one now. The text doesn't claim that the editor's save failed, because it may have been saved and then replaced.
- **Rejected:** A lock on the policy, because the unique version does the same job. A request key as group creation has, because the base version identifies the save already.
- **Accepted:** a group archived in the same instant as the save can stay in the version. It gives nobody access (D7) and the page marks it.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D6: Four methods on the access endpoint, one capability

- **Choice:** `accessControl` gains `sharingPolicy()`, `sharingPolicyVersions(before)`, `sharingPolicyGroups(after)` and `sharingPolicySave(base, rules)`. Each runs in one transaction with `CapabilityGate.bound` limits and calls `gate.authorize` with `sharingPolicyCapability` first. That is `Capability('sharing-policy.manage', CapabilityKind.ordinary, protectedGroupGrant: true)`. The versions page returns 20 versions plus the one before them, so the app can say what each changed. The groups page returns 50 active ordinary groups as ID and name. Policy replies carry the current names and archived marks of the groups they mention, and the number of days that request history is kept, taken from the store's own constant. Two active groups can have the same name, so a group in a reply carries its place and count among equals when there are more than one, as rows of people do. Group rows are read only through `AccessGroupStore`, as `capability_boundary_test.dart` demands, and the new protected calls join that test's list. The names join the ingress allow-list. A largest save is about 3 KB, under the 8 KB limit.
- **A server with a state policy** (ADR 0022) can also grant this capability to a member state in its configuration, as with every ordinary capability.
- **Editors see group names.** A person who holds only this right sees the names of all active groups, because they need them to choose an audience. They see no members, managers or counts.
- **Rejected:** A new endpoint, because it would repeat the limits, the session rules and their tests.
- **Reversal cost:** low
- **Important:** yes, a new right and a new view of group names
- **Chosen by:** user for the right (S6). Agent for group names, confirmed by the owner with the design approval on 2026-12-22 (item 621).

### D7: The privacy scope ignores audiences, and a test proves it

- **Choice:** `PrivacyScopes` doesn't read the audience, so what a viewer sees doesn't change. Its doc comment says that a saved audience is not permission and that `member-consent` adds the rule. A database test compares an administrator's reads under two policies with the same levels, one with empty and one with the widest audiences. They must be equal and hold nothing of another account. A comparison with no policy would differ in the viewer's own Skills state, so the test doesn't make it. When audiences are enforced, "every member" means accounts whose member state is Member, and an archived group means nobody. ADR 0029 records both.
- **What "feeds the privacy scope" means here:** the stored rule per `DataClass`, readable in a transaction, is the input `member-consent` needs. No unused audience function is written now.
- **Rejected:** An audience check that always answers no, because code without a caller goes stale.
- **Reversal cost:** low
- **Important:** yes, binds `member-consent`
- **Chosen by:** user for the behaviour (S1), agent for the shape

### D8: Session ends wake their account's streams

- **Choice:** Two fixes in the privacy module, in the first task group.
  - `ScopedSubject` gains `membership`, filled from the `membershipRevision` that the fragments already project (`privacy/fragments.dart:107`, `130`). `SubjectsCurrentQuery` compares it.
  - `Opener.sessionsEnded(account)` queues one wake for each `DataClass` of the account. Every path that deletes a live session calls it when the delete removed a row: `SessionEnd` by reference and by bearer, remote sign-out, eviction at sign-in, unlink, undo link, a link that absorbs another account, and transfer, also when a token refresh discovers it.
  - For this, every run on those paths needs a commit to follow. `SessionEnd` moves onto `_mutation`, which owns its transaction. `Issuance.run` and `CharacterRead.write` get the wake list `_mutation` has, and keep their abort and failure results. The three paths whose caller owns the transaction open it through `PrivacyScopes.transaction(session, body)`. It keeps the wake list for that transaction, takes over a savepoint's wakes when the savepoint is released, publishes after the commit, and reports an unknown commit to the gate.
  - Without an installed publisher, `sessionsEnded` does nothing. A run with no commit to follow throws, so a missed path fails its test.
- **A failed wake doesn't fail the sign-out.** The existing publisher closes the account's streams of that data class instead (`privacy/scoped_wakes.dart:51-66`). The other classes get their wakes, so every stream is either checked or closed.
- **Expired sessions queue nothing.** The next delivery check closes them, as today. The findings are about sign-out and revocation.
- **Rejected:** Closing the account's streams straight away, because the viewer's other devices would lose theirs too. A database trigger, because nothing else here publishes from SQL.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D9: A second Corp page and a list of rights

- **Choice:** The page is `/corp/sharing-policy`. Groups and access stays under the sidebar section "People", and Sharing policy sits under a new section "Rules". Corp is listed when either page is allowed, and opens the first allowed one. Each Corp page names the condition that lists it, and the frame takes the section from the page.
  - The policy page uses the same access check as Groups and access. `isAccessDestination` learns the second path. In `connected_access.dart`, "had a Corp right before" covers both rights, so a person who loses their last right on either page gets the same fresh check of their account. The logic for one opened group stays with the first page. The signed-out page names the destination "Corp" for both.
  - State is a `Notifier` with sealed states in `logic/`, as `docs/guides/riverpod.md` asks. The unsaved draft belongs to the signed-in account and server. It survives a recheck and a visit to another page. Cancel, a confirmed save, sign-out, another account, or a confirmed loss of the right removes it. It is never written to the device.
  - `corp_rights`, `corp_edit`, the list subtitle and the removal texts work from one list of the ordinary rights the app knows, shown only when the server offers them. An unknown right stays hidden, as today.
- **An older server** never offers the capability, so the page isn't listed and its address gives the ordinary refusal. No extra state is needed.
- **Rejected:** A tab inside Groups and access, because a person with only this right can't open that page.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent, following the approved Corp mockups

### D10: Tests at the cheapest layer

- **Choice:** Content checks, comparison, import mapping, fingerprints and the words for changes are unit tests. The database gets what only it can prove: a unique version under two saves, the right checked in the same transaction, stopped and restored permissions, the import race, the audience proof and the wake paths. That is about 32 tests, nearly all in three new files, with one more in each of three existing files. Files of that kind take 2 to 7 seconds each in the server job today, so the estimate is 20 to 30 seconds more. The job took between 15 min 32 s and 17 min 44 s in four recent runs and was cancelled at 20 min once. The limit is 30 minutes since PR 94 (`1b447c7`), so about 12 minutes are free, and this change doesn't touch the CI file. Tests whose setup is the environment policy keep it, because it still works while no version exists.
- **Rejected:** Endpoint tests for each content rule, because every case would need a database.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D11: A new install starts with no policy

- **Choice:** No version, no permission requests, and a page that offers Make a policy. The account page's text for a missing policy becomes "This Kaname hasn't chosen which EVE permissions to ask for, so nothing can be allowed or read yet." It also fits an invalid setting.
- **Rejected:** A default policy, because the server would ask members for data before anyone in the organisation decided to.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** agent, shown to the owner as an assumption

### D12: The approved look is binding

- **Choice:** The section "Screens" below describes every state in full. The builder follows it without needing any file outside this repository.
- **Rejected:** Pointing to the mockup files, because the builder may not have them.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent
- **Accepted differences:** The owner accepted these on 2026-12-23. Everything else follows the approved look.
  1. Dates use the app's format, `Dec 22, 2026 14:05`.
  2. The frame around the page stays as shipped: sidebar indent, the "Signed in" button, the search text and the 44 px phone top bar.
  3. Icons are the app's Material icons, which are a little heavier.
  4. Some lines break at other words, and dialogs on phones use the full width.
  5. The review lists the changed kinds in the page's order.
  6. On a phone the "archived" tag follows the group name.
  7. Outside the list of rights, the group and Administrators pages keep their shipped look. The archive question keeps two shipped sentences: that the managers lose the group, and that its lists are deleted.
  8. The comparison pictures used slightly different sample data in POL32 and show no focus ring in POL14, because a mouse click selected the row. The product is not affected.
  9. In the review and in the earlier versions an archived group reads "Data team (archived)". The table keeps the small tag.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | What a policy does now | Decides permission requests only; the page says so | Show data without consent; wait for `member-consent`; merge both | low | yes | user |
| S2 | Kinds listed | The five shareable classes | Only Skills; greyed future rows | low | yes | coordinator, shown to the owner |
| S3 | Audiences | Administrators, every member, groups, in any mix | Leave one out; directors | medium | yes | user |
| S4 | How long data is kept | Shown as facts, setting in M5 | Choice for request history; settings that do nothing | low | yes | user |
| S5 | Change of the Skills level | Stops permissions, restoring brings them back, review warns | Keep them between Required and Optional | medium | yes | user |
| S6 | Who may edit | Administrators, who can give the right to a group | Administrators only; nobody at first | low | yes | user |
| S7 | Existing install | Setting becomes version 1; new install has none | Enter it again; setting as override | medium | yes | agent, shown to the owner |
| S8 | Stream findings | Fixed first, no live topic scoped | Leave them for later | low | no | user |
| S9 | Who saved a version | Not stored, date only | Store the name | low | yes | agent, shown to the owner |
| S10 | CI time | CI file unchanged, cheap tests | Split settlement tests; stay at 20 minutes | low | no | user |
| D1 | Storage | One append-only table, rules as JSON | A row per kind; a current pointer | medium | yes | agent |
| D2 | Reading the policy | In the deciding transaction, no cache | Cache with invalidation | low | no | agent |
| D3 | Fingerprint | Copied revision and Skills level only | Version number as revision | medium | yes | user (behaviour), agent (mechanism) |
| D4 | Copying the setting | Once, after start or on first editor use; going back only while the site is closed | In the migration; refuse to start; restore a backup after opening | medium | yes | agent (copy), user (going back) |
| D5 | Concurrent saves | Base version and a unique number | Policy lock; request key | low | no | agent |
| D6 | Operations and right | Four methods on `accessControl`, one ordinary capability; editors see group names | A new endpoint | low | yes | user (right), agent (group names, confirmed by the owner) |
| D7 | Privacy scope | Audiences stored, not read; a test proves it | A check that always says no | low | yes | user (behaviour), agent (shape) |
| D8 | Session ends | One queued wake per class; membership compared at send | Close all streams; database trigger | low | no | agent |
| D9 | App | Second Corp page, kept draft, one list of rights | A tab in Groups and access | low | no | agent |
| D10 | Tests | Cheapest layer, about 32 with a database | Endpoint test per content rule | low | no | agent |
| D11 | New install | No policy and no requests | A default policy | low | yes | agent, shown to the owner |
| D12 | Look | Described in full here | Refer to files outside the repository | low | no | agent |

## Screens

The look below is part of the plan and binds the builder. All pieces are existing Ember pieces from `DESIGN.md` and the built Groups and access page. No token, colour, radius or font is new. The codes (POL11) appear in tests and comments so that a state can be found again. Names, groups and dates are examples. `<br>` in a table only separates texts, and " / " separates parts of one row or one message.

**Frame.** Desktop has the rail, the Corp sidebar, the top bar with the breadcrumb "Corp", "Sharing policy", and one main column. The sidebar has the section "People" with Groups and access and the section "Rules" with Sharing policy. A section without an allowed page isn't shown. At 760 px and below, the bottom bar and the phone's page title replace them, as on the other Corp page.

**The page.**
- The main column is at most 920 px wide. Blocks in it are 14 to 16 px apart.
- From the top: the page heading in the display face with one muted line under it, and the primary button at the right on the same row. On a phone the muted line comes first and the button takes the full width under it.
- Then the neutral banner with the notice, in no warning colour and without a close button. Its first line is medium weight.
- Then a row with the version and its time in secondary ink and tabular figures, the word "Saved" with its green dot when it applies, and the text button Earlier versions at the right end.
- Then the table, in one bordered panel with a hairline between rows. The columns are "Kind of data" (widest), "Asked for" (92 px), "Who may see it" and "Kept for" (104 px). The kind is medium weight with a muted 12.5 px line under it. The level is medium weight. "Kept for" is secondary ink. The last row is "Never shared" and its sentence across the other columns.
- On a phone the table has no header row. Each kind is a block, and each value stands beside its label in a 112 px label column.
- An archived group has the small tag "archived" after its name. In the sentences of a review and of the earlier versions the word follows the name in brackets, "Data team (archived)".

**The form.**
- It replaces the table and keeps the notice. The heading becomes "Edit the policy" or "Make a policy". On a phone it stands without the line "Nothing changes until you review and save.", as in the approved look.
- Each kind is its own panel. The name, the tag "Changed" and the muted line stand at the left. The segmented control with Required, Optional and Never stands at the right, and takes the full width under the name on a phone.
- Under them comes one muted sentence about the chosen level. Below a hairline comes the label "Who may see it, besides the member", then the boxes Administrators and Every member side by side (stacked on a phone), then the chosen groups as removable chips followed by the button Add a group with a plus.
- At Never everything below the sentence is gone.
- The form ends with a hairline, one line of status text, and the buttons Review changes (primary) and Cancel. On a phone they are stacked at full width.

**Dialogs.** They are the dialogs of Groups and access: centred on desktop, from the bottom on a phone with stacked buttons and the main one last. Changes are a list, with the kind in medium weight and its lines in secondary ink. The Skills warning is a warning banner above the list. A failed save is an error banner, an unknown result a warning banner, and "Checked. The policy isn't saved yet." a neutral one.

**Earlier versions.** A heading row with "Versions" and the text button Hide earlier versions, then one panel. The version and its time stand in a 190 px column at the left and its changes at the right. On a phone they are stacked.

**Behaviour everywhere.**
- Dialogs hold focus and give it back to the button that opened them. Escape is Cancel in POL18 to POL20, POL23 and POL25, Close in POL24, Keep editing in POL17, and Done in POL14 and POL15. In POL21 it does nothing. In POL26 it leads back to the form with the changes, and the message comes again at the next save.
- The three levels are buttons in a group named after the kind, and the chosen one is announced as pressed. Tab reaches each of them.
- Saved, checked and loaded parts are announced politely. Failures, the changed policy and the lost right are alerts.
- Every control on a phone is at least 44 px high. Nothing scrolls sideways at 390 px. Dark and light both use the existing tokens.
- Times use the viewer's own time zone and the date format of the rest of the app.
- An audience reads in this order: Administrators, every member, then groups by name, joined by commas in the table and by "and" in sentences. Two active groups with the same name carry their place and count, "Data team (1 of 2)", in the wording that Groups and access uses for equal names. An empty audience reads "Only the member" in the table and "only the member" in a sentence.

### The page

The page is the second one under Corp, in its own section Rules. It opens for people who may manage the sharing policy. The notice about other members' data stands on it until Kaname can ask members to agree. The five kinds are the ones Kaname has today. Later parts add their own rows.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL1 No policy yet | A new Kaname, or one whose old server setting was missing or wrong. | "What this Kaname asks members to share, and who may see it."<br>"No sharing policy yet / Kaname asks for no EVE permissions, and nobody sees another member's data. Make a policy to choose what members are asked to share."<br>"Make a policy" | Make a policy | The page heading. | The heading, then the message. |
| POL2 A policy in use | The page opened. The times under Kept for are facts and can't be changed here. | "What this Kaname asks members to share, and who may see it."<br>"Edit policy"<br>"Nobody sees another member's data yet / Members have to agree first, and this Kaname can't ask them yet. Until then, the policy only decides which EVE permissions Kaname asks for."<br>"Version 3, saved 22 December 2026, 14:05"<br>"Earlier versions"<br>"Kind of data / Asked for / Who may see it / Kept for"<br>"Characters and alts / Required / Administrators / Current only"<br>"Corporation and alliance / Required / Every member / Current only"<br>"Member state and groups / Required / Administrators, Data team / Current only"<br>"EVE request history / Never / Only the member / 7 days"<br>"Skills / Required / Administrators / Current only"<br>"Never shared / Signed-in devices and EVE permissions. Only the pilot sees their own." | Edit policy, Earlier versions | The page heading. | A table. A row reads "Skills, Required, Administrators, Current only". |
| POL3 Taken over from the server's settings | The first start after the update copied the old setting. This text shows while version 1 is the current one. | "Version 1, taken over from this server's settings on 22 December 2026, 09:12"<br>"Characters and alts / Never / Only the member / Current only"<br>"Corporation and alliance / Never / Only the member / Current only"<br>"Member state and groups / Never / Only the member / Current only"<br>"EVE request history / Never / Only the member / 7 days"<br>"Skills / Required / Only the member / Current only" | Edit policy, Earlier versions | The page heading. | The line, then the table. |
| POL4 Loading, and not loaded | The right is confirmed and the policy is on its way. Nothing from an earlier visit shows. Without a policy on screen there is no Edit policy. | "Kaname couldn't load the sharing policy."<br>"Try again" | Try again | The page heading. After Try again it stays on the button, then moves to the heading. | While loading: "Loading the sharing policy", once. Then an alert with the text. |
| POL5 A chosen group was archived | A group in the policy was archived after the save. It gives nobody anything. The next edit starts without it. | "Member state and groups / Required / Administrators, Data team archived / Current only"<br>"An archived group is still named here. Nobody gets access through it." | Edit policy | The page heading. | "Administrators, Data team, archived". |

### Getting in

These are the texts of Groups and access. None names the page, so an address gives nothing away.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL6 Checking the right | The address was opened before the server said what the person may do. | "Checking your access"<br>"One moment." | None | The heading. | "Checking your access", once. |
| POL7 Not confirmed | The check failed or took over 10 seconds. An open page closes. Unsaved changes stay in memory and come back if the check then confirms the same person. | "Kaname couldn't check your access / This page opens when the server has confirmed that you may see it."<br>"Try again" | Try again | Stays on the button. | Alert, the heading and the sentence. |
| POL8 Without the right | A member, a guest or a group manager without this right opened the address. Also on a server older than the app. | "You can't open this page / It needs a right that your account doesn't have. If you need it, ask an admin of this Kaname."<br>"Go to the start page" | Go to the start page | The heading. | The heading, then the sentences. |
| POL9 Right taken away while open | A check, a read or a save found that the right is gone. The policy, the form, an open question and all unsaved changes go at once. | "You can't open this page any more / Your rights changed while it was open. If you still need it, ask an admin of this Kaname."<br>"Go to the start page" | Go to the start page | The heading. | Alert, the heading and the sentences. |
| POL10 Someone with only this right | A group gave the person this right, and they manage no group. Corp opens this page, and the sidebar has nothing else. Admin isn't in the rail. | "Corp"<br>"Rules"<br>"Sharing policy" | As POL2 | The page heading. | As POL2. |

### Editing

The form takes the place of the table. Nothing is sent before the review. Going to another page and back keeps the changes. Closing the app drops them.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL11 Editing | Edit policy was pressed, and Skills was changed. The mark Changed shows on each kind that differs from the version the edit began with. At Required and Optional the sentence under the name says what the choice means. | "Edit the policy / Nothing changes until you review and save."<br>"Required"<br>"Optional"<br>"Never"<br>"Changed"<br>"Every member has to share it."<br>"Each member decides."<br>"Who may see it, besides the member"<br>"Administrators"<br>"Every member / Everyone whose member state is Member. Not guests."<br>"Add a group"<br>"Your changes aren't saved yet."<br>"Review changes"<br>"Cancel" | The three choices, the boxes, Add a group, the cross on a group, Review changes, Cancel | The heading Edit the policy. | "Skills, asked for", group. "Optional", button, pressed. The boxes are checkboxes in a group with the label. |
| POL12 The first policy | Make a policy was pressed. Everything starts at Never. Saving that as it is counts as a policy too. | "Make a policy / Nothing changes until you review and save."<br>"Members aren't asked for it, and nobody else sees it."<br>"Kaname doesn't read skills. Pilots can't read their own here either." | As POL11 | The heading Make a policy. | As POL11. |
| POL13 Never chosen | A kind was set to Never. The boxes go, and their ticks come back if Required or Optional is chosen again before the review. | "Members aren't asked for it, and nobody else sees it."<br>"Kaname doesn't read skills. Pilots can't read their own here either." | As POL11 | Stays on Never. | The sentence, politely. |
| POL14 Choosing groups | Add a group was pressed. The groups are in name order, 50 at a time. Two groups with the same name read "Data team (1 of 2)" and "Data team (2 of 2)", here and everywhere on the page. Administrators isn't in the list because it has its own box. At 20 groups the other boxes wait. | "Groups that may see Skills"<br>"The group's members see it, and its managers can add people to the group."<br>"Data team"<br>"Fitting managers"<br>"Fleet commanders"<br>"Show more"<br>"You can choose up to 20 groups."<br>"Done" | The boxes, Show more, Done | The first box. After Done, the button Add a group. | Dialog, the heading, then the boxes. After Show more: "50 more groups shown." |
| POL15 Groups not loaded, and none | The first text shows when the list or its next part failed. Groups already shown stay, with their ticks. The second shows on a Kaname without groups. | "Kaname couldn't load the groups."<br>"Try again"<br>"No groups yet / An admin can make groups in Groups and access."<br>"Done" | Try again, Done | Stays on the button. | The first text as an alert. |
| POL16 Nothing changed | Review changes was pressed and the form equals the current version. Nothing is sent. The line goes with the next change. | "Nothing has changed, so there is nothing to save." | As POL11 | Stays on Review changes. | The line, politely. |
| POL17 Cancel with changes | Cancel was pressed with changes in the form. Without changes the form closes at once. | "Discard your changes?"<br>"This only clears the form."<br>"Keep editing"<br>"Discard changes" | Keep editing, Discard changes | Keep editing. After Discard changes, the button Edit policy. | Dialog, the heading, then the sentence. |
| POL34 Back with unsaved changes | The person went to another page, or the access check ran again, and the right is still there. The form opens with the changes instead of the table. | "Your changes aren't saved yet."<br>"Review changes"<br>"Cancel" | As POL11 | The heading Edit the policy. | The heading, then "Your changes aren't saved yet." |

### Review and save

The question lists every change against the version the edit is based on, and starts on Cancel. An unknown result offers Check and never a blind repeat.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL18 The review | Review changes was pressed. Each kind that changes has its lines. A line shows only for the part that changes. For the first policy the lines have no "It was". | "Save this policy?"<br>"EVE request history / Asked for: Optional. It was Never. / Who may see it: Administrators. It was only the member."<br>"Member state and groups / Who may see it: Administrators. It was Administrators and Data team."<br>"It becomes version 4 and applies at once. Nobody sees another member's data until members can agree."<br>"Cancel"<br>"Save policy" | Cancel, Save policy | Cancel. | Dialog, the heading, then the changes as a list, then the sentence. |
| POL19 Skills changes between Required and Optional | Skills goes from Required to Optional or back. From Never there is no warning, because no permission works at Never. | "Save this policy?"<br>"Pilots have to allow Skills again / Permissions given under another choice stop working. Pilots allow Skills again in Account and characters. A permission that is still saved from an earlier time with this choice works again."<br>"Skills / Asked for: Optional. It was Required. / Who may see it: Administrators and Fitting managers. It was Administrators."<br>"It becomes version 4 and applies at once. Nobody sees another member's data until members can agree." | Cancel, Save policy | Cancel. | Dialog, the heading, the warning, then the changes. |
| POL20 Skills goes to Never | Skills was Required or Optional and is now Never. | "Save this policy?"<br>"Kaname stops reading skills / Nobody can read skills here any more, not even their own. If you change it back later, permissions that are still saved work again."<br>"Skills / Asked for: Never. It was Required. / Who may see it: only the member. It was Administrators."<br>"It becomes version 4 and applies at once. Nobody sees another member's data until members can agree." | Cancel, Save policy | Cancel. | As POL19. |
| POL21 Saving | Save policy was pressed. The question stays and its buttons wait, so a second press does nothing. | "Saving…" | None until it ends | Stays in the dialog. | "Saving the policy", once. |
| POL22 Saved | The server confirmed it. The table shows the new version. The word goes with the next action. | "Version 4, saved 22 December 2026, 18:24"<br>"Saved" | Edit policy, Earlier versions | The page heading. | "Saved. Version 4 is in use.", politely. |
| POL23 Not saved | The server answered that it didn't save. The second text replaces the first while an earlier try is still unconfirmed, that is after "isn't saved yet" in POL25 and until a newer version is seen. | "The policy wasn't saved. / Kaname couldn't do it right now. Your changes are still here."<br>"The policy isn't saved yet. / This try failed, but the first one may still arrive. Your changes are still here."<br>"Try again"<br>"Cancel" | Try again, Cancel. Cancel leads back to the form with the changes. | Try again. | Alert, the same text. |
| POL24 Unconfirmed | The answer was lost. Close leads back to the form. It keeps the changes, shows this message with Check, and can't be edited, reviewed or cancelled until Check has an answer. | "Kaname didn't answer, so it isn't clear whether the policy was saved. / Check before you try again."<br>"Check"<br>"Close" | Check, Close | Check. | Alert, the same text. |
| POL25 After Check | Check reads the current policy. If it equals what was sent, the first text stands on the page beside the version. If the version is still the one before the edit, the second text stands in the question with Save policy again, and the form can be edited again. If the check fails, POL24 stays. If the policy is another one, POL26 follows. | "Checked. The policy was saved."<br>"Checked. The policy isn't saved yet. / The first try may still arrive. You can save again, and it counts only once."<br>"Checking…" | As POL22, or Cancel and Save policy | The page heading, or Save policy. | The text, politely. |
| POL26 The policy has changed meanwhile | A save or a Check found a newer version with other content. After a lost answer this can also mean that the changes were saved and then changed again. Keep my changes opens the review again, compared with the new version. What the other person changed can show there as changed back. | "The policy has changed / Version 4 is in use now, and it's different from yours."<br>"Open the new version"<br>"Keep my changes"<br>"Compared with version 4:" | Open the new version (drops the changes), Keep my changes | Keep my changes. | Alert, the heading and the sentence. |
| POL27 A chosen group is gone | A group in the form was archived before the save. Nothing was saved. The form is back without that group. Several groups are named with commas. | "Fitting managers was archived, so it's no longer in your changes. / This try saved nothing. Look at Skills, then review again." | As POL11 | The message, then the form. | Alert, the same text. |

### Earlier versions

The list opens under the table. It shows when each version was saved and what it changed. It doesn't say who saved it, because the server doesn't store that.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL28 The list | Earlier versions was pressed. Groups have their current names. A first version that somebody made here reads "The first policy." and then its choices. | "Versions"<br>"Version 3 / 22 December 2026, 14:05 / Member state and groups / Who may see it: Administrators and Data team. It was Administrators."<br>"Version 2 / 20 December 2026, 19:40 / Characters and alts / Asked for: Required. It was Never. / Who may see it: Administrators. It was only the member. / Corporation and alliance / Asked for: Required. It was Never. / Who may see it: every member. It was only the member. / Member state and groups / Asked for: Required. It was Never. / Who may see it: Administrators. It was only the member. / Skills / Who may see it: Administrators. It was only the member."<br>"Version 1 / 18 December 2026, 09:12 / Taken over from this server's settings. Skills was Required, and everything else Never." | Hide earlier versions, Show more | The heading Versions. | A list. An item reads the version, the time and the changes. |
| POL29 Loading, not loaded, and more | 20 versions come at a time. If a part fails, the versions already shown stay. With one version only, the list has just that one. | "Kaname couldn't load the earlier versions."<br>"Try again"<br>"Show more" | Try again, Show more | The first new version. After a failure it stays on the button. | While loading: "Loading versions", once. Then an alert, or "20 more versions shown." |

### Giving the right

In Groups and access, the second right takes its place beside the first. Its box saves by itself, exactly as the box for static data does.

| State | When it appears | Exact text | Actions | Focus | Screen reader |
|---|---|---|---|---|---|
| POL30 What a group may do | An access admin opened a group. The box shows only when the server knows this right. | "Corp"<br>"Manage sharing policy / choose what members are asked to share, and who may see it"<br>"Admin"<br>"Manage static data / update it, roll it back and set updates to run by themselves"<br>"Saved" | The boxes | Stays on the box. | "Manage sharing policy, choose what members are asked to share, and who may see it", checkbox, checked. |
| POL31 What administrators may do | An access admin opened Administrators. The boxes can't be changed. | "Corp"<br>"Manage groups and access / every group, and who is an administrator"<br>"Manage sharing policy / choose what members are asked to share, and who may see it" | None | Not on the boxes. | Each box as a checkbox, checked, not available. |
| POL32 The group list | The line under a name lists every right the group gives, in this order. | "Data team / Manage sharing policy, manage static data / 14 members"<br>"Fitting managers / Manage sharing policy / 6 members" | A row opens the group. | The page heading. | "Data team, manage sharing policy, manage static data, 14 members", link. |
| POL33 Removing someone, and archiving | The existing Remove and Archive questions, for a group that gives both rights. With only this right they say "manage the sharing policy". The question for removing an administrator lists what they lose, and gets the line "manage the sharing policy". | "Remove Kell Dorrin from Data team?"<br>"Data team lets its members manage static data and manage the sharing policy."<br>"The whole account leaves the group. Something else, such as another group, may still give them the same."<br>"Archive Data team?"<br>"The group lets its 14 members manage static data and manage the sharing policy. That ends, but something else, such as another group, may still give them the same."<br>"manage the sharing policy" | As the existing questions | Cancel. | Dialog, the heading, then the sentences. |

## Assumptions

- **A1:** The production install's setting is valid and has Skills at Required, as the coordinator reported on 2026-12-22. Its exact text wasn't read, and its revision isn't known. Depends on it: nothing in the design, because the import keeps any revision, and step 5 of D4 catches a missing or invalid setting before pilots return.
- **A2:** `Issuance.run` can publish after its commit without changing a sign-in reply. Not checked by a test yet. Its `afterCommit` actions already run at that point. Depends on it: D8, settled by task 1.2.

## Carried constraints

- **C1:** A saved audience is not permission. Nobody sees another account's data until the member's consent is recorded. Kind: invariant. Destination: ADR 0029
- **C2:** Policy versions are append-only, the highest number is current, and consent refers to a version number. Kind: invariant. Destination: ADR 0029
- **C3:** Only a change of the Skills level changes the fingerprint. `esiRevision` is copied from version to version and never raised. Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/sharing/sharing_policy_store.dart SharingPolicyStore
- **C4:** Every path that deletes a live session calls `Opener.sessionsEnded` in the same run. Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/privacy/privacy_scope.dart Opener.sessionsEnded
- **C5:** The server doesn't record who saved a version. Kind: deliberate gap. Destination: ADR 0029
- **C6:** How long data is kept isn't part of the policy until M5. Kind: deliberate gap. Destination: ADR 0029
- **C7:** `KANAME_ESI_SCOPE_POLICY` counts only while no version exists. Kind: invariant. Destination: spec requirement: sharing-policies "The server setting becomes the first version once"
- **C8:** Keeping permissions between Required and Optional was rejected. Kind: rejected alternative. Destination: ADR 0029

## Diagrams (FULL)

### T1: components

```mermaid
flowchart LR
  page[Sharing policy page] --> endpoint[accessControl endpoint]
  endpoint --> gate[CapabilityGate]
  endpoint --> store[SharingPolicyStore]
  start[Server start] -->|ensureImported| store
  setting[KANAME_ESI_SCOPE_POLICY] -->|only while no version exists| store
  store --> table[(sharing_policy_version)]
  grants[ServerSsoGrants] -->|scopePolicy in its transaction| store
  roster[MemberRosterStore] -->|scopePolicy in its transaction| store
  scope[PrivacyScopes] -.->|audiences not read until member-consent| store
```

### T2: editor states

```mermaid
stateDiagram-v2
  [*] --> Reading
  Reading --> Editing: Edit or Make a policy
  Editing --> Reading: Cancel
  Editing --> Reviewing: Review changes
  Reviewing --> Editing: Cancel
  Reviewing --> Saving: Save policy
  Saving --> Reading: saved
  Saving --> Reviewing: couldn't save
  Saving --> Unknown: no reply
  Saving --> Conflict: another version is current
  Saving --> Editing: a chosen group is archived
  Unknown --> Reading: Check says saved
  Unknown --> Reviewing: Check says not saved yet
  Unknown --> Conflict: Check finds another policy
  Conflict --> Reading: Open the new version
  Conflict --> Reviewing: Keep my changes
  Editing --> Gone: right lost
  Reviewing --> Gone: right lost
  Gone --> [*]
```

### T3: two editors save from version 3

```mermaid
sequenceDiagram
  participant A as Editor A
  participant B as Editor B
  participant S as Server
  participant D as Database
  A->>S: save(base 3, rules A)
  B->>S: save(base 3, rules B)
  S->>D: A: check right, insert version 4
  S->>D: B: check right, insert version 4 (waits)
  D-->>S: A: inserted, commit
  S-->>A: saved, version 4
  D-->>S: B: conflict, no row
  S->>D: B: read current
  S-->>B: changed, version 4 with rules A
```

### T4: an existing install's first start

```mermaid
sequenceDiagram
  participant O as Operator
  participant M as migrate service
  participant S as Server
  participant D as Database
  O->>S: stop caddy and the old server, back up
  O->>M: run migrations
  M->>D: create sharing_policy_version (empty)
  O->>S: start, setting still present
  Note over S,D: permissions follow the setting while the table is empty
  S->>D: ensureImported: insert version 1, same fingerprint
  S-->>O: log: policy taken over, the setting can be removed
  Note over S,D: permissions follow version 1 from here
  O->>S: start caddy, check one pilot's skills
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation/rebuild | Authoritative copy |
|---|---|---|---|---|
| Policy versions | `SharingPolicyStore` | for good | never changed | `sharing_policy_version` |
| Parsed setting | `SharingPolicyStore` | the process | read once at start, unused once a version exists | the server's environment until version 1 exists |
| Queued wakes of a transaction | the run or `PrivacyScopes.transaction` | one transaction | published after commit, dropped on rollback | the database change they follow |
| Loaded policy and versions in the app | the page's `Notifier` | the visit | read again on entry, Try again, Check and after a save | the server |
| Unsaved draft | the draft `Notifier` | until saved, cancelled, sign-out, another account or loss of the right | none | the app's memory |

## Failure & Visibility (FULL)

| Component | Fails→ | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Copy at start | the setting keeps deciding | next start, or an editor opening the page | yes, unique version | operator, in the log |
| Policy read for a permission check | the request fails like any other database error, and nothing is granted | the person tries again | yes | that person |
| Save, known failure | nothing saved | Try again in the review | yes | the editor |
| Save, lost reply | unknown | Check | yes, same base | the editor |
| Wake after a session end | the account's streams of that class close | the app opens a new stream | yes | log, "wake-up lost" |
| Token refresh after a policy change | that read answers "unavailable", the credential stays | the next read is decided by the new policy | yes | the pilot |
| Commit of a session end unknown | the account's streams close and stay refused until it settles (existing gate) | sign-out answers 503 and the app tries again | yes | the person, and the log |

## Resource Bounds (FULL)

| Queue/Collection/Pool | Bound | At the bound | Timeout | At 10x/100x |
|---|---|---|---|---|
| Access calls at once | 4 (existing) | "busy" | 5 s statement, 1 s lock | the page shows its busy text and Try again |
| Groups in one audience | 20 | the picker stops at 20, and the server refuses 21 | none | an organisation with more uses "every member" or a wider group |
| Versions in one reply | 20 and one before | Show more | 5 s | paging by version number stays an index read |
| Groups in one reply | 50 | Show more | 5 s | unchanged |
| Wakes for a session end | one per data class, 7 today | none | none, publishing is in-process | grows only with the number of classes |

## Flow & State Gaps (FULL)

- A policy changes while a skills read runs. The admitted read finishes, and the next is refused.
- A pilot is at EVE when the level changes. Their approval is refused on return, and the account page shows the new rule.
- An editor loses the right between the review and the save. The save is refused and the page closes.
- An editor keeps their changes after someone else saved. The review compares with the new version, so changes the other person made can show as reversed, and the review lists them.
- A group in the policy is archived later. The page shows "archived". Editing starts without it, and the review lists its removal.
- The first policy is saved while the setting still waits to be copied. `ensureImported` runs first, so the save gets `changed` and shows version 1, or `saved` when it equals version 1.
- An app page opened before a policy change shows the old rule until it reloads. The server already refuses by the new one.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Numbered versions | yes | consent has to refer to exact terms | none |
| Base version on a save | yes | one editor would silently undo another's change | none |
| Reading the setting until a version exists | yes | a failed copy would stop every member's permission | the setting's removal in a later release |
| Transaction helper that publishes wakes | yes | three sign-out paths can't publish without it | those paths owning their own runs |
| Policy cache | no | one indexed row per check | a measured cost |
| Audience check in the scope | no | nothing may use it before consent | `member-consent` |
| Name of the person who saved | no | personal data without a rule yet | the view audit |
| Question before leaving the page | no | the draft survives a visit elsewhere | lost edits reported |
| Live update of an open policy page | no | the save already detects a newer version | editors reporting confusion |

## Risks / Trade-offs

- [An editor expects the audience to work at once] → The notice is always on the page and in the review.
- [An administrator changes the Skills level without knowing the effect] → The review warns before saving, and restoring the level restores permissions.
- [A new session-delete path forgets the wake] → Only a doc comment says so (C4). The next delivery check still closes the stream, so the harm is a late close, never a leak.
- [Privacy-module changes meet the bypass check] → `PrivacyScopes.transaction` hands out no `Opener`, and the existing rule against publishing outside the module stays.
- [The app's rights list touches approved Corp screens] → Their texts for the static-data right don't change, and their tests stay.

## Review notes

Left open by the pre-ship review. They don't block, and this change doesn't fix them.

- The Allow test sets the level before the request starts. It would not notice a policy read that moved out of the transaction that builds the request (`policy_permissions_test.dart`).
- The third review asked to list the space under the heading as a difference: 4 px more on the desktop page and 10 px more above the notice in the phone's form. Both are margins of the approved look, so nothing was changed.
- The pre-ship review ran three times, and the third did not pass. It found three faults around unsaved changes. The owner decided on 2026-12-23 that they are fixed with tests and that the pull request opens without a fourth review. This is the owner's override, not a pass.

Left open by the pull request review, for the same reason:

- After "isn't saved yet", someone can leave the page and come back to the form. A newer version read then doesn't reach the edit until the next save, which still ends as saved or as a conflict (`sharing_draft.dart`).
- The upgrade guide doesn't list the log line `could not read it`. The answer is the same restart as for `could not confirm` (`deploy/README.md`).

## ADRs

- **In force, constraining this change:** 0006 (privacy in the data access layer), 0010 (Riverpod), 0014 (realtime bus topics), 0017 (one server process), 0022 (account capabilities), 0023 (identity-only sign-in), 0024 (account and character authority), 0025 (group assignment privacy), 0027 (privacy scope and data classes).
- **To record during apply:** 0029 "Sharing policy versions and permission requests", carrying C1, C2, C5, C6 and C8.
