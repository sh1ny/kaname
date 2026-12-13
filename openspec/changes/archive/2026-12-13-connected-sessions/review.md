# Review

## Metadata

- **Round:** 5
- **Prior round:** APPROVE_WITH_CHANGES (M1–M2, seven required changes). The coordinating designer settled M1. The coordinator chose to omit the misleading sentence everywhere rather than keep a history flag.
- **Reviewer:** cross-model CLI (Claude, read-only tools)
- **Reviewed:**
  - **Change artifacts, in full:** `proposal.md`, `design.md`, `tasks.md`, the three spec deltas and the round 4 `review.md`.
  - **App, in full:** `settings_screen.dart`, `section_requests.dart`, `settings_sections.dart` and `member_roster.dart`.
  - **App, in part:** `account.dart` (200-899), `connected_account.dart` (200-840), `top_bar.dart` (575-659) and `static_data_admin_controls.dart` (1-70).
  - **Documents:** ADRs 0010 and 0023 in full, `openspec/roadmap.md` (28-41). `DESIGN.md` was searched only.
  - **Not re-read:** server sources and the other in-force ADRs. As requested, I relied on earlier rounds for these.
- **Required-changes recheck:** 2026-12-13, same reviewer role, new run. It covered only the eight Required Changes, including the coordinator's different correction for M2. This is not another full round.
  - **Change artifacts, in full:** `proposal.md`, `design.md`, `specs/member-accounts/spec.md` and `tasks.md`.
  - **Code:** `settings_screen.dart` in full, `sso_sessions.dart` (560-849) and `member_accounts.dart` (195-279).
  - **Documents:** ADRs 0010 and 0023 in full.

## Findings

**Round 4 required changes**

| Change | Result |
|---|---|
| 1. D9, return while a request is outstanding | Applied. No read or second press until it settles, then one read. A refusal shows at once and persists. |
| 2. T2 edge `Hidden --> Ending` | Applied. The edges from S1 were added too. |
| 3. Scenario "Return to Settings before the result arrives" | Applied, with the persistent refusal added. |
| 4. False "Nothing was signed out" | Resolved differently. No first-load failure or no-list refusal makes the claim, so no history flag is needed. This fixes all three cases in the old M2. |
| 5. Scenario "Loading fails after an earlier sign-out" | Applied. |
| 6. Refusal wording in "The list cannot load" | Applied. |
| 7. Tasks and test map | Applied and extended to 71 rows. |

**Test map.** The 71 rows match the 10 `esi-sso`, 15 `web-session` and 46 `member-accounts` scenarios one to one. Rows 68–71 name the right scenarios. No testable scenario maps to a user task.

**Citations.** The cited `account.dart`, `connected_account.dart`, `settings_screen.dart` and `member_roster.dart` ranges support their claims. M3 concerns behaviour the design does not cite.

**Wording.** No refusal says that other sessions are still live. "The server refused it, so it changed nothing" describes only the latest request and is true for a pre-write refusal.

### Critical (blocking)

None.

### Moderate

All four findings are resolved. See "Required-changes recheck" below. The original text is kept as the record.

**M1. A refusal can erase an earlier uncertain result (D9, T2, C13, "Refusal after leaving the dialog").**
- Reachable sequence:
  1. A bulk reply is lost and the check fails.
  2. The pilot confirms again and leaves Settings.
  3. The second request gets `429 busy`.
- D9 says the refusal "replaces any earlier uncertain message". Its state holds one of "outstanding, its unreported result kind or that a check is needed or has failed", and Resource Bounds allows "one in-memory outcome marker".
- The requirement and C13 clear uncertainty only on a fresh list, a confirmed success or a binding change. D5 also says a refusal "cannot resolve the earlier uncertainty".
- The design does not say what Dismiss shows if the list read also failed. T2 goes to the ordinary `Failed` state, with no Check again and no reminder that the first request may have committed.
- Giving the refusal precedence on screen is fine. It must not delete the older fact.

**M2. A confirmed sign-out can be dropped before it is sent, with no feedback (D5, D9, "Leave during sign-out").**
- After confirmation, the dialog may wait for a row request, which can take up to 10 seconds. "Confirmed and waiting" announces progress, disables the actions and ignores Escape throughout. The pilot cannot tell whether the bulk request has been sent.
- D5 and D9 now allow Back or a route change to close that dialog. A sent request continues. An unsent one is cancelled because "closing the view cancels any unsent action".
- D9's return table has no entry for the unsent case, so Settings returns to an ordinary list. A pilot who confirmed and saw progress can believe a lost device was signed out when nothing was sent.
- The accepted Settings-only limit does not cover this. Here the pilot does return and is still not told.

