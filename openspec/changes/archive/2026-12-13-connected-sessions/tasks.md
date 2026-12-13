# Tasks

## Test map

`S` means `server/kaname_server/test/integration`, `A` means `app/test`. Count data rows from 1. Each test takes the scenario name. When two files are listed, both must pass before marking the row green. Red means coverage is outstanding, not that a test has run. Rows 6, 14 and 16 are regression cases: establish the baseline, keep it green and prove the test catches a mutation in task 7.2. Do not manufacture failures for existing behaviour.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| esi-sso → Connected sessions have a fixed lifetime | An active browser and app both reach expiry | `S/esi/connected_sso_test.dart` | An active browser and app both reach expiry | green |
| esi-sso → Connected sessions have a fixed lifetime | Upgrade with an existing credential | `S/migrations_test.dart` | Upgrade with an existing credential | green |
| esi-sso → Connected sessions have a fixed lifetime | Another sign-in reaches the limit | `S/esi/connected_sso_test.dart` | Another sign-in reaches the limit | green |
| esi-sso → Connected sessions have a fixed lifetime | An active browser survives native restarts | `S/esi/connected_sso_test.dart` | An active browser survives native restarts | green |
| esi-sso → Connected sessions have a fixed lifetime | Unknown activity and equal times | `S/esi/connected_sso_test.dart` | Unknown activity and equal times | green |
| esi-sso → Connected sessions have a fixed lifetime | Restart a connected native app | `A/esi_sso/native_sign_in_page_test.dart` | Restart a connected native app | green |
| esi-sso → Session descriptions protect device privacy | Activity cannot be recorded | `S/esi/connected_sso_test.dart` | Activity cannot be recorded | green |
| esi-sso → Session descriptions protect device privacy | Browser and connected app use the same character | `S/esi/connected_sso_test.dart` | Browser and connected app use the same character | green |
| esi-sso → Session descriptions protect device privacy | Old or unrecognised client | `S/esi/connected_sso_test.dart` | Old or unrecognised client | green |
| esi-sso → Session descriptions protect device privacy | A session is denied | `S/esi/connected_sso_test.dart` | A session is denied | green |
| web-session → The cookie shares the session's fixed expiry | The callback finishes after session creation | `S/esi/sso_web_callback_test.dart` | The callback finishes after session creation | green |
| web-session → The cookie shares the session's fixed expiry | Use near expiry | `S/esi/sso_web_callback_test.dart` | Use near expiry | green |
| web-session → A connected app explains a lost session without guessing the cause | An open page loses its viewer | `A/esi_sso/session_gate_test.dart` | An open page loses its viewer | green |
| web-session → A connected app explains a lost session without guessing the cause | No previous viewer | `A/esi_sso/session_gate_test.dart` | No previous viewer | green |
| web-session → A connected app explains a lost session without guessing the cause | The same character signs in elsewhere in the browser | `A/esi_sso/sessions_section_test.dart` | The same character signs in elsewhere in the browser | green |
| web-session → A refusal checks the session that received it | Concurrent refusals for one session | `A/esi_sso/session_checks_test.dart` | Concurrent refusals for one session | green |
| web-session → A refusal checks the session that received it | A focus check adopts another session during a refusal check | `A/esi_sso/session_checks_test.dart` | A focus check adopts another session during a refusal check | green |
| web-session → A settled write checks the browser even when the tab shows no session | A link finishes after another tab signs in | `A/esi_sso/write_outcome_test.dart` | A link finishes after another tab signs in | green |
| web-session → A settled write checks the browser even when the tab shows no session | The old outcome was lost | `A/esi_sso/write_outcome_test.dart` | The old outcome was lost | green |
| web-session → A settled write checks the browser even when the tab shows no session | No cookie remains | `A/esi_sso/write_outcome_test.dart` | No cookie remains | green |
| web-session → A settled write checks the browser even when the tab shows no session | Recovery is not a signed-out tab | `A/esi_sso/write_outcome_test.dart` | Recovery is not a signed-out tab | green |
| web-session → Remote session controls use the shown cookie session | End a second browser | `S/esi/session_management_test.dart` | End a second browser | green |
| web-session → Remote session controls use the shown cookie session | Sign out everywhere else from a browser | `S/esi/session_management_test.dart` | Sign out everywhere else from a browser | green |
| web-session → Remote session controls use the shown cookie session | The cookie switched while Settings stayed open | `S/esi/session_management_test.dart` | The cookie switched while Settings stayed open | green |
| web-session → Remote session controls use the shown cookie session | A site or a reference tries to act alone | `S/esi/session_management_test.dart` | A site or a reference tries to act alone | green |
| member-accounts → Connected Settings lists this account's live sessions | An alt inspects the account | `A/esi_sso/sessions_section_test.dart` | An alt inspects the account | green |
| member-accounts → Connected Settings lists this account's live sessions | The current session predates the longer lifetime | `A/esi_sso/sessions_section_test.dart` | The current session predates the longer lifetime | green |
| member-accounts → Connected Settings lists this account's live sessions | The list omits the deadline | `A/esi_sso/sessions_section_test.dart` | The list omits the deadline | green |
| member-accounts → Connected Settings lists this account's live sessions | More sessions than one page | `S/esi/session_management_test.dart` | More sessions than one page | green |
| member-accounts → Connected Settings lists this account's live sessions | Membership or session changes | `S/esi/session_management_test.dart` | Membership or session changes | green |
| member-accounts → Connected Settings lists this account's live sessions | A late page arrives after a viewer change | `A/esi_sso/sessions_notifier_test.dart` | A late page arrives after a viewer change | green |
| member-accounts → Connected Settings lists this account's live sessions | No connected session | `A/esi_sso/sessions_section_test.dart` | No connected session | green |
| member-accounts → The list stays usable while it loads | Only this session | `A/esi_sso/sessions_section_test.dart` | Only this session | green |
| member-accounts → The list stays usable while it loads | More results fail and then load | `A/esi_sso/sessions_section_test.dart` | More results fail and then load | green |
| member-accounts → The list stays usable while it loads | Duplicate labels and missing information | `A/esi_sso/sessions_section_test.dart` | Duplicate labels and missing information | green |
| member-accounts → The list stays usable while it loads | Loading fails on the first page | `A/esi_sso/sessions_section_test.dart` | Loading fails on the first page | green |
| member-accounts → The list stays usable while it loads | An older server has no list | `A/esi_sso/sessions_section_test.dart` | An older server has no list | green |
| member-accounts → List traffic leaves room for sign-out | Another character requests the same list | `S/esi/session_management_test.dart` | Another character requests the same list | green |
| member-accounts → List traffic leaves room for sign-out | List capacity is exhausted | `S/esi/session_management_test.dart` | List capacity is exhausted | green |
| member-accounts → List traffic leaves room for sign-out | All capacity is exhausted | `S/esi/session_management_test.dart` | All capacity is exhausted | green |
| member-accounts → A pilot can sign out one session at a time | End a browser from an app | `A/esi_sso/sessions_section_test.dart`, `S/esi/session_management_test.dart` | End a browser from an app | green |
| member-accounts → A pilot can sign out one session at a time | Sign out this session | `A/esi_sso/sessions_section_test.dart` | Sign out this session | green |
| member-accounts → A pilot can sign out one session at a time | The target vanishes or belongs elsewhere | `S/esi/session_management_test.dart` | The target vanishes or belongs elsewhere | green |
| member-accounts → A pilot can sign out one session at a time | The acting session ends before admission | `S/esi/session_management_test.dart` | The acting session ends before admission | green |
| member-accounts → A pilot can sign out one session at a time | An uncertain result | `A/esi_sso/sessions_section_test.dart` | An uncertain result | green |
| member-accounts → A pilot can sign out one session at a time | The server declined before acting | `A/esi_sso/sessions_section_test.dart` | The server declined before acting | green |
| member-accounts → A pilot can sign out one session at a time | Confirmed removal | `A/esi_sso/sessions_section_test.dart` | Confirmed removal | green |
| member-accounts → A pilot can sign out one session at a time | A permission or character change is finishing | `A/esi_sso/sessions_section_test.dart` | A permission or character change is finishing | green |
| member-accounts → A pilot can sign out one session at a time | Controls during unlink recovery | `A/esi_sso/sessions_section_test.dart` | Controls during unlink recovery | green |
| member-accounts → A pilot can sign out everywhere else | Confirm with several characters and pages | `S/esi/session_management_test.dart` | Confirm with several characters and pages | green |
| member-accounts → A pilot can sign out everywhere else | Nothing else to end | `A/esi_sso/sign_out_others_test.dart` | Nothing else to end | green |
| member-accounts → A pilot can sign out everywhere else | Cancel | `A/esi_sso/sign_out_others_test.dart` | Cancel | green |
| member-accounts → A pilot can sign out everywhere else | A single sign-out is still pending | `A/esi_sso/sign_out_others_test.dart`, `S/esi/session_management_test.dart` | A single sign-out is still pending | green |
| member-accounts → A pilot can sign out everywhere else | The viewer changes | `A/esi_sso/sign_out_others_test.dart` | The viewer changes | green |
| member-accounts → A pilot can sign out everywhere else | Another sign-in finishes before acceptance | `S/esi/session_management_test.dart` | Another sign-in finishes before acceptance | green |
| member-accounts → A pilot can sign out everywhere else | Another sign-in finishes after acceptance | `S/esi/session_management_test.dart`, `A/esi_sso/sign_out_others_test.dart` | Another sign-in finishes after acceptance | green |
| member-accounts → A pilot can sign out everywhere else | Another session ends first | `S/esi/session_management_test.dart` | Another session ends first | green |
| member-accounts → Signing out everywhere else has one outcome | An alt joins during sign-out | `A/esi_sso/sessions_notifier_test.dart` | An alt joins during sign-out | green |
| member-accounts → Signing out everywhere else has one outcome | A different credential takes over | `A/esi_sso/sessions_notifier_test.dart` | A different credential takes over | green |
| member-accounts → Signing out everywhere else has one outcome | Only the refresh fails | `A/esi_sso/sign_out_others_test.dart` | Only the refresh fails | green |
| member-accounts → Signing out everywhere else has one outcome | A server error interrupts deletion | `S/esi/session_management_test.dart` | A server error interrupts deletion | green |
| member-accounts → Signing out everywhere else has one outcome | Definite refusal before any change | `A/esi_sso/sign_out_others_test.dart` | Definite refusal before any change | green |
| member-accounts → Signing out everywhere else has one outcome | The result is unknown | `A/esi_sso/sign_out_others_test.dart` | The result is unknown | green |
| member-accounts → A pilot can sign out everywhere else | The list cannot load | `A/esi_sso/sign_out_others_test.dart` | The list cannot load | green |
| member-accounts → Signing out everywhere else has one outcome | A bulk refusal restores a row outcome | `A/esi_sso/sessions_notifier_test.dart` | A bulk refusal restores a row outcome | green |
| member-accounts → Signing out everywhere else has one outcome | Checking fails after an uncertain sign-out | `A/esi_sso/sign_out_others_test.dart` | Checking fails after an uncertain sign-out | green |
| member-accounts → Signing out everywhere else has one outcome | Return to Settings with an uncertain result | `A/esi_sso/sign_out_others_test.dart` | Return to Settings with an uncertain result | green |
| member-accounts → Signing out everywhere else has one outcome | Return to Settings before the result arrives | `A/esi_sso/sign_out_others_test.dart` | Return to Settings before the result arrives | green |
| member-accounts → The list stays usable while it loads | Loading fails after an earlier sign-out | `A/esi_sso/sign_out_others_test.dart` | Loading fails after an earlier sign-out | green |
| member-accounts → Signing out everywhere else has one outcome | Leave during sign-out | `A/esi_sso/sign_out_others_test.dart` | Leave during sign-out | green |
| member-accounts → Signing out everywhere else has one outcome | Refusal after leaving the dialog | `A/esi_sso/sign_out_others_test.dart` | Refusal after leaving the dialog | green |

