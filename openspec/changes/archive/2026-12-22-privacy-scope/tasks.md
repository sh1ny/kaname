# Tasks

## Test map

Server test paths are under `server/kaname_server/test/`; tool tests under `tools/kaname_tools/test/`; core tests under `packages/kaname_core/test/`. Server tests run only through `server/kaname_server/tool/test_database.dart`.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| privacy-scope → Character-derived data has a data class | The current tables are classed | tools/kaname_tools/test/privacy_bypass_test.dart | every table column has exactly one class | green |
| privacy-scope → Character-derived data has a data class | A new column has no class | tools/kaname_tools/test/privacy_bypass_test.dart | an unclassed column fails with table and column | green |
| privacy-scope → Character-derived data has a data class | A catalogue entry names no column | tools/kaname_tools/test/privacy_bypass_test.dart | a stale catalogue entry fails | green |
| privacy-scope → The scope is made from the live session | A signed-in member reads | integration/privacy/privacy_scope_test.dart | live session reads its own call log, roster, devices and permissions | green |
| privacy-scope → The scope is made from the live session | The session was revoked before the read | integration/privacy/privacy_scope_test.dart | revoked bearer gets denied and no rows on every address | green |
| privacy-scope → The scope is made from the live session | The character moved to another account | integration/privacy/privacy_scope_test.dart | transferred character's old session gets a denied roster | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Own call log only | integration/privacy/own_data_test.dart | administrator call log holds only own receipts | green |
| privacy-scope → Without a policy a viewer sees own data and org records | A cursor from another member | integration/privacy/own_data_test.dart | borrowed cursors return own rows or denied | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Another account's characters | integration/privacy/own_data_test.dart | roster and counts hold only own account | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Skills for a character outside the account | integration/privacy/own_data_test.dart | foreign skills are notAuthorized with no EVE request | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Link refusal needs fresh proof | integration/privacy/own_data_test.dart | link refusal names another account only after fresh proof | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Proven link of a standalone account | integration/privacy/own_data_test.dart | proven link absorbs a standalone account | green |
| privacy-scope → Without a policy a viewer sees own data and org records | Org records | integration/privacy/own_data_test.dart | org tree and group list are returned as before | green |
| privacy-scope → Own-only classes never reach another viewer | Devices of another account | integration/privacy/own_only_test.dart | devices list and revoke stay on own account | green |
| privacy-scope → Own-only classes never reach another viewer | Permissions of a group member | integration/privacy/own_only_test.dart | group people carry no permission, holder or token state | green |
| privacy-scope → Own-only classes never reach another viewer | Stored secrets in any reply | integration/privacy/own_only_test.dart | no reply holds tokens, digests or a device-list session reference | green |
| privacy-scope → Own-only classes never reach another viewer | Session reference to its own session | integration/privacy/own_only_test.dart | web sign-in and viewer carry the own session reference | green |
| privacy-scope → Own-only classes never reach another viewer | Native sign-in keeps its reply | integration/privacy/own_only_test.dart | native sign-in reply keeps its shape | green |
| privacy-scope → Assignment reads keep their narrow exception | Administrator search | integration/access_control/assignment_privacy_test.dart | administrator search fields | green |
| privacy-scope → Assignment reads keep their narrow exception | Manager search of another group | integration/access_control/assignment_privacy_test.dart | manager search outside managed groups is denied | green |
| privacy-scope → Assignment reads keep their narrow exception | Member without an assignment role | integration/access_control/assignment_privacy_test.dart | member without a role gets no people | green |
| privacy-scope → Assignment reads keep their narrow exception | Add result for a manager | integration/access_control/assignment_privacy_test.dart | manager Add result holds only name, portrait and controls | green |
| privacy-scope → Assignment reads keep their narrow exception | Receipt after an administrator renames a group | integration/access_control/assignment_privacy_test.dart | rename receipt holds member and manager counts only | green |
| privacy-scope → Assignment reads keep their narrow exception | Administrators group in the index | integration/access_control/assignment_privacy_test.dart | protected group index holds member and active-admin counts | green |
| privacy-scope → Assignment reads keep their narrow exception | Receipt after a delegated manager adds a member | integration/access_control/assignment_privacy_test.dart | delegated Add receipt holds the member count only | green |
| privacy-scope → Assignment reads keep their narrow exception | Check after the pilot changes permissions | integration/access_control/assignment_privacy_test.dart | permission change between search and Check is invisible | green |
| privacy-scope → Assignment reads keep their narrow exception | Check after the character leaves and rejoins | integration/access_control/assignment_privacy_test.dart | leave and rejoin makes the selection moved | green |
| privacy-scope → Assignment reads keep their narrow exception | Selection from before the upgrade | integration/access_control/assignment_privacy_test.dart | pre-upgrade selection is refused and recovers only an existing assignment | green |
| privacy-scope → Assignment reads keep their narrow exception | Delegated rename | integration/access_control/assignment_privacy_test.dart | delegated rename is denied with no group | green |
| privacy-scope → Assignment reads keep their narrow exception | Member counts of a managed group | integration/access_control/assignment_privacy_test.dart | managed group of three shows its member count | green |
| privacy-scope → Aggregates need five distinct accounts | Five accounts contribute | integration/privacy/aggregate_threshold_test.dart | five distinct accounts release a route | green |
| privacy-scope → Aggregates need five distinct accounts | Four accounts with many alts | integration/privacy/aggregate_threshold_test.dart | four accounts with alts leave the route absent | green |
| privacy-scope → Aggregates need five distinct accounts | Shared character | integration/privacy/aggregate_threshold_test.dart | a shared character counts neither account | green |
| privacy-scope → Aggregates allow no drill-down | An aggregate read with a filter | integration/privacy/aggregate_threshold_test.dart | filter fields don't narrow released totals | green |
| privacy-scope → Aggregates allow no drill-down | A released aggregate | integration/privacy/aggregate_threshold_test.dart | released entries hold route, total and errors only | green |
| privacy-scope → One setting raises the threshold | Raised threshold | integration/privacy/aggregate_threshold_test.dart | threshold 8 hides seven accounts | green |
| privacy-scope → One setting raises the threshold | Raised threshold met | integration/privacy/aggregate_threshold_test.dart | threshold 8 releases eight accounts | green |
| privacy-scope → One setting raises the threshold | Raised through the self-host setup | tools/kaname_tools/test/compose_config_test.dart | compose forwards KANAME_PRIVACY_MINIMUM_MEMBERS | green |
| privacy-scope → One setting raises the threshold | Empty value | unit/privacy/privacy_threshold_test.dart | empty value means 5 | green |
| privacy-scope → One setting raises the threshold | Value below five | unit/privacy/privacy_threshold_test.dart | value 3 stops start naming the setting | green |
| privacy-scope → One setting raises the threshold | Not a number | unit/privacy/privacy_threshold_test.dart | value five stops start naming the setting | green |
| privacy-scope → Data read without a scope stays sealed | Sign-in result goes to its own request | integration/privacy/sealed_test.dart | sign-in result reaches only its own request | green |
| privacy-scope → Data read without a scope stays sealed | Outcome of a remote sign-out | integration/privacy/sealed_test.dart | foreign session number gets the missing-session reply | green |
| privacy-scope → Data read without a scope stays sealed | Gate decision without the grants | integration/privacy/sealed_test.dart | denied group index names nothing | green |
| privacy-scope → A check fails on any bypass | The current tree passes | tools/kaname_tools/test/privacy_bypass_test.dart | the server tree has no finding | green |
| privacy-scope → A check fails on any bypass | A read without a scope | tools/kaname_tools/test/privacy_bypass_test.dart | unscoped personal SQL fails with file, line and table | green |
| privacy-scope → A check fails on any bypass | A scoped read that drops the owner filter | tools/kaname_tools/test/privacy_bypass_test.dart | direct personal table in a scoped read fails | green |
| privacy-scope → A check fails on any bypass | A filtered table without one of its conditions | tools/kaname_tools/test/privacy_bypass_test.dart | each removed fragment condition fails | green |
| privacy-scope → A check fails on any bypass | A personal flag from an internal run reaches a route | tools/kaname_tools/test/privacy_bypass_test.dart | internal-run flag at a route exit fails | green |
| privacy-scope → A check fails on any bypass | A reply that skips the delivery call | tools/kaname_tools/test/privacy_bypass_test.dart | exit without a Delivery call fails | green |
| privacy-scope → A check fails on any bypass | An internal run copies data out | tools/kaname_tools/test/privacy_bypass_test.dart | run writing outside itself fails | green |
| privacy-scope → A check fails on any bypass | Required work still passes | tools/kaname_tools/test/privacy_bypass_test.dart | production-shaped fixtures pass | green |
| privacy-scope → A check fails on any bypass | A direct subscription | tools/kaname_tools/test/privacy_bypass_test.dart | direct subscribe, addListener or createStream fails | green |
| privacy-scope → A check fails on any bypass | SQL text the check cannot read | tools/kaname_tools/test/privacy_bypass_test.dart | unreadable SQL fails | green |
| privacy-scope → Workers deliver nothing to people | Worker code reaching for delivery | tools/kaname_tools/test/privacy_bypass_test.dart | worker import of bus or reply fails | green |
| privacy-scope → Workers deliver nothing to people | Affiliation update reaches a member | integration/privacy/own_data_test.dart | affiliation change reaches only the owner's roster | green |
| realtime-bus → Every delivery passes the delivery scope | Public topic | packages/kaname_core/test/realtime_bus_test.dart | public topic scope passes every message | green |
| realtime-bus → Every delivery passes the delivery scope | Scoped topic without a privacy scope | packages/kaname_core/test/realtime_bus_test.dart | scoped topic subscription is refused | green |
| realtime-bus → Scoped messages reach only viewers the scope allows | Own wake-up | integration/privacy/scoped_delivery_test.dart | wake-up reaches only its own account | green |
| realtime-bus → Scoped messages reach only viewers the scope allows | Messages during a delivery | integration/privacy/scoped_delivery_test.dart | messages during a read coalesce into one more read | green |
| realtime-bus → Scoped messages reach only viewers the scope allows | State changes during a read | integration/privacy/scoped_delivery_test.dart | processed wake-up discards the held read | green |
| realtime-bus → Scoped messages reach only viewers the scope allows | Message for an account nobody watches | integration/privacy/scoped_delivery_test.dart | unwatched account message is dropped | green |
| realtime-bus → Scoped wake-ups follow commits | Change rolled back | integration/privacy/scoped_delivery_test.dart | rolled-back change publishes nothing | green |
| realtime-bus → Scoped wake-ups follow commits | Late wake-up | integration/privacy/scoped_delivery_test.dart | late wake-up sends the newer state after | green |
| realtime-bus → Scoped wake-ups follow commits | Commit acknowledgment lost | integration/privacy/settlement_gate_test.dart | lost acknowledgment closes streams and publishes nothing | green |
| realtime-bus → Scoped wake-ups follow commits | Replacement while a commit is unsettled | integration/privacy/settlement_gate_test.dart | replacement is refused until settlement | green |
| realtime-bus → Scoped wake-ups follow commits | Restart before a commit settles | integration/privacy/settlement_gate_test.dart | fresh gate waits for an old-process commit or rollback | green |
| realtime-bus → Scoped wake-ups follow commits | Wake-up lost | integration/privacy/scoped_delivery_test.dart | failed publish closes streams | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Session revoked while the stream is open | integration/privacy/scoped_delivery_test.dart | revoked idle stream closes at the next message | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Still allowed | integration/privacy/scoped_delivery_test.dart | live stream sends a second delivery | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Revoked during a delivery | integration/privacy/scoped_delivery_test.dart | revocation during a re-read closes the stream | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Right lost between read and send | integration/privacy/scoped_delivery_test.dart | revocation between read and send sends nothing | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Revocation racing the send | integration/privacy/scoped_delivery_test.dart | revocation waits for the held send-time check | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Alt leaves before the send | integration/privacy/scoped_delivery_test.dart | unlinked alt's held result is not sent | green |
| realtime-bus → A scoped stream ends when its viewer loses the right | Client cancels during a delivery | integration/privacy/scoped_delivery_test.dart | cancel removes the listener and drops the read | green |

