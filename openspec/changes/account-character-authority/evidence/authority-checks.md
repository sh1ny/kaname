# Character authority checks

The review covers the behaviour this change adds or changes for real users and callers. Sessions, cookies, permissions, revoked access and data from EVE are in scope. Guards against our own code misusing an internal API are notes, not blockers.

Reviewers: follow the project’s **Dart and Flutter code** and **Windows CI tests** sections in `AGENTS.md`. The matching skills are in `.claude/skills/<name>/SKILL.md`: `dart-use-pattern-matching`, `dart-write-documentation`, `dart-run-static-analysis`, `dart-add-unit-test`, `serverpod-overview`, `serverpod-testing`, `serverpod-models`, `serverpod-migrations`, `serverpod-database`, `serverpod-auth`, `serverpod-sessions`, `serverpod-webserver`, `serverpod-endpoints`, `serverpod-flutter-frontend`, `flutter-apply-architecture-best-practices`, `flutter-build-responsive-layout`, `flutter-add-widget-test`, `flutter-add-integration-test`, `flutter-setup-localization`, `flutter-implement-json-serialization`, `impeccable`, `codebase-design`, `serverpod-configuration`, `domain-modeling`, `dart-use-path-package`, `diagram-design`.

## Scenario coverage

I matched all 181 rows of the [test map](../tasks.md#test-map) to passing cases in the expanded test output. The 39 rows with several files bring the total to 221 file checks. For parameterized cases I matched the common name in each file. Running the files serially preserves the case names in Flutter and Dart output.

| Contract | Rows | What the tests check |
|---|---|---|
| EVE identity, authority and handoff | 1–97 | Identity-only sign-in, approval, use, refusal, retirement, recovery and local credentials |
| Account membership | 98–134 | Standing, transfer and the choice to remove permission on unlink |
| Call log | 135–145 | The admitted character, ownership generation and aggregate privacy |
| Browser session | 146–171 | Starting tab, exact credential, single-use completion and uncertain outcomes |
| Solo reading and unlink | 172–181 | Preflight, conflicts, interrupted joins and the limits of server removal |

## Session changes during requests

The numbers below refer to the test map. Discarding a stale reply protects the next session. It cannot undo a write the server already committed.

| Request in flight | Order and observable result | Cases |
|---|---|---|
| Open or reload details, begin Allow, remove or read | Replace the browser session while each request waits. Hide the old target and discard its late response. A different account cannot see the character. | 38, 68 (access, allow, remove, skills), 152 |
| EVE exchange, callback or typed completion | End the session, change the target, transfer ownership or unlink and relink during approval. A late proof cannot restore access. A refusal code consumes the attempt without granting access. | 39–47, 50, 66–67, 149–155, 169–171 |
| Waiting in a second tab or closing the first | Cancel waiting, lose the result or replace the cookie. Check the original session before refreshing membership or revealing a mistaken character. | 146–159, 164, 167–171 |
| Remove versus read, renewal or Take | Delay the exchange, finish removal first, or lose the reply while parking. No new read starts from retired authority. A read already admitted cannot repopulate the app. | 19, 48–56, 85–87, *Pending removal immediately hides the previous read* |
| Scheduler admission and receipt write | Change authority before admission, then separately after admission but before the receipt. Refuse the first call. For the second, preserve the original target and ownership generation. | 19, 138–145 |
| Local Take or fresh approval | Interrupt before reservation, at the commit or before native activation. Change origin, owner, session or assignment. Reopening the original store does not let the wrong computer read. | 20–35, 69–74, 81 |
| Return, local deletion and consent cleanup | Let an older confirmation arrive after Return. Lose an acknowledgement or interrupt the commit. Preserve the proof until the original computer can reconcile. | 24–35, 52, 72–80, 88–91 |
| Unlink preflight, local stop, dispatch or roster reload | Change the reviewed grant or assignment, lose the write response or replace the credential. Never delete a replacement grant or show an earlier roster to the next session. | 121–134, 151–156, 159 |

## Release build and connected client

- [Desktop drawer](desktop.png) (top of the 1,280-pixel window) and [phone removal](phone.png) (390 pixels). These are Chromium captures of the release build with synthetic accounts. The widget cases also cover keyboard focus, semantics, light and dark themes and enlarged text.
- The browser signs in, follows the cookie through a generated RPC, links another character and approves that character in a separate tab. Granting access does not read Skills. A deliberate read shows 1,200 skill points. Removal clears them. The other browser cases cover a closed tab and a replaced cookie.
- A connected native client used the same local server and EVE stand-in. It completed typed sign-in, approved the linked character with a second code, read Skills, removed access and got a refusal on the next read. Native store tests cover the original computer and restart. This is not a live EVE test.

## Standalone and pending requests

A solo character now checks the owner, current session, revision and absence of an assignment before stopping on the computer. The check reserves nothing. The server checks again when it records the handover. The original computer keeps its proof if the reply goes missing.

The native tests change sessions during the first check and reopen the saved journal after a lost reply. The widget cases retry both directions from the open sheet. They also close the code prompt during startup and during successful or invalid code submission. A late reply cannot leave a hidden prompt blocking the controls.

## Mutation checks

I changed 86 decisions, one at a time, in an isolated copy. Each named test failed with the change and passed with the original code. I did not count compilation failures, empty filters or hang guards. File stems below omit `_test.dart`.

| Changed decision | File | Failing case |
|---|---|---|
| Accept a noncanonical target number | `character_authority` | strict target shapes and exact credential precede any mutation |
| Accept repeated target keys | `character_authority` | strict target shapes and exact credential precede any mutation |
| Read another account’s target | `character_authority` | A client supplies a different account's character |
| Remove without matching the actor account | `character_authority` | A client supplies a different account's character |
| Let a thirteenth detail read compete with writes | `character_authority` | twelve details leave four writes, including across a disconnected request |
| Invert the removal revision check | `character_grants` | Remove required Skills |
| Leave the approval revision live after removal | `character_grants` | Remove required Skills |
| Keep vault access after removal | `character_grants` | Remove required Skills |
| Leave consent after removal | `character_grants` | Remove optional Skills and approve again |
| Leave the old vault generation attached | `character_grants` | Remove required Skills |
| Permit a blocked target | `character_grants` | Remove access for a blocked target |
| Invert grant-to-policy matching | `character_grants` | Remove required Skills |
| Demand pre-existing consent for first approval | `character_grants` | Optional permission with no previous consent |
| Invert EVE owner matching | `character_grants` | The target's own fresh proof reveals a transfer |
| Allow a stale in-flight approval | `character_grants` | A changed character list does not revive an attempt |
| Skip saving consent for the fresh grant | `character_grants` | Optional permission with no previous consent |
| Reverse wrong-character refusal priority | `character_approval` | The native refusal page tells the pilot to enter the code: wrongCharacter |
| Report missing Skills as the wrong pilot | `character_approval` | The native refusal page tells the pilot to enter the code: missingSkills |
| Reject correction of a mistyped live code | `character_approval` | The native refusal page tells the pilot to enter the code: wrongCharacter |
| Name an approved character from a different account | `character_approval` | The approved character is outside this account |
| Read with the signing character instead of the selected one | `character_receipts` | An alt's grant serves another signer's request |
| Invert read revision validation | `character_receipts` | An alt's grant serves another signer's request |
| Attribute the receipt to another account | `character_receipts` | A delayed receipt keeps its admission snapshot |
| Change the receipt’s ownership generation | `character_receipts` | A delayed receipt keeps its admission snapshot |
| Keep server consent at confirmed handover | `holder_handoff` | linked character Confirmed handover ends server consent |
| Reject a valid recovery epoch | `holder_handoff` | linked character Lost move response and restart |
| Accept a stale unlink revision | `character_unlink` | An old confirmation cannot erase another grant: grant |
| Invert the unlink deletion choice | `character_unlink` | Unlink and remove server permissions |
| Ignore an unlink control-phase change | `character_unlink` | An old confirmation cannot erase another grant: move |
| Ignore a new assignment generation | `character_unlink` | An old confirmation cannot erase another grant: generation |
| Allow a registration change while another target is held | `native_sso` | linked original computer Registration change while another character is controlled here |
| Ignore a revoked approval context | `native_sso` | linked original computer Reservation confirmation loses authority |
| Invert local character validation | `native_sso` | linked original computer The wrong approval returns to the computer: character |
| Invert the local owner fingerprint check | `native_sso` | linked original computer Fresh native activation confirms the saved Take |
| Accept a refused reservation confirmation | `native_sso` | linked original computer Fresh native activation confirms the saved Take |
| Invert the local removal snapshot comparison | `native_sso` | linked original computer Local removal |
| Skip local retirement before unlink | `native_sso` | linked original computer a local unlink keeps proof and excludes new grants through dispatch |
| Accept the wrong desktop origin | `native_sso` | linked original computer Wrong computer or server |
| Invert the recovery proof comparison | `native_sso` | linked original computer Take an alt to this computer |
| Lose blocked status on local removal | `native_sso` | linked original computer Remove a saved permission that is blocked only on the computer |
| Accept a response for another target | `character_access_client` | no foreign, contradictory or malformed authorization is presented |
| Invert the move/read capability agreement | `character_details` | Open and close details: 390.0 light false |
| Misidentify which computer holds the assignment | `character_details` | Remove a saved permission that is blocked only on the computer |
| Let an older read overwrite removed authority | `character_access_notifier` | Removal overtakes an admitted read |
| Forget a current read on temporary failure | `character_access_notifier` | A temporary failure after a successful read |
| Retain the previous result on a fresh authority check | `character_access_notifier` | Pending removal immediately hides the previous read |
| Fail to complete a live typed approval | `character_details` | wrong code stays selected for correction without another request |
| Drop a correctable code prompt | `character_details` | wrong code stays selected for correction without another request |
| Leave the web approval visible after dismissal | `character_access_notifier` | The tab stops waiting before approval |
| Do not resolve a local approved name | `character_details` | A local approval names a verified linked signer and retries without another Take |
| Reverse the checked server-removal choice | `character_unlink` | The pilot changes the default |
| Start unlink with permission removal unticked | `character_unlink` | The pilot changes the default |
| Send the opposite unlink choice | `character_unlink` | The pilot changes the default |
| Hide a server move in progress | `character_details` | An unfinished move is known |
| Show a blocked local grant as usable | `character_details` | Remove a saved permission that is blocked only on the computer |
| Treat a remote assignment as this computer | `character_details` | Another computer controls reading |
| Claim no change after giving control back | `character_details` | An approval fails after the computer gives control back |
| Replay an uncertain removal instead of checking | `character_details` | A removal does not receive a definite answer |
| Hide consent when no grant remains | `character_grants` | Consent exists without a grant |
| Admit a seventeenth authority operation | `character_authority` | twelve details leave four writes, including across a disconnected request |
| Hide the required permission warning | `character_details` | Confirm removing required Skills |
| Allow an actor without standing to read target details | `character_authority` | no-access standing does not expose a linked target |
| Reject a refusal code in its original session | `character_approval` | The native refusal page tells the pilot to enter the code: wrongCharacter |
| Ignore the revision at approval start | `character_approval` | a cancelled or stale Allow cannot leave consent or broaden a later request |
| Forbid removal during parking | `holder_handoff` | linked character Remove while a move is still parking |
| Offer a server removal after handover | `character_authority` | A computer controls the character instead |
| Report missing policy as active | `character_authority` | Rules missing on a server with no saved permission |
| Permit a blocked target at EVE completion | `character_grants` | Target eligibility changes while EVE is open |
| Deny fresh signer repair of an interrupted assignment | `connected_sso` | A definitive rejection closes the epoch before a later start |
| Skip the owner check before parking | `native_sso` | linked original computer Solo join checks owner and server before parking and recovers a lost reply |
| Ignore a change of session during preflight | `native_sso` | linked original computer A session change while checking a solo join keeps the original character |
| Retry against the pre-move snapshot | `character_details` | Try again inside the sheet resumes the same move: LocalPhase.taking |
| Leave a dismissed native prompt active | `character_details` | Escape during native approval leaves no hidden code prompt: begin |
| Disable the standalone join path | `character_details` | A standalone computer joins before approving on the server |
| Disable the owner match for preflight | `holder_handoff` | linked character Solo eligibility checks owner and revision but cannot reserve an assignment |
| Treat the old owner as eligible | `native_sso` | linked original computer A blocked solo owner cannot join a server |
| Ignore a policy change before stopping | `character_authority` | A solo preflight checks the current approval rules |
| Offer a join when Skills is off | `character_details` | No join when the destination or local owner is blocked: permission rules aren't available |
| Lose an offline preflight by requesting details again | `character_details` | A failed check leaves solo reading alone: refused=false |
| Treat a stopped join as a Return | `character_details` | A stopped join and a failed approval never describe a Return |
| Show the instruction for a different pilot | `character_details` | Solo control elsewhere points only to the selected pilot: 1 |
| Skip the join-only warning | `character_details` | A standalone computer joins before approving on the server |
| Claim removal also stopped local reads | `character_details` | A local conflict preserves server access without another approval: LocalPhase.standalone |
| Overstate server-only erasure | `character_unlink` | Removing a character leaves independent access intact: LocalPhase.standalone |
| Describe an unresolved join as returning control | `character_unlink` | A stopped join has no assignment or permission choice |
| Invent a reader on a new server | `character_details` | Another origin with no server access has no reader line |