## 1. Session storage, lifetime and activity

- [x] 1.1 Verify A1 before choosing label tokens. Compare browser, embedded and native request fixtures, including an ambiguous header, with the classification rules in D1. Confirm that labels are display hints and an unknown family still permits sign-in. Verify A2 by checking the server and database UTC sources, the injected clock in the callback harness and the operator clock requirement. Exercise a delayed callback and a clock offset without comparing test time with the host's calendar.
- [x] 1.2 Write failing migration, issuance, activity and cookie cases for rows 1–5 and 7–12. Verify the old migration, 24-hour limit or missing fields cause the failures. Use one injected clock across every issue, filter, sample, admission, prune and callback path. Include a lost expiry reply, restart, clock reversal and failed commit.
- [x] 1.3 Add the server-only session fields, unique key and paging index. Generate models and a migration with the pinned CLI. Apply it to a populated scratch database, including a null reference, distinct signers and a short remaining lifetime. Verify unique independent keys, unchanged credentials and deadlines, then mark row 2 green.
- [x] 1.4 Implement the fixed lifetime, bounded family classification and best-effort activity sampler in D1. Isolate sampling after admission locks, cover RPC and SSO use, skip unchanged buckets and prove a failed sample cannot change the call result. Verify rows 1, 7–12, the cookie and secret-sentinel cases, and mark passing rows green. Keep C2 and C9 in the two `esi-sso` requirements and replace the obsolete gap comment on `SsoSessions.signIn`.
- [x] 1.5 Take the account lock before reading or evicting an existing account's sessions. Apply D6 with unknown activity first and oldest as tie-breaker. Record C6 on `SsoSessions.lockAccountMains`. Verify rows 3–5 against the actual surviving credentials, update all affected expiry-boundary fixtures and mark the rows green.
- [x] 1.6 Append the owner-approved 2026-12-13 follow-up to ADR 0023 pointing to `connected-sessions`. Preserve the original decision and consequences. Update the operator guidance on fixed expiry, synchronized clocks and private session data. Verify the note and guidance by reading them, not from a test.