## 1. ADR 0027 and documentation

- [x] 1.1 Write `docs/adr/0027-privacy-scope-and-data-classes.md` recording D1 to D6, D8, D9, D11, D12 and D13, S2, S3 and S6, and the qualification of ADR 0014 for scoped streams (D12, owner). It carries C1, C3, C4, C5, C7, C8, C10 and C11. Verify: the file names each carried id's fact, and `mise run spec:validate` passes.
- [x] 1.2 Update `openspec/architecture.md`: index 0027 as the implementation of ADR 0006 and ADR 0014, and remove the privacy scope from the ADR 0012 row's open items. Verify: `mise exec -- dart test tools/kaname_tools/test/policy_docs_test.dart` passes.
- [x] 1.3 Document `KANAME_PRIVACY_MINIMUM_MEMBERS` in `deploy/README.md` and `deploy/.env.example`. Verify: both name the setting, its default 5 and the start failure below 5.

## 2. Data classes and scoped topics in kaname_core

- [x] 2.1 Re-run `packages/kaname_core/test/realtime_bus_test.dart` (rows Public topic and Scoped topic without a privacy scope stay green).
- [x] 2.2 Write failing tests for the seven data-class names and the `ScopedMessage` wake-up shape (class and account only) in `packages/kaname_core/test/data_class_test.dart`; verify they fail because the types don't exist.
- [x] 2.3 Implement the data classes, `ScopedMessage` and a `resolveDeliveryScope` that accepts a privacy scope for scoped topics and still refuses without one; write C6 in the `ScopedMessage` doc comment. Verify: 2.1 and 2.2 pass.