**M3. The waiting refusal competes with Settings' own scroll and focus on return (D9, task 6.6).**
- D9 says to scroll to the refusal and focus its button when the pilot returns.
- `SettingsScreen` already acts on every return. Without a section fragment it jumps to the top. With one, it scrolls to that section and focuses its heading. Both run in post-frame callbacks (`app/lib/settings/ui/settings_screen.dart:83-131`).
- The design names no order, so the result depends on callback registration. The page can jump to the top and leave the focused refusal off screen, or focus can move to another section's heading.
- D9 also does not say whether this repeats on later visits. The notice persists until the pilot acts, so repeating it would take over every visit to Settings.

**M4. The wording rule that replaced the history flag is not a carried constraint (D9, Carried constraints).**
- D9 rejects the flag only because load failures and no-list refusals "make no claim about earlier actions".
- The later `account-and-characters` change reworks this area. If it restores a reassuring sentence, the false message returns and no state exists to prevent it.

### Suggestions

- **S1. State where focus goes when Back closes the dialog but Settings stays visible.** The outstanding view shows only the progress message, so the button that opened the dialog is gone. The section heading matches D5's existing fallback.
- **S2. Scroll to a refusal only on return.** The "Refused" row also scrolls when the reply arrives while the pilot waits. That can move the focused control off screen even though focus is left alone.
- **S3. Say what Cancel restores after a new press from the refusal notice is itself refused.** D9 clears the notice on confirmation, while D5 says Cancel restores the earlier messages. Restoring the notice would satisfy both.
- **S4. Name the result for a 401 or 409 when the viewer check is inconclusive or finds the same session.** D9's table has no matching row, so the progress message has no defined end. The request was rejected before writing, so the "Refused" row would be accurate.
- **S5. Move row 68 from task 6.5 to 6.6.** Its scenario needs the persistent refusal, which 6.6 implements, but 6.5 marks it green.
- **S6. Keep focus in the question when a refusal restores a row result (added at recheck, optional).** After a definite refusal the dialog stays open with focus on Try again, and D7 then applies the row's own result. D5's normal row handling moves focus to the next action after a removal. While the question is open, update the row without moving focus. On Cancel, return to the opener, or to the heading if it has gone.

### Required-changes recheck

The correction for M2 differs from changes 4 and 5 as written. The coordinator removed the confirmed-but-unsent state instead of adding a message for it. This fixes the cause, and I accept it in place of those two edits and the matching part of change 8.

| Change | Result | Evidence |
|---|---|---|
| 1. Separate uncertainty from the latest result | Verified | D9's Choice keeps the latest result or undismissed refusal separate from the uncertainty marker. The "Refused" row hides the uncertain message without clearing it, and Dismiss restores both messages and both actions. Resource Bounds allows "at most one in-memory result and one uncertainty marker". |
| 2. T2 dismissal edges | Verified | `Refused --> Failed` now requires no earlier uncertainty, and `Refused --> CheckFailed` covers the other case. Dismissing during a read goes to `Loading`, which already has an edge to `CheckFailed`. |
| 3. Scenario "Refusal after leaving the dialog" | Verified | The refusal appears "in place of" the uncertainty. Dismissing it shows the uncertainty again with Check again, unless a fresh list or confirmed success resolved it. |
| 4. Unsent confirmation in D9 | Verified, by the coordinator's alternative | D5, D7 and D9 recheck the binding and dispatch in the confirmation handler. D7 states that no confirmed action waits in the app. No unsent state or message remains in the design, spec or tasks. |
| 5. Scenario "Leave during sign-out" | Verified, by the coordinator's alternative | Escape does nothing after dispatch. Back or another route closes the question, and the app tracks the original request without cancelling or repeating it. |
| 6. Scroll and focus priority | Verified | Settings finishes its own navigation first. Only the first presentation of a waiting refusal then takes scroll and focus, even over an addressed section. Later visits navigate normally, and a refusal arriving on screen moves neither. The cited range supports the claim, and the scenario has a matching clause. |
| 7. C14 | Verified | C14 is listed with one destination. The requirement "The list stays usable while it loads" contains the rule. |
| 8. Tasks | Verified | Task 6.2 keeps C14. Task 6.6 covers the second refusal, failed read and dismissal, Back with a row pending, other routes, returns with no fragment and with `#server`, and later visits. Tasks 3.1 and 6.3 cover the lock and reply orders. |

**Overlap of a row request and the bulk request**