## 2. Account-scoped listing and exact revocation

- [x] 2.1 Write failing HTTP and Postgres tests for rows 22, 24–25, 29–30, 41 and 43–44. Cover cookie and bearer mode, malformed and repeated input, mixed credentials, cursor ties, a disappearing cursor row, a blocked or transferred signer and a foreign account. Verify the missing operations fail for the expected reason.
- [x] 2.2 Implement D2 and D3 listing. Bind reads to the live actor, project the current row and actual deadline only once, then page other sessions by most recent use. Test oldest-server rows, unknowns, maximum escaped names, stale viewers and repeated page requests. Verify rows 29–30 and the list cases for 24–25. Mark completed rows green.
- [x] 2.3 Implement remote revocation by independent entry key, rechecking actor and target under ordered locks. Test reciprocal requests, loss of the actor while waiting, unlink, transfer and a ninth sign-in competing for the oldest session in both orders. Use event barriers, not elapsed times. Verify rows 22, 24–25 and 43–44, include C1 in the `web-session` remote controls requirement and mark the rows green. Verify row 41 on the server, leaving it open for 5.5. Test that entry keys cannot use the reference-only end route and that remote responses cannot clear a cookie.

## 3. Sign out everywhere else and protect sign-out capacity

- [x] 3.1 Write failing route and transaction tests for rows 23, 50, 53, 55–57 and 61. Cover all signing characters, targets beyond the first page, null references, a foreign account, the exact actor, no remaining targets, mixed credentials, competing bulk actions, a revoked or expired actor at the lock and a forced rollback. Use barriers for both lock orders of single and bulk requests. Verify absence of the operation makes the new cases fail.
- [x] 3.2 Implement the single account-wide delete under D7. Verify both orders against sign-in with an identical clock instant and a pending EVE approval that finishes later. Drop a committed reply and verify the next read cannot revoke a replacement. Assert no changes to EVE authority. Keep C7 and C8 in the `member-accounts` outcome and cutoff requirements. Run rows 23, 50, 53, 55–57 and 61 and mark them green except rows 53 and 56, which also need 6.2 and 6.4.
- [x] 3.3 Add failing event-driven admission tests for rows 38–40. Hold a read while an alt requests the same account. Hold all 12 list slots before database acquisition, admit single and bulk revocations, fill 16 slots and prove overflow starts no database work. Verify failures before adding the guards.
- [x] 3.4 Implement D8 with one list per account and four of 16 slots protected from list traffic. Release reservations on every exit. Verify later calls proceed after errors, disconnects and successful completion. Keep C11 in `List traffic leaves room for sign-out`, run rows 38–40 and mark them green.