## 3. Privacy module core

- [x] 3.1 Write failing unit tests in `unit/privacy/privacy_threshold_test.dart` (rows Empty value, Value below five, Not a number) and for `Sealed<T>` (no members, constant `toString`, identity equality); verify they fail for the right reason.
- [x] 3.2 Implement `PrivacyScope`, `PrivacyScopes`, `Sealed<T>`, `Opener`, `Delivery`, `PrivacyThreshold` and the start check in `serve`; write C2 in the `PrivacyScopes` doc comment. Verify: 3.1 passes and flip its rows green.
- [x] 3.3 Write the failing compose test for row Raised through the self-host setup; forward the setting in `deploy/compose.yaml`. Verify: `compose_config_test.dart` passes and flip the row green.
- [x] 3.4 Write the class catalogue and `scope.table(...)` fragments in `lib/src/privacy/fragments.dart`, with `credentialPresent` and no internal columns, and `PublicSql` for static data. Verify: unit tests in `unit/privacy/fragments_test.dart` assert every fragment's visibility conditions and that internal columns are not selectable.

## 4. Call log and aggregates

- [x] 4.1 Verify A1 for the call log, roster and affiliation paths: read each database call site in `esi_call_log_store.dart`, `member_roster_store.dart` and the affiliation store, and confirm its output to people is one of the named cases. Record the list in the task's commit message; a call site that is not is design drift.
- [x] 4.2 Write failing tests for rows Own call log only, A cursor from another member (call log) and the aggregate rows (Five accounts contribute to Raised threshold met) and verify they fail for the right reason.
- [x] 4.3 Move the call log read, route totals and `ReceiptAttribution` (three forms, exclusion stamp kept) onto the scope and `PrivacyThreshold`; keep the per-response seal check. Verify: 4.2 passes, `esi_call_log_test.dart` and `character_receipts_test.dart` still pass; flip the rows green.

