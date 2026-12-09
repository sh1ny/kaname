# Review

## Metadata

- **Round:** 6
- **Prior round:** 5, `APPROVE_WITH_CHANGES`; changes applied.
- **Reviewer:** OMP cross-model reviewer
- **Reviewed:** Round 6 amendment in the working tree, the web-session requirement and its scenarios, D12, the test map, and the relevant app, server, and widget-test code. The local Git commit selector was blocked, so I could not inspect `dba6396` directly. Static review only; no tests ran.

## Findings

### Critical (blocking)

None.

### Moderate

1. **The two new outcomes are clear, but the surrounding text still promises more than the code does.** The requirement body says to reload the listed views after *any* unconfirmed outcome, and D12 says the refresh runs whatever the tab now shows. When the viewer check finds no session, the code clears the account and shows sign-in instead of reloading views that no longer have a session. The neighboring `Unconfirmed add-character` scenario also still promises the notice without saying the starting session must remain current. The live permission scenario should account for D12's existing epoch rule: a matching session alone does not guarantee a notice if another change advanced the epoch.
2. **The test map names both cases, but the tests do not assert both complete `THEN`s.** In `write_outcome_test.dart:288–321`, the live test checks the epoch, a viewer request, and the notice enum. It does not check the rendered notice or refreshed data. The revoked test checks `GateSignIn` and the absence of a `WriteNotice` in state, but does not check the rendered sign-in page or that permission words are absent from it. Both outcomes are assertable with the existing widget harness.

### Suggestions

None. The implementation matches the two intended branches on static inspection. `transferLocked` deletes sessions for the transferred identity. On an unknown outcome, `_settleWrite` advances the membership epoch and reloads the viewer before `_announce` checks the recorded session and epoch. If the viewer finds no session, the account clears, the gate shows sign-in, and `_dropStaleNotice` removes any notice that no longer belongs to the shown session.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. Align the requirement body and D12 with the approved split: check the viewer, refresh the applicable views for the session it confirms, and show sign-in without write-outcome words when it confirms no session. Qualify the live permission and unconfirmed add-character notice expectations with the existing session and epoch rules.
2. Complete the mapped widget assertions. In the live case, assert the rendered unconfirmed notice and verify the specified refreshes through observable data or requests. In the revoked case, assert that the sign-in page is rendered and no permission outcome notice is displayed.

CHANGES_APPLIED: yes