## 4. Correct viewer checks and sign-in feedback

- [x] 4.1 Establish row 16 as a same-session regression test and verify it passes. Write failing tests for both #74 races, rows 17–21. Hold A's refusal, adopt B, refuse B twice and finish the checks in both orders. Also change only the viewer object, then refuse a call holding the old instance. Test settled links and permissions after losing the viewer with a replacement, no cookie, a lost outcome, an unavailable check and pending recovery. Verify the missed checks or stale outcomes before changing the logic.
- [x] 4.2 Implement D4, keying both guards and the pending check by origin and credential. Document C3 on `AccountNotifier.checkSession`. Verify rows 16–17 and the static-data admin, roster and call-log callers. Mark the two rows green.
- [x] 4.3 Require a confirmed viewer or absence before consuming a signed-out tab's pending write reload. Document C10 on `SignInNotifier._runPendingReload`. Exercise idle notification during a reload and a newer pending reload after failure. Verify rows 18–21 and the existing unlink recovery tests, then mark those rows green.
- [x] 4.4 Establish regression coverage for native restart and a fresh visit (6 and 14). Add failing gate tests for row 13. Verify loss by focus, refusal and reload on the applicable platforms, plus sign-out, self-unlink and recovery. Check the three possible causes and return destination without assuming which cause applies.
- [x] 4.5 Have the account notifier own the involuntary-loss explanation on web and native. Localize the exact approved D5 text and announce it before the heading. Record C4 on `ConnectedSession`. Verify the named tests and localization checks, then mark rows 6 and 13–14 green.