## 5. Roster, member states, accounts, sessions, Skills and sign-in

- [x] 5.1 Verify A1 for the sign-in, session, account and handoff paths, as in 4.1.
- [x] 5.2 Write failing tests for the rows in `privacy_scope_test.dart`, `own_data_test.dart` (except call log), `own_only_test.dart` and `sealed_test.dart`, plus the D6 lookup-count tests (one bearer lookup, two cookie lookups for roster labels), the target-before-lock contention fixtures (main selection, unlink, Undo, permission removal, older forms, expired actor with a backward clock step) and the snapshot tests for Skills and handoff preparation; verify they fail for the right reason.
- [x] 5.3 Move the roster, roster labels (request-bound scope from authentication), member states, viewer, signed-in devices, Skills, permission details and requests, handoff and sign-in onto the scope, the named entry points and `Delivery`. Verify: 5.2 passes and the existing suites for these paths still pass; flip the rows green.

## 6. Assignment reads and the membership revision

- [x] 6.1 Write failing tests for the `assignment_privacy_test.dart` rows, the per-writer membership-revision bump tests and the upgrade tests (old selection collision, pre-upgrade Check recovery); verify they fail for the right reason.
- [x] 6.2 Add `esi_identity.membershipRevision` with a migration through the Serverpod MCP; bump it in every A3 writer; seal selections under `add.v2:`; refuse old `add:` selections in Add and use them in Check only to find an existing assignment; move the capability boundary shape checks to `AssignmentCommand.run`. Verify: 6.1, `group_assignment_test.dart`, `group_check_test.dart` and `capability_boundary_test.dart` pass; flip the rows green.

