# Account checks

Scope: changed behaviour reachable by real callers, including sessions, cookies, permissions, revoked access and data from EVE. Internal misuse without such a caller is a separate concern.

## Scenario coverage

The [test map](../tasks.md) covers 206 scenarios. The 205 green rows name their tests or the browser proof. Row 205 is a build constraint: the same release compiled to both Wasm and JavaScript. No test reads a planning file. Six rows now name the combined browser or widget case that actually exercises the scenario. The workspace check exposed two tests that assumed a filled Add button. Both now check whether the action is enabled, independent of styling.

## What can change during a request

| In flight | What changes | Observation and test |
|---|---|---|
| Viewer, legacy page, ordered page, continuation or retry | Origin, credential, membership or a later refresh | `member_accounts_settings`, `ordered_account`, `character_menu`: the old answer cannot restore the viewer. Only explicit first-page contention schedules two retries. |
| Ordered page or rebuild | Name, rank, main, affiliation, grant, assignment or page membership | `ordered_roster`, `ordered_account`, `account_page`: inconsistent continuations return no rows. The app either replaces the requested prefix together or labels the old cards. A detached viewer loses the old cards immediately. |
| Portrait, logo or public name | Another visit, grant or actor | `account_picture`, `organisation_labels`, `account_page`: pictures use public subjects only. One session can consume a reference once. Missing labels never remove a character. |
| Desktop journal, approval or Skills result | Another computer, assignment generation, origin, transfer or revoked session | `local_renewal`, `character_access_notifier`, `renewal_status`: the four-slot limit includes unresolved probes. Only a matching loaded row contributes a local rejection. An old action cannot open approval for changed control. |
| Add, callback, private collection or native completion | Sign-out, competing tab, wrong proof, later detachment or stale owner | `write_outcome`, `link_collection`, `account_recovery`, `connected_account_protocol`, `character_approval`: losing the answer is not evidence that a link exists. An old attempt cannot give another viewer Undo. |
| Timed notice or Undo | Another main, session, detach, relink, expiry, lost reply or restart | `character_actions`, `account_actions`, `account_recovery`: the active clock stops on focus and hover. The five-minute admission runs under lock. A lost reply triggers exact-session recovery, not another mutation. |
| Make main, permission deletion or unlink | Changed main, rank, character, controller, signer, denial or session loss before dispatch | `account_actions`, `character_actions`, `character_unlink`: confirmation is checked again. The local-deletion alert belongs only to the original ended session. The next session gets no prior roster or notice. |
| Signed-in sessions, one sign-out or signing out elsewhere | Changed membership, other session, navigation away or interrupted reply | `sessions_notifier`, `sessions_section`, `sign_out_others`, `session_management`: the current credential owns any pending result, not a row cached between visits. |
| Copy, assignment reads and writes | Changed account, group, role, access or server | `account_access`, `access_settings`: no ID appears in a field, confirmation or result. A later page can match the pasted ID. An unidentified removal still needs its separate warning. |
| Menu, picker, search or highlighted command | New viewer, new grant or pending action | `character_menu`, `renewal_status`, `account_commands`, `quick_search`: closing or replacing the selection never activates a substitute action. |

## Decision trials

All 40 changes to production conditions made their named tests fail. The runner used a scratch copy and restored each file before the next trial. The order test needed a rejected **alt**, not a main that always sorts first. The restart test now reports an early return directly rather than waiting on an event that never arrives. The collection test now uses the right session with the wrong verifier. The assignment test checks the action offered with the warning.