## 5. Connected Settings list and individual actions

- [x] 5.1 Write failing tests for the three operations in `A/esi_sso/sessions_client_test.dart`. Exercise a native system label, origin isolation, credential headers, size and cursor validation, wrong current marker, unknown fields, missing deadline, exact acknowledgments, 401 and 409 with unreadable bodies, older-server 404, busy and lost replies. Verify the absent client support causes the failures.
- [x] 5.2 Implement typed requests and replies on the existing connected transport. Send only a coarse native system family. Verify the client tests pass and no action follows redirects, replays a write or sends a credential to another origin.
- [x] 5.3 Write failing notifier and widget cases for rows 15, 26–28, 31–37, 41–42 and 45–49. Include offstage return, suspension, server change, stale action completion, duplicated descriptions, cross-midnight local dates in both directions, retry focus and accessibility announcements. Confirm each failure concerns the new behaviour.
- [x] 5.4 Implement the scoped notifier, separate membership generation, current-session row, Show more, failure states and the replacement notice owned by the sign-in notifier. Insert the localized section immediately after EVE account. Verify rows 15, 26–28 and 31–37, including a new credential for the same signer and a reload of the same credential. Mark those rows green.
- [x] 5.5 Wire current sign-out to the existing flow and implement immediate, independent remote actions. Preserve per-row focus and errors, remove by key only and distinguish absent, refused and unconfirmed results. Exercise out-of-order replies and Check again without a second write. Keep C5 in the `member-accounts` single-session requirement. Verify rows 41–42 and 45–49 and mark them green.
- [x] 5.6 Run the Settings and menu caller tests plus localization checks. Verify the section and focus order on wide and 390 px views, in both themes, with keyboard, large text and screen-reader labels. Update the pilot-facing Settings guidance where it already describes these controls. Verify it distinguishes this sign-in from other browsers and apps.