## 7. Scoped delivery and the settlement gate

- [x] 7.1 Verify A3: add a regression test per A3 writer (unlink, Undo, absorption, transfer during link, sign-in, refresh and grant approval) asserting the send-time check waits for that writer's account lock. A writer that doesn't take it is design drift.
- [x] 7.2 Write failing tests for the `scoped_delivery_test.dart` and `settlement_gate_test.dart` rows, including the both-orders subject race, two sessions at expiry, the backward clock step, the failed deletion commit, the newest-id real-database case, two transactions in both orders, the held and failed first attempt, and the failing poll; verify they fail for the right reason.
- [x] 7.3 Implement `ScopedDelivery` (send-time check: account `FOR SHARE`, session `FOR UPDATE`, subject re-check, expiry deletion), post-commit publishing and the `SettlementGate`, and the scoped test topic; write C9 in the `ScopedDelivery` doc comment. Verify: 7.2 passes with injected clocks and event barriers only; flip the rows green.

## 8. Bypass check and performance budget

- [x] 8.1 Write `tools/kaname_tools/test/privacy_bypass_test.dart` with the 15 rules and their fixtures, including D14's key-holder, credential, proof and attempt-map rules (rows Character-derived data, A check fails on any bypass, Worker code reaching for delivery), run it against the tree and fix every finding in the server code, moving the sign-in and character-management reads onto `OwnRead.run` (D14), extracting `SsoRoute._sweepExpired`, storing a `ProvenCharacter` in the attempt, with integration tests that a foreign and a missing character read alike, that `OwnRead.open` refuses another request, and that an expired proven key is refused. Verify: the test passes and `mise run check` passes; flip the rows green.
- [x] 8.2 Verify A2 with `server/kaname_server/benchmark/privacy_scope_benchmark.dart` against the test database (ask the owner first; run only when the gaming check exits 0). Budget: no added lookup and at most 5% on the median. Record the result in the PR.

## 9. Integration checks

- [x] 9.1 Run the whole affected suite (`mise run check`, server tests through `tool/test_database.dart`) and the analyzer on every changed Dart file; fix every finding.
- [x] 9.2 Mutation sweep: remove each fragment condition, scope check and send-time check in turn and confirm a test fails; list every classed read, stream and topic and the scope it goes through.
- [x] 9.3 Cross-check ADR 0027, design.md and the deploy docs against the code; amend under the drift rule where they differ.

## Workflow follow-up

- Pre-ship review (specwright-review), PR (specwright-pr), archive on the PR branch (specwright-finish). The owner merges.