| Changed condition | Test file and name fragment | Failure |
|---|---|---|
| D2: widen a page by one | `ordered_roster_test`: Three pages | No third page for the 101st character |
| D2: append despite a changed order | `ordered_roster_test`: An unseen character | Mixed runs instead of restart |
| D2: accept another session cursor | `ordered_roster_test`: Busy, malformed | Foreign cursor accepted |
| D3: exceed the three named contributors | `account_summary_test`: Bounded explanation | Fourth named contributor |
| D4: admit excess name lookups | `organisation_labels_test`: cancelled visit | Overflow obtained a reference |
| D6: accept a stale former main | `account_actions_test`: Choosing a main | Stale main accepted |
| D5: omit the linking session | `account_actions_test`: Expired or superseded | Other session could undo |
| D5: reuse after two main changes | `account_actions_test`: Expired or superseded | Old proof worked after a main changed back |
| D5: admit Undo after the locked deadline | `account_actions_test`: Refused or late Undo | Five-minute boundary passed |
| D6: ignore the collector proof | `link_collection_test`: An exact link | Wrong verifier returned a result |
| D6: ignore changed remaining access | `account_actions_test`: Removing the last | Changed rank accepted |
| D3: count a stale approval as EVE rejection | `account_summary_test`: Policy drift | Incorrect renewal total |
| D2: restart for observation time alone | `ordered_roster_test`: An affiliation sweep | Unchanged order restarted |
| D2: put EVE refusals last | `ordered_roster_test`: An unseen character | Rejected alt no longer second |
| D1: force the new RPC for an older viewer | `ordered_account_test`: Mixed versions | Legacy roster missing |
| D2: stop after one busy reply | `ordered_account_test`: Two sessions load | Second retry missing |
| D2: forget the pending page after restart | `ordered_account_test`: An unseen character | Continuation returned before the next page |
| D3: exceed the desktop probe limit | `local_renewal_test`: A slow journal | Fifth probe started |
| D3: omit local renewals | `local_renewal_test`: The original computer observes | Loaded rejection not counted |
| D5: offer Undo beyond eight active seconds | `character_actions_test`: Link a new alt | Undo still visible at eight seconds |
| D5: expire while Undo has focus | `character_actions_test`: Undo before | Focused Undo disappeared |
| D6: drop the prior local erasure marker | `character_unlink_test`: Another call ends | Missing local-deletion alert |
| D8: show an unmasked value | `access_settings_test`: Hidden input throughout | Clear text visible |
| D8: remove without distinguishing a match | `access_settings_test`: Hidden input throughout | Wrong confirmation action |
| D4: allow a redirect beyond the image host | `account_picture_test`: Optional pictures | Request allowed redirects |
| D7: expose more than six menu entries | `character_menu_test`: An alt opens | Seventh row visible |
| D7: give an exact count with rows still missing | `renewal_status_test`: Known count | Lower-bound wording missing |
| D7: drop eligible per-character commands | `account_commands_test`: Character commands | Renewal command missing |
| D6: accept an obsolete target revision | `account_actions_test`: Choosing a main | Main changed with a stale revision |
| D4: start a fifth public lookup | `organisation_labels_test`: cancelled visit | Fifth public request started |
| D4: reuse a consumed name reference | `organisation_labels_test`: Partial public | Second collection returned labels |
| D4: keep old names past expiry | `organisation_labels_test`: Partial public | No refresh at 24 hours |
| D6: release a result after detachment | `link_collection_test`: An exact link | Stale proof disclosed |
| D5: submit Undo after client expiry | `character_actions_test`: Expired or superseded | Missing expiry message |
| D7: overfill the renewal picker | `renewal_status_test`: More than one affected | Seventh renewal visible |
| D7: approve a changed control revision | `renewal_status_test`: Phone or stale | Stale approval sheet opened |
| D1: collect private results on a legacy server | `connected_account_protocol_test`: Earlier server reports | Legacy response not recognised |
| D5: expire while hovered | `character_actions_test`: Undo before | Hovered Undo disappeared |
| D8: treat an absent ID as a confirmed match | `access_settings_test`: A match appears after | Missing no-match message |
| D7: apply first-page busy policy to the wrong calls | `ordered_account_test`: Two sessions load | First-page retry missing |

## Contract check

- ADR 0005 and the network table in the architecture allow only the three public picture variants. The operator guide describes what the image host sees. This leaves credential, ESI scheduler and handoff policies unchanged (C10, ADR 0017).
- One character signs in for the account. Choosing a main changes presentation, not the signer. Detachment, transfer and reapproval remain separate. Undo never deletes permissions (C1, C2, C6, ADRs 0019, 0020, 0023 and 0024).
- Membership and groups use the same live policy as access checks. The summary describes rank changes without predicting other grants. Account IDs supplied by a pilot stay masked (C4, C8, ADRs 0021 and 0022).
- Policy drift is not an EVE refusal. Loaded desktop evidence adds to the count without sending local character IDs. While pages remain the count is a lower bound (C3, C5, C7). The device list still forgets rows on exit (C9).