## 6. Confirm and recover account-wide sign-out

- [x] 6.1 Write failing notifier and widget cases for rows 51–54, 56, 58–60 and 62–71. Include phone sheet, Escape versus Back and route changes, repeated confirmation, pending single action, late stale page, cancellation before dispatch and a new credential during each wait. Verify the missing behaviour causes each failure.
- [x] 6.2 Implement immediate dispatch on confirmation, including a held row request, first-page busy, unavailable, unusable reply and pending retry. Keep C14 in `The list stays usable while it loads`. Verify first-load errors and no-list refusals never say “Nothing was signed out.” Test focus order, no unsupported-server action and a result independent of list success. Verify one dispatch, focus containment and restoration. Run rows 51–54 and 64 and mark them green.
- [x] 6.3 Retain bulk results when only membership changes. Use barriers for both reply orders with successful, refused and lost replies for each action. Verify bulk takes precedence, a definite bulk refusal restores only current row outcomes, and a lost row gets Check again. Test refresh order, suspension, eligibility at dispatch and later re-entry. Keep C12 in `Signing out everywhere else has one outcome`. Verify no previous rows reappear and changing credentials drops the outcome. Mark rows 58–59 and 65 green after the tests pass.
- [x] 6.4 Localize and exercise post-commit refresh, one or several later sessions, failed read after success, definite refusal and unconfirmed results with and without rows. Drive notices with a fake clock. Verify rows 56, 60 and 62–63, then mark them green. Explain in the pilot guidance that checking does not send another request to sign out, and reloading the tab loses the reminder.
- [x] 6.5 Implement D9 and keep C13 in `Signing out everywhere else has one outcome`. Verify rows 66–67 and 69 from both entry states. Test failed check, both messages, retained focus, cancel and reconfirm, late reads, repeated uncertainty and credential replacement. Fail the next load after confirmed bulk, confirmed single and lost single sign-out. Mark these rows green.
- [x] 6.6 Exercise Back immediately after confirmation with a row still pending, other route changes, Escape and every returning read outcome. Verify one dispatch, no read while outstanding, one refresh after settlement, no dialog restoration and no retained rows or repeated announcements. After a lost reply show one explanation above fresh other sessions and none with only this session. Implement the persistent returning refusal above the list with one bulk button. Refuse a second request after an uncertain first one, fail the read, dismiss and verify that both uncertainty actions return. Exercise cancellation and a refusal that arrives while away or on screen. Return with no fragment and with `#server`. Verify final scroll and focus on the refusal only on first return and normal navigation afterward. Mark rows 68 and 70–71 green when the tests pass. Document the Settings-only limit and verify the guidance states when a pilot may miss a refusal.

## 7. Integration and review evidence

- [x] 7.1 Exercise the built web app and real cookie boundary with the existing browser harness and isolated test services. Check two browser sessions, a second tab replacing the viewer, single and bulk revocation, reload and the return destination. Confirm focus, notices and screenshots match the approved desktop and phone layouts in light and dark. Keep private comparison material outside the repository.
- [x] 7.2 [evidence] Map every session change during a request to a named test, including lock order, expiry, sign-out, replacement, membership, recovery, disposal and server changes. Mutate each changed decision individually, identify the test that fails for each, restore the production behaviour and verify the affected tests pass. Record the scenario and mutation results → evidence/session-checks.md
- [x] 7.3 Compare the implementation with the ADRs, approved design, public guidance and all 71 green test map rows. Run strict OpenSpec validation, generated-code drift, formatting, analysis, localization and the affected app, browser and server checks. Verify their results on the final revision. Run heavy jobs separately after the load check or use equivalent CI on the same commit.

## Workflow follow-up

- Report the first passing Claude pre-ship review. Ship and monitor the PR, handle feedback and checks, then ask for archive approval. Archive on the PR branch and validate before reporting ready. The owner merges.
- Start `account-character-authority` only after this PR merges. The remaining M4 live sign-in walk belongs to milestone close.
