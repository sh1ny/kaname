# Review

## Metadata

- **Round:** 5
- **Prior round:** 4, `REVISE`. The owner requested a recheck of the end-by-reference fix and the remaining findings.
- **Reviewer:** OMP cross-model reviewer
- **Reviewed:** Proposal, design, five spec deltas, round 4 review, M4 roadmap and strategy, current specs, cited ADRs, archived ESI SSO design, and the relevant app, server, proxy and test code. Static review only. No tests ran, and third-party package sources were not opened.

## Findings

### Critical (blocking)

None. **The round 4 legacy-session finding is resolved.** D9 rejects anything other than one canonical 32-character lowercase hex reference before querying. The nullable unique index leaves legacy rows with `NULL` references, so a valid reference can match at most one row and cannot match a legacy row. The test map covers malformed input, multiple live legacy rows, deletion of only the named session, and both lock orders with unlink.

### Moderate

1. **Unlink recovery now starts before the request, but the design and spec disagree on when it ends.** The pre-send marker and reload-while-pending scenario resolve the original race. The member-accounts delta lets a surviving replacement session resume roster and own-history reads after `ended` and a subsequent viewer check. D9, the failure table, and the test map still require fresh sign-in. These are different outcomes. Give recovery precedence over the generic D8 session check while the marker is present, and specify what happens if writing the marker fails before send. A missing cookie or inconclusive viewer check is not proof that the old unlink settled.

2. **The RPC admission fix covers roster and access, not all four endpoints in the test map.** D8 places the liveness middleware after the two ingress guards. That fixes the ordering for `memberRoster` and `accessControl`. Those guards pass other endpoint names straight through. Call history takes its slots inside the endpoint after authentication, and static-data admin takes its work tokens later still (`esi_call_log_endpoint.dart:49–69, 109–126`; `static_data_admin_endpoint.dart:54–85`). The test map cannot assert that those guards admit these calls. Also carry forward the existing authentication lookup budgets for roster and access (`sso_sessions.dart:154–172`). The new end route can wait on an unlink's row lock, so it needs an explicit database wait budget and a retryable result that never counts as `ended`.

3. **The web-session sign-out scenarios are corrected, but the shell and state diagram still promise unconditional sign-out.** A stale activation that was already stale locally still does nothing, as `session_actions.dart` requires. A request actually sent for the old reference ends only that session. The subsequent viewer check may show the replacement. The app-shell chip scenario and D6 state diagram still go straight to signed out. The late-reply scenario also needs to say that the server read the old cookie before the replacement sign-in, not merely that the new sign-in happened after the request left.

4. **Canceling a link can discard the only trigger that refreshes membership.** The member-accounts delta says a locally canceled link can still commit and the starting tab finds it on its next check. D10 forgets the attempt, D5 checks held outcomes only for a waiting tab, and D12 drives roster and own-history invalidation from the outcome. A viewer check can return the same session and standing after a successful link. State how the next check finds the change without relying on a new session or an incidental widget rebuild.

5. **The native no-access page can hide the existing Return action.** The original desktop can hold a valid reservation while the signing account has no member standing or capability. D6–D7 then remove Settings, where the only Return control lives (`esi_account_section.dart:60–75, 201–205`). The existing server release checks the live signer, device proof and generation, not member standing (`sso_handoff.dart:326–360`). The new gate can therefore leave a recoverable assignment stuck unless an administrator grants unrelated access. Reconcile this with the existing Return guarantee without opening the frame or weakening the release checks.

6. **Keep the health startup contract explicit.** The unchanged app-server-connection requirement calls the public health endpoint at startup. D6 describes a viewer-driven gate before the frame, but the current first health check starts when the status indicator mounts (`server_indicator.dart:10–22`). Deriving the health client from the current target does not itself start the check. Name what starts it before sign-in and what happens to an in-flight check on Change, so the existing single-flight requirement and the new target-change scenario agree.

### Suggestions

- The remaining round 4 findings are resolved in the design: D8 and the generated-client test map cover a named session with no cookie and preserve anonymous reads; D12 reloads membership after an unknown permission outcome and tests a committed transfer whose outcome was lost; C10 explicitly filters the cookie and reference header and sends both sentinels on the 502 request itself.
- Keep the end-route repeated-field test at the HTTP boundary. The current dispatcher accepts only three path segments and decodes JSON before dispatch (`sso_route.dart:140–183`). Exercise the exact four-segment route with a raw body containing duplicate `sessionRef` keys; a test that starts with an already-decoded map cannot prove rejection. Treat the reference as revocation authority in diagnostics, including when it appears in the end request body.
- Keep A2 and A3 as assumptions until the generated client and real dispatcher tests prove them. For the rejected-return browser case, assert the first navigation to `/` separately from the signed-in router's redirect. Keep the D5 acknowledgment wording about cooperating tabs; it does not authenticate the sender.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. Align D9, the failure table, the member-accounts scenarios and the test map: after `ended`, run a fresh viewer check and resume only for the session it confirms. If no session survives, require sign-in. Specify marker-write failure before send and keep recovery in control until a definitive unlink result or `ended`.
2. Limit the existing ingress-order assertion to roster and access, preserve their lookup budgets, and cover history and admin separately for pre-dispatch 401/409 behavior. Add a bounded wait and an inconclusive, retryable response for the end delete when it cannot acquire the row lock.
3. Update the shell sign-out scenario and state diagram to route `ended` through viewer confirmation. Test both a locally stale activation and a sent request whose cookie already names a replacement. Tighten the late-clearing scenario to order the server's cookie read before the replacement sign-in.
4. Define and test how a canceled web link that later commits is discovered on the next check, including a viewer reply with the same session reference and an old roster-page reply still in flight.
5. Document and test a path for the original desktop to complete ordinary Return when its live signer has no access to the frame. Retain the current signer, proof, generation and parking checks.
6. Name the owner of the startup health check before sign-in and reconcile Change with the single-flight requirement. Test startup and target replacement while the frame is unmounted.

CHANGES_APPLIED: yes