- **Lock order.** Both transactions take the account lock before any session lock. If the single deletion commits first, the bulk deletion covers the remaining rows. If the bulk deletion commits first, the single one finds its target absent. The acting session survives either way, and the design has no reverse lock order. The existing helper and unlink path use the same order (`server/kaname_server/lib/src/esi/sso_sessions.dart:662-704`, `server/kaname_server/lib/src/esi/member_accounts.dart:208-247`).
- **Bulk committed or uncertain.** The row's feedback is held during the request and then discarded, whichever reply arrives first. Only the bulk result is shown. An uncertain bulk result never replays the row request.
- **Bulk definitely refused.** The current row shows its own result, including Check again for a lost reply. A row still pending settles normally.
- **Back or another route.** Rows are discarded, the request continues and one fresh read follows settlement. A later refusal appears above that fresh list and does not revive old rows. Back leaves the router location unchanged, so it does not trigger Settings' return scroll.
- **Membership or credential change.** Old row results are never restored. A bulk result survives a membership refresh only for the same credential.

**Test map.** It still has 71 rows matching 46 `member-accounts` scenarios, with the other two specs' rows unchanged in number. Row 53 covers overlap in both app and server tests, row 65 covers the restored row result, and rows 70–71 cover leaving and the later refusal.

S1–S6 are optional and do not affect this result.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

Changes 1–3 fix M1, 4–5 fix M2, 6 fixes M3, 7 fixes M4 and 8 covers the tests. Change 4 adds pilot-facing text, so confirm its wording with the coordinating designer. No scenario is added, so the map stays at 71 rows.

**Recheck note:** The list below is the original record. The coordinator replaced changes 4 and 5, and the not-sent part of change 8, with immediate dispatch on confirmation. The reviewer accepted that alternative. Do not add the not-sent text.

1. **`design.md`, D9 and Resource Bounds:**
   - In the Choice, replace "Remember only that it is outstanding, its unreported result kind or that a check is needed or has failed." with "Remember only whether a request is outstanding, the latest unreported result or undismissed refusal and, separately, whether an earlier uncertain result still needs a check or has failed one."
   - In the "Refused" row, replace "This describes the latest request and replaces any earlier uncertain message." with "This describes the latest request. It hides any earlier uncertain message but does not clear that uncertainty. A fresh page read below the refusal resolves it without another message."
   - In the same row, after "Dismiss returns focus to the heading and restores normal placement of actions.", add "If earlier uncertainty is still unresolved, Dismiss restores its messages with Check again and Sign out everywhere else."
   - In the "Everywhere else" row of Resource Bounds, replace "one in-memory outcome marker" with "at most one in-memory result and one uncertainty marker".
2. **`design.md`, T2 diagram:** Replace `Refused --> Failed: dismiss after load error` with `Refused --> Failed: dismiss after load error, no earlier uncertainty`. Add `Refused --> CheckFailed: dismiss after load error with earlier uncertainty`.
3. **`specs/member-accounts/spec.md`, "Refusal after leaving the dialog":** Replace "replacing any earlier uncertainty message" with "in place of any earlier uncertainty message". Add: "**AND** if no fresh list or confirmed success has resolved an earlier uncertain result, dismissing the refusal shows that uncertainty again with Check again".
4. **`design.md`, D9:** After "Before dispatch, closing the view cancels any unsent action.", add: "Back from the waiting dialog does the same. If the pilot had already confirmed, keep a “not sent” result and treat it like a refusal, with the text “Kaname couldn't sign you out everywhere else. The request wasn't sent, so it changed nothing.”"
5. **`specs/member-accounts/spec.md`, "Leave during sign-out":** Add: "**AND** if the pilot leaves after confirming but before dispatch, the app sends nothing and reports in Settings that the request was not sent, keeping that message until dismissal or a new confirmation".
6. **`design.md`, D9:** After the result table, add: "Settings already scrolls to its top or to the addressed section on return (`app/lib/settings/ui/settings_screen.dart:83-131`). Let that finish first. Then a refusal that was waiting takes scroll and focus, even over an addressed section. Do this only the first time the refusal is shown. Later visits leave scroll and focus to Settings."
7. **`design.md`, Carried constraints:** Add: "**C14:** Load failures and no-list refusals make no claim about earlier sign-outs, because the app keeps no history that could support one. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: The list stays usable while it loads".
8. **`tasks.md`:**
   - In 6.2, add: "Keep C14 in `The list stays usable while it loads`."
   - In 6.6, before "Mark rows 70–71 green", add: "Refuse a second request after an uncertain first one, fail the read, dismiss and verify that the uncertainty returns. Leave by Back and by route while a row request delays dispatch, and verify that nothing is sent and the not-sent message appears. Return to a waiting refusal with no fragment and with `#server`, and verify its final scroll and focus. Return again and verify that Settings keeps its normal scroll and focus."

CHANGES_APPLIED: yes

## Rebuttals

None.