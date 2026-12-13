# Connected session checks

The [test map](../tasks.md#test-map) covers all 71 scenarios in `esi-sso`, `web-session` and `member-accounts`. It names the test files and tests, including the cases that need both a client assertion and a database assertion.

The review covers the behaviour this change adds or changes for real users and callers. Sessions, cookies, permissions, revoked access and data from EVE are in scope. Guards against our own code misusing an internal API are notes, not blockers.

## When a request is still in flight

Test names below identify the case or the common prefix of a parameterized set. PostgreSQL cases wait for the other backend to reach the account lock. A controlled clock determines the deadline. App cases hold a response or notification until the competing change has happened.

| Change during the request | Tests | Result checked |
|---|---|---|
| Session expires during callback or admission | `the session runs out during the standing read`, `Expiry at the account lock denies bulk sign-out permanently` | No stale cookie or unauthorized deletion. Clock rollback cannot revive a session whose expiry committed. |
| Authentication succeeds but activity storage fails | `Activity cannot be recorded` | Viewer, RPC and list calls keep their own results and the last known activity. |
| Sign-in races with revocation | `Ninth sign-in and remote sign-out`, `Another sign-in finishes before acceptance`, `Another sign-in finishes after acceptance`, `An attempt already open at EVE survives signing out everywhere else` | Both lock orders, including equal clock values. Only sign-ins admitted before the cutoff can be removed. |
| Another request revokes the acting session | `The acting session ends before admission`, `Competing bulk sign-outs preserve exactly the admitted actor` | The loser cannot use an earlier admission to revoke the winner. |
| A target ends, transfers, becomes blocked or leaves the account | `The target vanishes or belongs elsewhere`, `Membership or session changes`, `A session issued after unlink cannot list or revoke the alt` | No cross-account data or revocation. A stale key never addresses a replacement. |
| The browser changes its cookie | `The cookie switched while Settings stayed open`, `A focus check adopts another session during a refusal check`, `B finishes before the old refusal` | No cookie writes. The new session gets its own check. Completing the old one cannot clear it. |
| Viewer object changes without changing credential | `A reload of the same credential cannot discard a refusal`, `A late refusal captured before a same-credential reload still checks` | A real refusal still applies. Sharing the current check does not require the same object. |
| Tab loses its viewer during an EVE write | `A link finishes after another tab signs in`, `The old outcome was lost`, `No cookie remains`, `Recovery is not a signed-out tab` | Recheck the cookie, keep an inconclusive reload pending and respect sign-out and unlink recovery. Never announce the former session’s result. |
| Account becomes idle during a reload | `An older idle reload cannot replace a newer` | A late answer cannot overwrite a failed or successful newer reload. |
| Origin, viewer, membership, route or local sign-in changes | `A late page arrives after a viewer change`, `Fence a pending row on`, `Hidden Settings drops rows`, `Controls during unlink recovery` | Discard obsolete row and page replies, including during server changes and view disposal. |
| A row disappears during pagination | `A refresh captured before revocation cannot restore the entry`, `A pending continuation never resurrects a removed row`, `Concurrent actions settle by key, not position` | Keep the removal and all unrelated actions. |
| A row and bulk request overlap | `A single sign-out is still pending`, `A bulk refusal restores a row outcome` | Send on confirmation. Cover both server orders and both reply orders, including lost and refused replies. Only a definite bulk refusal restores the row outcome. |
| Membership changes during bulk sign-out | `An alt joins during sign-out`, `A dispatched result waits through a suspended membership read`, `A different credential takes over` | Refresh without repeating the write. Keep its result only for the same credential and origin. |
| The response is lost or the transaction aborts | `A server error interrupts deletion`, `An unconfirmed commit cannot revoke a replacement on a check`, `Checking fails after an uncertain sign-out` | No partial commit. Checking reads only. Another press needs another confirmation. |
| Settings closes or opens again | `Return to Settings before the result arrives`, `Return to Settings with an uncertain result`, `Refusal after leaving the dialog`, `A returning refusal hides but does not erase a lost reply` | At most one request, no retained rows. Preserve a refusal until action. Dismiss reveals unresolved uncertainty. |

## Browser and presentation

Two fresh Chrome profiles used the release Wasm build through the shipped Caddy configuration. The browser harness supplied the EVE stand-in. One profile signed out the other from Settings. The revoked browser reloaded at `/settings#account` behind the sign-in gate. Another tab replaced the first profile’s cookie for the same signer. The old tab showed the replacement notice. The new tab confirmed **Sign out everywhere else** by keyboard, starting on **Cancel**. The actor stayed signed in after reload and the other profile returned to the gate. Neither revocation response set a cookie.

The 390 px and desktop captures showed the marked current row, local end date, identical-client hint and actions in both themes. The [desktop](desktop.png) and [phone](phone.png) examples show the test pilot. Widget tests cover focus, larger text, lost replies and returning to an addressed section.

## Contract checks

- ADRs 0005 and 0017: a session action does not move an EVE credential. The bulk case checks the sealed credential and opt-in separately from the sign-in rows.
- ADRs 0019, 0020 and 0022: the server still checks the exact signer and current account. A transfer or unlink cannot be undone by presenting a list key. Session metadata grants no access.
- ADR 0023 and the deployment guide: identity-only sign-in and the HttpOnly cookie remain in force. The dated change applies 30 days to new sessions only. The cookie gets the remaining lifetime, native credentials stay in memory and the list never includes a session reference.

## Mutation results

Each of the 83 probes changed one decision in an isolated copy. The named test failed with that change. Build failures and timeouts do not count.

The first sampling probe exposed a gap: the viewer’s outer error handler masked the fault, so the case now covers RPC and list calls too. The idle-reload test needed a second, successful reload that kept the same membership epoch.

The membership case checks that the old action disappears before waiting for fresh rows. A separate refresh case returns the removed key in an old snapshot, and the idle case now requires a reload without a second focus event.

| Changed decision | Failing test |
|---|---|
| Extend the fixed lifetime | `An active browser and app both reach expiry` |
| Keep nine sessions | `Another sign-in reaches the limit` |
| Keep unknown activity before known activity | `Unknown activity and equal times` |
| Reverse the issuance tie-break | `Unknown activity and equal times` |
| Remove the most recently active session | `Another sign-in reaches the limit` |
| Skip activity advancement | `An active browser survives native restarts` |
| Propagate activity failure | `Activity cannot be recorded` |
| Accept oversized browser metadata | `Old or unrecognised client` |
| Keep raw native platform | `Old or unrecognised client` |
| Reset cookie lifetime after standing | `The callback finishes after session creation` |
| Send an expired cookie | `the session runs out during the standing read` |
| Admit a seventeenth request | `All capacity is exhausted` |
| Use a reserved slot for listing | `List capacity is exhausted` |
| Permit a parallel list for the same account | `Another character requests the same list` |
| Accept a non-bucket cursor | `A site or a reference tries to act alone` |
| Hide the current marker | `End a second browser` |
| Read an extra display row | `More sessions than one page` |
| Include a just-expired session | `Membership or session changes` |
| Repeat the cursor key | `More sessions than one page` |
| Permit remote revocation of the acting entry | `The target vanishes or belongs elsewhere` |
| Widen exact deletion to another account | `The target vanishes or belongs elsewhere` |
| Include the actor in bulk revocation | `Confirm with several characters and pages` |
| Widen bulk revocation beyond the account | `Confirm with several characters and pages` |
| Misreport an absent entry | `The target vanishes or belongs elsewhere` |
| Share checks across credentials | `B finishes before the old refusal` |
| Let a late A clear B’s check | `A focus check adopts another session during a refusal check` |
| Let A’s stale refusal drop B or C | `B finishes before the old refusal` |
| Allow a stale reload completion | `An older idle reload cannot replace a newer confirmed reload` |
| Discard a deferred reload | `a reload that found the account busy runs when it is idle, and only then says granted` |
| Trust a misplaced current row | `Reject the whole page on invalid shape or continuation` |
| Permit extra fields | `Reject the whole page on invalid shape or continuation` |
| Repeat the boundary key | `Reject the whole page on invalid shape or continuation` |
| Accept a cursor on a short page | `Reject the whole page on invalid shape or continuation` |
| Ignore cookie mismatch on list | `Preserve session refusal through unreadable, oversized and missing replies` |
| Ignore cookie mismatch on a write | `Preserve session refusal through unreadable, oversized and missing replies` |
| Accept a bulk acknowledgment for one row | `Only exact acknowledgments decide the result, without retry` |
| Treat explicit refusal as lost | `Only exact acknowledgments decide the result, without retry` |
| Keep rows across a membership revision | `Fence a pending row on membership` |
| Resurrect a removed row | `A refresh captured before revocation cannot restore the entry` |
| Discard the single outcome on bulk refusal | `A bulk refusal restores a row outcome: revoked, busy, row first true` |
| Publish a single outcome during bulk | `A bulk refusal restores a row outcome: revoked, revokedOthers, row first true` |
| Read a list on pending return | `Return to Settings before the result arrives: before success` |
| Hide the second confirmation after a failed check | `Checking fails after an uncertain sign-out: no list false` |
| Show a lost reply when only this session remains | `Return to Settings with an uncertain result: only` |
| Offer retry on unsupported servers | `An older server has no list` |
| Let an unconfirmed single press replay | `A lost sign-out is checked by reading, never replayed` |
| Carry pending bulk state across credentials | `A different credential takes over` |
| Erase the earlier lost reply on a later refusal | `A returning refusal hides but does not erase a lost reply` |
| Refocus an already seen refusal | `Refusal after leaving the dialog: /settings` |
| Skip bulk reconciliation after an authentication rejection | `Refusal checks the same viewer and never replays automatically` |
| Ignore the device calendar | `Local calendar across midnight: 2 Jan` |
| Suppress focus on a waiting refusal | `Refusal after leaving the dialog: /settings` |
| Hide the unresolved refusal | `Refusal after leaving the dialog: /settings` |
| Repeat the write offer before checking | `The result is unknown: no list false` |
| Duplicate the action on a failed returning list | `Refusal after leaving the dialog: /settings` |
| Send a remote request to end this browser | `Sign out this session` |
| Mislabel several later sign-ins | `Another sign-in finishes after acceptance: 2` |
| Allow a local sign-out while EVE is open | `A permission or character change is finishing: link` |
| Skip the signed-out viewer check after a write | `A link finishes after another tab signs in` |
| Ignore the return to idle | `a reload that found the account busy runs when it is idle, and only then says granted` |
| Stop initially focusing Cancel | `Cancel: keyboard, Escape and button on phone` |
| Allow Escape to close an active request | `Leave during sign-out` |
| End this session instead of a different entry | `Confirmed removal` |
| Keep a list visible during unlink | `Controls during unlink recovery` |
| Erase uncertainty on Dismiss | `A returning refusal hides but does not erase a lost reply` |
| Insert a session without first taking the account lock | `Another sign-in finishes before acceptance` |
| Skip the revocation account lock | `Another sign-in finishes after acceptance` |
| Admit a revoked actor after waiting | `The acting session ends before admission` |
| Expose another account in a list | `Membership or session changes` |
| Admit a blocked target | `Membership or session changes` |
| Treat a cursor as a bulk sign-out request | `Sign out everywhere else from a browser` |
| Deny revocations after twelve lists | `List capacity is exhausted` |
| Skip RPC activity sampling | `Browser and connected app use the same character` |
| Skip SSO activity sampling | `An active browser survives native restarts` |
| Hide the current expiry | `End a second browser` |
| Remove the stale-cookie reply | `The cookie switched while Settings stayed open` |
| Count an expired target as revoked | `Membership or session changes` |
| Hide the involuntary sign-out notice | `An open page loses its viewer` |
| Suppress valid RPC activity | `Browser and connected app use the same character` |
| Report busy as an expired credential | `Another character requests the same list` |
| Leak the account reservation after use | `Another character requests the same list` |
| Reject the reserved account on a fresh page | `End a second browser` |
| Misclassify a malformed or duplicate cursor as unauthenticated | `A site or a reference tries to act alone` |
