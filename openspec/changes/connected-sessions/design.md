# Connected sessions

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Settings → account client → SSO routes → session authority (Context). |
| T2 State | Yes | Add session metadata and a paged view. |
| T3 Concurrency | Yes | A refusal, a focus event and a callback can all check the viewer (#74). Revocation competes with membership writes. |
| T4 Boundaries | Yes | Server-only table migration and three authenticated JSON operations. |
| T5 Volume | Yes | The limit is per signer, not per list (`server/kaname_server/lib/src/esi/sso_sessions.dart:605-619`). |
| T6 Risk | Yes | A session grants access. Another session's reference could end it without further proof (`docs/adr/0023-identity-only-sign-in-and-web-session-cookie.md:14-16`). |

TIER: FULL

## Context

Scope and owner choices: [proposal](proposal.md), S1–S5. This is the first of three changes. It closes the lifetime and session management gap in `server/kaname_server/lib/src/esi/sso_sessions.dart:464-470` without changing the sign-in proof or EVE authorization.

- `server/kaname_server/lib/src/esi/sso_session_row.spy.yaml:1-20` stores a digest, signer, account, deadline and nullable reference. The last migration added the reference without backfilling it (`server/kaname_server/migrations/20261209164801428-session-ref/migration.sql:6-7`). Issuance samples database UTC, evicts the oldest live session at the signer limit and writes a 24-hour deadline (`server/kaname_server/lib/src/esi/sso_sessions.dart:597-632`). The callback already recomputes whole seconds after reading standing (`server/kaname_server/lib/src/esi/sso_route.dart:573-592`). Native completion omits the deadline (`server/kaname_server/lib/src/esi/sso_route.dart:939-955`).
- Session admission joins the unblocked signer to the account, samples the injected or database clock and deletes an observed expired session (`server/kaname_server/lib/src/esi/sso_sessions.dart:130-137,345-371`). RPC authentication resolves the digest before the endpoint (`server/kaname_server/lib/src/esi/sso_sessions.dart:151-171`). Unlink takes character, account and acting-session locks before detaching the alt and deleting its sessions (`server/kaname_server/lib/src/esi/member_accounts.dart:208-264`). Transfer removes the signing sessions too (`server/kaname_server/lib/src/esi/sso_sessions.dart:814-825`).
- The SSO dispatcher sits before logging, checks the install origin, names stale sessions and bounds JSON (`server/kaname_server/lib/src/esi/sso_route.dart:204-275`). Cookie mode requires an exact marker and origin without Authorization (`server/kaname_server/lib/src/esi/sso_cookie_request.dart:26-45`). The exceptional `session/end` deletes by reference alone and clears a matching cookie (`server/kaname_server/lib/src/esi/sso_route.dart:1021-1063`). The app uses that exception for web sign-out and ambiguous unlink recovery (`app/lib/esi_sso/logic/account.dart:560-604,647-694`).
- Settings keeps its branch mounted when away and embeds the account section (`app/lib/settings/ui/settings_screen.dart:61-65,164-181`). No server keeps the frame, and no-access standing replaces it (`app/lib/esi_sso/logic/session_gate.dart:76-100`). The roster fences each page by membership epoch, client and suspension (`app/lib/esi_sso/logic/member_roster.dart:56-76,125-134`).
- Refusals share a single future, but focus can replace the viewer independently (`app/lib/esi_sso/logic/account.dart:743-768,789-814`). A settled write can return before the ordinary focus check (`app/lib/esi_sso/logic/sign_in.dart:398-411`), and the reload counts a missing session as success (`app/lib/esi_sso/logic/account.dart:828-834`). These are the two gaps in #74.

## Decisions

### D1: Keep the deadline and the private description on the session

- **Choice:** Apply S1 and S3 at issuance. Use a single database UTC instant for the new deadline and first activity. Generate a random UUIDv4 `entryKey` per session, including existing rows, independent of the credential, digest and `ref`. Add a unique constraint, nullable family, system and activity fields and an `(accountId, lastUsedAt, entryKey)` paging index. Use Serverpod's `UuidValue, default=random` and a generated migration. Inspect the SQL for per-row generation before applying. Test an upgrade with several live rows including a null `ref`. No changes to the old deadline or verifier, no inferred historical activity. Delete the fields with the row.
- **Rejected:** A device registry needs a persistent identifier, extra cleanup and a rule for browsers with several simultaneous sign-ins. Exposing `ref` would violate ADR 0023.
- **Reversal cost:** medium
- **Important:** yes, stored format.
- **Chosen by:** agent (implementation of S1 and S3)

Classify the single web User-Agent on the server at the sign-in callback, in memory. Prefer specific families before shared tokens (Edge, Opera, Firefox, Chrome, Safari). Check iOS and Android before desktop signatures. Native `complete` supplies only a system family from the app platform, never the browser used for approval. Limit systems to Android, iOS, Windows, macOS, Linux and ChromeOS. Missing, repeated, ambiguous or unknown values yield the corresponding unknown field. Distinguish an unknown browser, native app and legacy unknown client. Keep these fields out of proofs, grants and authorization decisions. Do not copy raw input into attempts, errors, database records or logs. Keep the existing identity-only checks (`server/kaname_server/lib/src/esi/sso_route.dart:511-534`).

Record approximate use on successful authentication of a generated RPC and on successful authenticated SSO calls, including viewer checks, listing and revocation. Count use of the session, not mouse or keyboard activity. Never stamp the listed target, a callback's initiating session merely because EVE replied, a stale cookie or a failed login. Update only an existing live row by exact credential digest with its unblocked attached signer. Use a conditional update in a separate short transaction after the original locks are released, awaited within the request. Skip recent rows and never move time backwards. A failed sample must not convert an admitted write to failure or change auth outcomes. Use the same injected clock for issuance, admission, sampling, listing, pruning and callback calculations. Do not renew the cookie on use. Test delayed standing and nonpositive remaining time against the callback calculation in Context.

At the signer limit, evict the least recently used live session as defined in D6. Use the same activity field for the list and eviction. Choose the victim in PostgreSQL over all live rows for the signer, not a preliminary page ordered by ID.

### D2: Separate remote actions from ending the current session

- **Choice:** Add `POST /auth/esi/sessions`, `POST /auth/esi/revoke-session` and `POST /auth/esi/revoke-others` to the SSO dispatcher. The account comes exclusively from the live credential. Use the normal named-cookie or native bearer path (`server/kaname_server/lib/src/esi/sso_route.dart:1307-1329`), never the viewer or `session/end` exception. Reject mixed credentials and repeated authentication headers. No query, redirect, cookies in responses or new logging. Reuse the no-store JSON replies (`server/kaname_server/lib/src/esi/sso_route.dart:1406-1422`).
- **Rejected:** Calling `session/end` for a listed session would allow a stale page to end it after losing its own access. A separate generated RPC would split the session routes and require another transport for the same credentials.
- **Reversal cost:** medium
- **Important:** yes, client/server contract.
- **Chosen by:** agent

Accept only `{}` or `{"after":"<bucket>:<entryKey>"}` for listing and `{"entry":"<entryKey>"}` for single revocation. Validate the raw bodies before querying, including canonical UUID spelling and no duplicate keys. A cursor combines a nonnegative UTC minute number at the sampling boundary (or `unknown`) and a UUID. Bind both as query parameters, never as credentials. Return `200` with `status: ok`, `entries` and nullable `next`. Each entry carries `entry`, `current`, `client`, `system`, `characterName` and nullable `lastUsedAt` (UTC rounded down to the sampling interval). Include `expiresAt` in UTC only on the current entry. Use explicit enum tokens and unknown labels, not arbitrary supplied text. Never send account, character or row IDs, another session's reference, digest or credential. Reject malformed pages as a whole in `ConnectedSession`, including duplicate handles, wrong current marker, invalid data and nonadvancing cursors. Only the current set of displayed remote entries may initiate a single revocation.

Return `200` with `status: revoked` only for a committed remote deletion. Use `200` with `status: absent` for missing, expired, foreign, detached, blocked or self targets. `400` means malformed, `401` no valid actor, `409` named-cookie mismatch, `429` busy and `503` unavailable. Accept only exact acknowledgments. Preserve 401 and 409 even when the response body fails to decode, within the new operations. Do not generalize a refusal into a local sign-out.

### D3: Admit reads and revocations under the exact viewer

- **Choice:** For listing, read the actor and page in one repeatable-read transaction. Use one effective database timestamp for eligibility. End the transaction before responding, including on actor expiry. Put the actor first on the first page. Exclude it from the remaining query on every page. Sort other live attached, unblocked sessions by activity bucket descending, nulls last, then `entryKey` descending. Store bucketed activity, not a more precise timestamp. Continue strictly after the last tuple returned, even if its row disappeared. Include unknowns after the known tail and continue within unknowns by key alone. Read one extra row to establish `next`.
- **Rejected:** Offset pages lose entries after removal. Ordering by key alone hides recent activity. Listing from a cached roster could show a former member's sessions.
- **Reversal cost:** low
- **Important:** yes, account privacy and pagination.
- **Chosen by:** agent

For revocation use a read-committed transaction. Locate the actor from its digest, lock its account first, then lock the actor and candidate session in ascending row ID order, restricting both to that account. Acquire no character locks after that. Follow the lock ordering and exact recheck in `server/kaname_server/lib/src/esi/sso_sessions.dart:662-705` and `server/kaname_server/lib/src/esi/member_accounts.dart:249-264`. Recheck the actor even for an absent target. After any wait, require the same live actor, signer and account at the admission read. Confirm the distinct target is still attached, eligible and on that account. Delete by exact locked row and account, checking the result. If the actor expired, commit its expiry deletion and deny without touching the target. An expired target may be deleted as expired, never reported as a successful remote sign-out. List filtering alone is not an admission or an expiry acknowledgment for another session. Concurrent revocations serialize. An admitted operation can finish, but later admissions fail. No attempt to erase another device's local cookie or cancel work already admitted.

Sign-in must take `lockAccountMains` on every existing account after the character lock and before reading, evicting or inserting any session, not just for bootstrap-eligible signers (`server/kaname_server/lib/src/esi/sso_sessions.dart:592-596`). Otherwise the foreign key check on insert can wait for an account lock held by a revocation that is waiting for the evicted session.

### D4: Bind each refusal check and write reload to the viewer it can update

- **Choice:** In `AccountNotifier`, key the current refusal slot by origin and `SessionCredential` equality, as for the connected binding (`app/lib/esi_sso/logic/account.dart:217-232`). Compare that key before starting or joining the check and again before adopting its result. A new viewer object with the same credential must neither duplicate the check nor discard its answer. A different credential, even for the same character, gets a new slot. Clear only the completing slot by identity. Reset on target rebuild. Preserve target and unlink guards after every await.
- **Rejected:** A global queue waits for a stale request, while a future per refusal duplicates checks and can apply replies out of order.
- **Reversal cost:** low
- **Important:** yes, changes the stale-tab behaviour in S2.
- **Chosen by:** agent

When a tracked link or permission needs a reload and the tab has no session, run the web viewer check before consuming that reload. Route its result through the sign-in flow so a confirmed session or absence clears any unreachable state. A skipped or unavailable check is not confirmation. Keep the pending reload for the next eligible check. Do not restore an old attempt, replay a write or clear an intervening reload. Suppress stale notices by both original session and membership epoch. Retain the existing busy-state and recovery exclusions and the ordinary connected refresh for an already shown viewer (`app/lib/esi_sso/logic/account.dart:789-799,835-865`). The pending slot must be taken before a viewer update notifies listeners, because an idle account can itself trigger a retry (`app/lib/esi_sso/logic/sign_in.dart:289-298,655-671`).

### D5: Keep the session list in the connected account view

- **Choice:** Bind an auto-disposed, sealed-state notifier to connected Settings. Use a typed client on `ConnectedSession`, with the existing origin boundary and transport (`app/lib/esi_sso/data/connected_account.dart:223-241,796-823`). Watch server, origin and credential, membership epoch and read suspension. Invalidate the whole view on a binding change. Give row data a separate generation so a membership refresh cannot discard a submitted bulk result for the same credential (D7). Recheck the appropriate binding at dispatch and completion, including after viewer checks. Stop watching when offstage and refresh from the start on return to a retained Settings branch. A current entry invokes `AccountNotifier.signOut` with a final binding check, never remote revocation. Keep the no-access gate and the serverless frame in Context unchanged.
- **Rejected:** Storing pages on the global account object would retain private data after navigation and make sign-in wait on a nonessential read.
- **Reversal cost:** low
- **Important:** yes, limits private state visible to a later viewer.
- **Chosen by:** agent for state ownership, user for the following presentation.

**Where you're signed in.** Place this section immediately after EVE account in Settings. Use the same single-column layout on desktop and at 390 px, with phone controls at least 44 px high. The section has no place on a desktop without a server. Localize the words and approximate times. Use a semantic list, one action per row in reading order. Give each action a spoken name that includes the client, system and signer.

| State | What the pilot sees and can do | Focus and announcements |
|---|---|---|
| This session and others | Mark this browser or app first, in use now. In every state showing that row, convert the server deadline to the device's local time and show the day and abbreviated month. Omit the date if missing. Never calculate from the sign-in time or show dates for other rows. List each client on its system, the character that signed in and recent use. Explain that signing out there requires another sign-in and that sessions last at most 30 days. With no others, say so. | Do not move focus on first load. Announce list size and include the end date in the current row's spoken description. |
| Missing or matching details | Show each known part and name unknown details, including missing last use. When descriptions and signers match, explain before the list that computer names are not stored and suggest comparing last use. | Include last use in matching action names. Never suffix entries with identifiers, even on a tie. |
| Initial load | Leave Settings usable. A slow load announces itself once after one second. When the first read is busy or unavailable, including an unusable reply, say only “Kaname couldn't load this list.” Keep Try again and Sign out everywhere else available, in that order, even during a retry. A 404 explains that the server needs an update and points to the character menu for local sign-out, without either button. | Alert on a retryable failure without moving focus. A failed retry keeps focus on Try again. After success focus the heading unless the confirmation owns focus. |
| More entries | Show more appends rows. On failure retain previous rows and replace the button with Try again. | Keep focus on failure. On success announce the addition and focus the first new action. |
| Sign out another session | Start on press without confirmation. Only the chosen row waits, retaining its button in place. On acknowledgment remove the row and distinguish signed out from already ended. | Announce progress. On removal focus the next action, otherwise the previous one, otherwise the heading. Show a polite bottom-centre notice for 2.6 seconds without taking focus. |
| Refused or unconfirmed | A definitive refusal before the write says “Kaname couldn't sign this one out.” and offers Try again in that row. A lost or ambiguous reply says the session may still be active. Check again reads the list, never deletes. Keep each error until the pilot acts. | Alert in place. Retain button focus and, after checking, return to that entry if present or use the removal focus order. |
| Sign out here | Use the character menu's local sign-out, including its waiting and unconfirmed states. During an outstanding link or permission approval disable only the current action and explain the pending change. Membership suspension takes precedence. | Announce the reason when unavailable. On sign-out announce progress then focus the sign-in heading. |
| Session ended | Only after a previously shown session involuntarily ends, show “You've been signed out.” Then: “A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places.” Keep the return destination. No reason comes from the server. Use a signal distinct from `AccountNotice.signedOut`, which self-unlink also sets (`app/lib/esi_sso/logic/account.dart:537-538`). A new tab or app launch without a session gives the plain sign-in page. | Announce the loss before the destination heading, not on a fresh visit. |
| Browser session replaced | If Settings is showing the list when another tab replaces the credential, discard the list immediately, even for the same signer. Explain the replacement in a dismissible notice distinct from the existing post-login notice. | Announce once. Focus the section heading only if focus was in the old list. |

Keep row progress and errors keyed by entry, not by position. Fence each completion by its operation and view generation. Single actions can finish out of order. Remove only the confirmed key, discard obsolete replies and never reinsert a removed row from an older read. For Check again, compare refreshed rows by exact key. If a target is missing from a partial list, do not claim that it ended. Do not retain earlier account information to explain a replacement.

**Sign out everywhere else.** Show it after the last row or Show more when other sign-ins are listed, and beside Try again when the first page is busy or unavailable. Do not claim that other sign-ins exist. Never wait for a list retry to open the question or send the confirmed request. Hide the action during first load, on an unsupported server, when only this session remains or while awaiting the first check after an uncertain result. The same confirmation covers every character and unloaded page, keeps this session, allows signing back in and explains that sign-ins completed after server acceptance stay live. Use a focus-trapped dialog, or a bottom sheet with stacked actions on the phone. Start on Cancel. Read the heading and the three points in order. Escape cancels before confirmation and restores the opener, or the heading if the opener has gone.

| State | Behaviour and accessibility |
|---|---|
| Confirmed and waiting | Recheck eligibility and dispatch once in the confirmation handler, without waiting for row requests (D7). Focus the heading and announce progress. Disable dialog actions and ignore Escape. Back or navigating away closes the dialog without cancelling the request. If Settings stays visible after Back, focus the section heading and use D9. |
| Committed | Close, focus the section heading, clear superseded rows and reload from the start. Announce “Signed out everywhere else” even if everyone else had already left. If reloading fails, follow the 2.6-second notice with a separate alert, “Kaname couldn't load this list.” Keep the error with Try again and Sign out everywhere else. |
| New sessions on refresh | If the same actor's successful reload shows other sign-ins, use a dismissible success message instead. Identify a single new client and system or use plural wording for several. Explain that these sign-ins are newer, remain live and can be removed individually if unexpected. Keep both individual and bulk controls. |
| Definitely refused | Keep the dialog open. Announce an inline alert and focus Try again. Say “Kaname couldn't sign the others out.” With no list say only “Kaname couldn't sign you out everywhere else.” Never claim the other sessions are still live. Cancel restores the state, messages and focus where the pilot pressed the button. Try again is a new confirmed operation, not a background retry. If the dialog was disposed, follow D9 instead. |
| Unconfirmed | Close, announce “Kaname couldn't confirm this sign-out.” With current rows, add “The others may still be signed in.” and keep individual actions. Without rows, add “It may or may not have happened.” and keep the list error without repeating its announcement. Focus Check again. Do not offer Try again or another bulk press yet. |
| Check again | Read from the start without writing. On success remove both messages and focus the heading. On failure from either starting state, replace any stale list with the no-list uncertainty and list error. Announce only the load failure and keep focus on Check again. Restore Sign out everywhere else beside it as the next Tab stop. It reopens the question without waiting for a running check. A new confirmation can also end newer sign-ins. Cancel or refusal cannot resolve the earlier uncertainty. |

### D6: Keep recently used sessions at the signer limit

- **Choice:** On the ninth live sign-in for a character, end the session unused for longest. Order by approximate last use ascending, unknown first, then by ascending row ID so the oldest breaks a tie. Use activity committed at victim selection. Another character's sessions never compete.
- **Rejected:** Evicting strictly by creation order can end a browser used every day while preserving abandoned native sessions. Raising the cap only delays that failure.
- **Reversal cost:** low
- **Important:** yes, determines which sign-in the pilot loses.
- **Chosen by:** user

### D7: Revoke the other sessions in one transaction

- **Choice:** Accept only an empty JSON object at `revoke-others`. Take the same account lock as sign-in under D3, then lock the actor row and recheck its exact digest, session, signer, current membership and deadline. Deny an invalid actor before touching any other row. Delete all rows for that account except the actor by a single set-based statement, including any unusable remnants. Do not select or return a target list. Return `200` with only `status: revokedOthers` after commit, even for zero deletions. Never return counts or write a cookie.
- **Rejected:** A client loop misses unloaded sessions. Separate batch commits allow partial sign-out and can include a different set of sign-ins on retry. One transaction makes the partial-success screen unreachable.
- **Reversal cost:** medium
- **Important:** yes, binds the server contract and recovery semantics.
- **Chosen by:** agent for the atomic operation, user for confirmation, retaining the actor, the cutoff and preserving the result across a membership refresh. Ormy chose immediate dispatch and which outcome to show when a row action overlaps.

The server accepts the request under the account lock after confirming the actor. A sign-in that committed first ends, even if it finished after the pilot pressed the button but before the server obtained the lock. A sign-in issued afterward stays live, including an attempt already open at EVE. Do not cancel attempts or add an issuance fence. A client clock, timestamp or observed list is never the cutoff. The read-committed delete takes a fresh snapshot after any lock wait, not the snapshot that located the actor.

Require an exact, pre-write refusal such as the server's admission-limit `429 busy` for a definite failure. An ambiguous database commit, disconnect, unexpected response or client timeout is unconfirmed. Never replay this write on a timer, viewer change or network recovery. A 401 or 409 takes the viewer-check path, not a retry under a newly discovered session. On a confirmed replacement or loss, dispose the old dialog, row state and notices even if a request is still in flight. If a viewer check is inconclusive, do not claim a session ended. Invalidate older page requests when dispatching the operation. Only a new read started after a confirmed commit can identify newer sessions. A check after an unknown outcome is a current snapshot, not proof of what happened.

Confirm and start the request in the same turn after checking the exact binding and eligibility. No confirmed action waits in the app. A single deletion and a bulk deletion both lock the account before any session (`server/kaname_server/lib/src/esi/sso_sessions.dart:662-686`). If the single commits first, the bulk delete covers the remaining rows. If the bulk commits first, the single finds its target absent. Neither can target a later credential through an old entry key. Admission limits and timeouts still apply to each request.

The bulk operation takes over feedback for the row requests already running. Buffer their typed results only in the live row state. Do not remove rows, move focus, announce or show a late error or “already ended” during the bulk request. On committed or uncertain bulk outcomes discard the superseded row feedback. Only the bulk result speaks. An uncertain bulk result keeps the individual controls available, but cannot replay an earlier row request. If the bulk request is definitely refused, resume the original row actions: apply their own results by key, including Check again for a lost reply. Rows still pending settle normally. Never revive stale rows on return, after refresh or under a new generation.

A membership epoch change alone invalidates rows, cursors, row feedback and a question the pilot has not confirmed. It does not cancel a dispatched action. Refresh rows under the new epoch and report the result in either completion order. If a refresh began before the acknowledgment, do not treat it as the post-commit list. Respect read suspension and unlink recovery. A newly issued credential for the same character is a different binding.

### D8: Protect revocation from competing list reads

- **Choice:** Limit concurrent lists separately within the shared admission budget (Resource Bounds). Check global capacity synchronously after request validation but before taking a database session. Once the credential identifies an eligible account, reserve its list slot before reading a page. Use the same process-local ownership pattern as `server/kaname_server/lib/src/esi/member_roster_endpoint.dart:22-45,68-81`. Recheck eligibility in D3's snapshot. A refusal returns busy without waiting, writing activity or exposing rows. Release only reservations actually acquired, in `finally` on every exit. Revocation needs no list slot.
- **Rejected:** A single shared pool lets listing exhaust all revocation capacity. Equal fixed partitions waste capacity when many pilots need to sign out devices.
- **Reversal cost:** low
- **Important:** yes, affects availability of a security control.
- **Chosen by:** user for reserved capacity and one list per account, agent for the allocation.

### D9: Keep sign-out feedback without retaining a list

- **Choice:** Keep one in-memory operation state for the current origin and credential, separate from the visible list. Closing an unanswered question sends nothing. Confirmation dispatches immediately (D7). Track the request to completion even if Settings closes. Remember only whether a request is outstanding, the latest unreported result or undismissed refusal and, separately, whether an earlier uncertain result still needs a check or has failed one. No entry, signer, target, list, reply body, callback or copy of a token belongs in that state.
- **Rejected:** A view-only error can disappear on return. Persisting a command or automatically repeating it could end a later sign-in. A separate history flag is unnecessary when load failures and no-list refusals make no claim about earlier actions.
- **Reversal cost:** low
- **Important:** yes, controls repeat requests when the outcome is unknown.
- **Chosen by:** user for uncertain-result recovery and lifetime, Ormy for return behaviour, Back versus Escape, shorter refusal and load messages, and the limit on where the pilot learns of a refusal. The agent chose state ownership.

When Settings reopens, never restore the dialog or old rows. If the request has settled, read the first page once. Otherwise wait for settlement before starting that read. Ignore older reads. A result that needs a fresh page remains unreported if the pilot leaves again before the page arrives. Do not replay a write or an announcement. Navigation discards rows, not the result kind. A change of origin or credential, or closing the app, clears all feedback. Ineligible viewers see no private controls.

| Result without the original dialog | Section behaviour | Focus and announcements |
|---|---|---|
| Outstanding | Show only “Signing out everywhere else…” No list request, second press or dialog. | Announce progress once on entry. Do not move focus, including when the reply arrives. |
| Committed | After the read, show the 2.6-second success notice, the newer-sign-ins message or the success notice plus a separate load failure, as in D5. Consume the result once. | Announce the result once without moving focus. |
| Lost reply | Treat the returning read as a check. With other sessions, show the uncertainty once above the fresh rows with Check again. With only this session, show the ordinary list without a message. On failure discard stale rows and show both messages and both buttons. | Preserve focus. Report the uncertainty with the new list, never as proof that any row survived a particular write. |
| Refused | Immediately show “Kaname couldn't sign you out everywhere else. The server refused it, so it changed nothing.” above the loading list. This describes the latest request. It hides any earlier uncertain message but does not clear that uncertainty. A fresh page read below the refusal resolves it without another message. Keep Sign out everywhere else only in this message, even if there are no other rows. A failed read below offers only Try again. Cancel in a new question, a refresh or another visit leaves this notice in place. Only Dismiss or confirming a new press clears it for this binding. | Alert once. Dismiss returns focus to the heading and restores normal placement of actions. If earlier uncertainty is still unresolved, Dismiss restores its messages with Check again and Sign out everywhere else. |

Settings already scrolls to the top or an addressed section on return (`app/lib/settings/ui/settings_screen.dart:83-131`). Let that finish first. Only the first presentation of a waiting refusal then takes scroll and focus on its sign-out button, even over an addressed section. Later visits navigate normally. A refusal arriving on screen never moves scroll or focus. Ormy chose this priority. Cancel after another refused attempt from this notice restores the refusal, not a claim that the earlier request failed.

On a definitive 401 or 409, check the viewer. Discard feedback on confirmed loss or replacement. For the same viewer or an inconclusive check, end progress with the refusal state, not another write. The check cannot make an ineligible viewer eligible.

A failed returning read counts as a failed check even if the pilot had not pressed Check again. A new lost reply starts the cycle again. A fresh, current first page requested after an uncertain result clears the remembered uncertainty, not the one-time explanation above fresh rows. A confirmed success clears it too. Never let a late page clear a newer result. A 404 on an ordinary first load still gets the unsupported-server explanation, not a bulk action.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Lifetime | Fixed 30 days, old deadlines intact | Daily or sliding renewal | medium | yes | user |
| S2 | #74 | Fix both viewer races | Defer | low | yes | user |
| S3 | Client information | Family, system, signer, approximate use and current marker | Device identifiers or sign-in time alone | medium | yes | user |
| S4 | Scope | Three sequential PRs | One combined PR | low | yes | user |
| S5 | Session controls | Show this expiry, direct single sign-out, confirm all others | Confirm every action or none | medium | yes | user |
| D1 | Storage | Independent random key and coarse fields per session, shared activity for D6 | Device registry or reuse of reference | medium | yes | agent |
| D2 | Transport | Protected SSO list, single and bulk revocation | End-by-reference or separate RPC | medium | yes | agent |
| D3 | Admission | Snapshot per page, activity cursor, account before session locks, locked recheck | Cached roster, key-only order or reverse locks | low | yes | agent |
| D4 | Viewer | Origin and credential bound refusal slot and confirmed reload | Instance key, global queue or racing checks | low | yes | agent |
| D5 | Connected Settings | Scoped list, separate notices, three possible loss causes and local expiry day | Global cache, shared sign-out notice or UTC display | low | yes | agent for state, user for presentation |
| D6 | Eviction | Least recently used per signer, unknown first, oldest breaks ties | Oldest regardless of use or larger cap | low | yes | user |
| D7 | Everywhere else | Dispatch on confirmation, retain actor and later sign-ins, report across membership changes | Batch commits, waiting for rows or cancelling pending sign-ins | medium | yes | user for scope, Ormy for dispatch, agent for atomicity |
| D8 | Admission limits | Reserve revocation capacity and limit lists per account | Undifferentiated pool or fixed partitions | low | yes | user for policy, agent for allocation |
| D9 | Missing list and return | Confirm without rows, check before repeating, report on return, omit claims about prior actions | Require a list, forget on exit, replay or keep a history flag | low | yes | user for uncertainty, Ormy for return and wording, agent for ownership |

## Assumptions

- **A1:** Browser family tokens are hints, not reliable device identification. Not checked against every browser because headers vary and clients can forge them. Depends on it: D1's description only. Unknown is valid.
- **A2:** The app server and database keep synchronized UTC clocks in production. Not checked because each operator controls both clocks. Depends on it: cookie lifetime approximation in transit. Database admission always enforces the deadline.

## Carried constraints

- **C1:** A list entry is not a session reference or a credential and never works by itself. Kind: invariant. Destination: spec: specs/web-session/spec.md → Requirement: Remote session controls use the shown cookie session
- **C2:** Activity cannot extend a session. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Connected sessions have a fixed lifetime
- **C3:** Refusal checks compare origin and credential before and after the wait, not viewer object identity. An older check cannot clear its replacement's slot. Kind: invariant. Destination: doc comment: app/lib/esi_sso/logic/account.dart AccountNotifier.checkSession
- **C4:** Native restart persistence is still pending `native-sign-in-return`. Kind: deliberate gap. Destination: doc comment: app/lib/esi_sso/data/connected_account.dart ConnectedSession
- **C5:** The future account page must preserve the read suspension during ambiguous unlink. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: A pilot can sign out one session at a time
- **C6:** Any transaction that locks or deletes a session and also locks or references its account takes the account lock first. Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/esi/sso_sessions.dart SsoSessions.lockAccountMains
- **C7:** The bulk action is atomic, and checking a lost result must never issue another revocation. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Signing out everywhere else has one outcome
- **C8:** Bulk sign-out covers existing sessions at server acceptance, not later sign-ins or pending attempts. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: A pilot can sign out everywhere else
- **C9:** Sample activity in its own transaction after releasing admission locks. A failed sample never changes the authentication or write result. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Session descriptions protect device privacy
- **C10:** Take the pending reload before any viewer update notifies listeners. Restore it only if no newer reload replaced it. Kind: invariant. Destination: doc comment: app/lib/esi_sso/logic/sign_in.dart SignInNotifier._runPendingReload
- **C11:** An account's pending list cannot block revocation or admit a second page read. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: List traffic leaves room for sign-out
- **C12:** Refreshing membership must not lose a confirmed bulk action or its result for the same eligible credential. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Signing out everywhere else has one outcome
- **C13:** Until a fresh read or confirmed success, remember uncertainty across visits without retaining rows or replaying a write. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Signing out everywhere else has one outcome
- **C14:** Load failures and no-list refusals make no claim about earlier sign-outs, because the app keeps no history that could support one. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: The list stays usable while it loads

## Diagrams (FULL)

### T1. Components

```mermaid
flowchart LR
  Settings --> List[Sessions notifier]
  List --> Client[Connected session]
  List --> Account[Account notifier]
  Gate[Sign-in flow] --> Account
  Account --> Client
  Client --> Routes[Protected SSO routes]
  Routes --> Authority[Session authority]
  Authority --> DB[(Postgres)]
```

### T2. Device list

```mermaid
stateDiagram-v2
  [*] --> Hidden
  Hidden --> Loading: eligible view, no outstanding write
  Hidden --> Ending: return before the request settles
  Ending --> Hidden: leave after dispatch, track request
  Loading --> Ready: matching page
  Loading --> Failed: unavailable
  Ready --> Loading: page or refresh
  Ready --> Confirming: everywhere else
  Failed --> Confirming: everywhere else, unless unsupported
  Confirming --> Ready: cancel with list
  Confirming --> Failed: cancel without list
  Confirming --> Ending: recheck and dispatch on confirmation
  Ending --> Confirming: pre-write refusal with dialog
  Ending --> Refused: refusal after leaving dialog
  Hidden --> Refused: return with refusal
  Refused --> Confirming: new press
  Confirming --> Refused: cancel from refusal message
  Refused --> Hidden: leave, retain for same binding
  Refused --> Ready: dismiss with rows
  Refused --> Failed: dismiss after load error, no earlier uncertainty
  Refused --> CheckFailed: dismiss after load error with earlier uncertainty
  Refused --> Loading: dismiss during read
  Ending --> Ending: membership refresh under same credential
  Ending --> Loading: committed
  Ending --> Unconfirmed: unknown outcome
  Unconfirmed --> Ready: check returns current page
  Unconfirmed --> CheckFailed: check fails
  CheckFailed --> Ready: fresh page
  CheckFailed --> Confirming: new press
  Confirming --> CheckFailed: cancel with unresolved result
  CheckFailed --> Hidden: leave, remember failed check
  Unconfirmed --> Hidden: leave, remember uncertainty
  Loading --> CheckFailed: return read fails after uncertain result
  CheckFailed --> CheckFailed: check fails again
  CheckFailed --> Hidden: binding lost
  Ready --> Ready: individual result by key
  Confirming --> Hidden: binding lost
  Unconfirmed --> Hidden: binding lost
  Failed --> Loading: retry
  Ready --> Hidden: sign out here
  Loading --> Hidden: binding lost
  Ready --> Hidden: binding lost
  Failed --> Hidden: binding lost
  Ending --> Hidden: binding lost
```

### T3. Revocation and a concurrent request

```mermaid
sequenceDiagram
  participant A as Acting session
  participant S as Session authority
  participant P as Postgres
  participant B as Other session
  A->>S: Revoke entry under A
  S->>P: Lock account, then matching session rows
  S->>P: Recheck A and target, delete B if admitted
  P-->>S: Commit
  S-->>A: Confirm outcome without cookie
  B->>S: Next protected call
  S->>P: Check exact B
  P-->>S: Absent
  S-->>B: Deny and require viewer check
```

### T4. Client information and secrets

```mermaid
flowchart LR
  Browser[Browser request] --> Classify[Classify in memory]
  App[Native system family] --> Classify
  Classify --> Labels[Allowlisted labels only]
  Labels --> Row[(Session row)]
  Proof[Verified sign-in] --> Row
  Row --> Filter[Live account projection]
  Viewer[Acting credential] --> Filter
  Filter --> Page[Entry key, marker, signer, labels and approximate use]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Session, key, deadline and labels | Server session authority at sign-in | Until row removal | Sign-out, eviction, expiry, unlink or transfer. Membership transactions delete rows with detachment to avoid a visibility gap. | Postgres |
| Approximate activity | Session authority's conditional sampler | Same row | Later authenticated use, never renewed on list inspection of someone else | Postgres |
| Credential | Browser cookie store or native account runtime | Cookie deadline or app process at most | Existing sign-out, target and viewer checks | Server verifies digest |
| Shown viewer and refusal slot | Account notifier | One origin and credential, across same-session object reloads | Target rebuild, sign-out or credential change | Viewer reply |
| Session-ended explanation | Account notifier on web and native | From any check confirming loss of a shown session, including focus, refusal and reload | Clear on sign-in or server change. Never set on first check without a session, explicit sign-out, self-unlink or unlink recovery. | Confirmed transition from a shown viewer to none |
| Session-replaced notice | Sign-in notifier on web | Bound to the new reference only when the list was visible at replacement | Capture list visibility before discarding rows. Clear on dismissal or the next session change. | Confirmed change of browser credential |
| Tracked outcome and pending reload | Sign-in notifier | Until confirmed or target disposed | Consume before notifying, restore only if still pending | Server outcome and fresh viewer |
| Loaded entries, cursor and pending row actions | Sessions notifier | One visible eligible binding and membership epoch | Discard on epoch change, suspension, navigation away or viewer change | Server pages and confirmed outcomes |
| Bulk question | Sessions notifier | Visible view and eligible credential | Discard an unanswered question on leaving, membership change or replacement. Confirmation dispatches immediately. | Pilot confirmation |
| Bulk request and result kind | Credential-scoped bulk notifier | One operation generation for the current origin and credential, memory only | D9. Survives view disposal. Report once, retain refusal until action and uncertainty until resolved. Never transfer to another credential or replay. | Acknowledgment for the operation, fresh list for current sign-ins |
| Admission counters and active list accounts | SSO dispatcher | One admitted request | Release in `finally`, no persisted reservations | Process-local counters and account set |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Migration | Transaction fails | Roll back, resolve migration failure before serving the new build | After rollback | Operator |
| Login | No confirmed session or missing reply | Keep existing callback outcome and viewer recovery, no session replay | New proof only | Pilot |
| Activity | Old or unknown time | Next eligible request samples again, no authorization depends on it | Yes | Pilot sees last confirmed sample, not a claim of continuous presence |
| List | Error, stale or malformed page | Discard stale result, offer fresh read for current viewer | Yes | Pilot |
| Single revocation | Lock failure, dropped reply or app exit | No optimistic success. Check the list without resending the write. | Explicit retry on definite refusal, same entry only | Pilot |
| Everywhere else | Failure before commit rolls back the entire operation. A missing acknowledgment proves neither outcome. | D5 and D7 distinguish refusal, uncertainty and failure of the subsequent read. | No replay. A new confirmation can affect new sessions. | Pilot |
| Viewer | Unavailable or blocked by recovery | Keep pending reload. Existing focus, retry or idle check resumes. | Read only | Pilot via sign-in or Settings state |
| Client process | Memory lost | Web rechecks cookie. Native signs in again. No persistent page or action. | Fresh read | Pilot |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Session rows | S1 and signer cap in `specs/esi-sso/spec.md` | Evict the signer's least recently used session (D6), prune expired rows in batches of 128 (`server/kaname_server/lib/src/esi/sso_sessions.dart:850-865`) | Existing admission budgets | More signers grow storage and index build time, not one page |
| Labels and activity | Inspect at most 1 KiB of a single header. Persist fixed tokens. Sample once per five-minute UTC bucket per active row. | Unknown oversized input, skip unchanged bucket | 100 ms database statement budget for sampling | One conditional probe per eligible call, no sample queue or writes per poll within a bucket |
| Page | Six entries total plus one lookahead. Character name at most 128 UTF-16 units (`packages/kaname_esi_sso/lib/src/ccp_jwt.dart:198-203`). | Keyset continuation. Even six fully JSON-escaped names take at most 4,608 bytes. | Client 10 s and 8,192 reply bytes (`app/lib/esi_sso/data/connected_account.dart:788-833`) | 60 or 600 sessions take 10 or 100 page requests. No server-side snapshot cache. |
| Loaded rows | One page initially, then one per explicit Show more. Retain one row per distinct loaded key, not page copies. | No fixed total: the approved list must keep earlier rows and reach all entries. No prefetch. Discard when the view goes away. | One read at a time | At 10 or 100 requests, at most 60 or 600 rows. Memory grows only on user request. |
| Protected routes | Body 2,048 bytes, one client action per row, no queue. Per process: 16 operations total, at most 12 lists, so 4 slots remain reserved for single or bulk revocation. Revocation may use all free slots. One active list per authenticated account across its credentials. | Reject malformed input or return busy, release reservations under D8 | Body 10 s (`server/kaname_server/lib/src/esi/sso_route.dart:241-252`), DB lock 1 s and statement 5 s | Excess reads and writes fail fast, no automatic flood of retries |
| Everywhere else | One active bulk request per credential, at most one in-memory result and one uncertainty marker. Shared route budget. Account lock, single actor lock and one indexed account deletion. Constant-size request and reply, no target list in application memory. | No row cap that could skip sessions. On overload reject before work. Roll back the entire deletion on statement failure. | Same DB and client bounds as other protected routes | 60 or 600 rows require proportional database locks and writes, not more network calls. Both use a single transaction. |
| Refusal and reload | One current refusal slot, one pending reload. Superseded checks retain only their existing request until completion. | Share current work, ignore stale answers | Same client request bound | Same-session refusal bursts share one check. Distinct replacements each require their own check. |

## Flow & State Gaps (FULL)

- A page is a snapshot, not a subscription. An entry created or used more recently than an already passed cursor may appear only on refresh. Append by distinct key. A removed row never redirects an older action to its replacement. A stale page does not itself authorize anything.
- If A and B revoke each other, the transaction that admits first removes its target. The loser must recheck after waiting and cannot act after losing its session. If unlink wins, the list cannot expose the detached character in a new session. If the remote action wins it changes no membership.
- If the web cookie changes after submission, the server can only act as the credential in that request. Remote replies never write a cookie. A changed app binding discards the reply. A 401 or 409 checks the viewer before another action.
- Test #74 with A's refusal held, focus adopting B, B refused, A released, then a second B refusal before B completes. Also reverse completion order. Test a tracked write after focus confirmed no session, with replacement, absence, temporary failure, sign-out and unlink recovery. Use event barriers and a single injected clock, not elapsed-time assertions.
- Hold a refusal check, finish a same-credential viewer reload, then refuse a call captured under the old viewer object. Both callers share the check. Its confirmed answer still applies.
- Confirm the same loss through a focus check, a refusal check and a reload. Each gives the same explanation. Explicit sign-out, self-unlink, unlink recovery and a fresh visit give none. Test that the replacement notice outlives the discarded rows but not dismissal or another viewer change.
- Fail an activity update after an admitted call and verify the original result, session and previous activity. Drive an idle notification during a pending reload. Only one check runs, and its failure cannot overwrite a newer pending reload.
- Run a ninth sign-in against revocation of that character's oldest session in both orders. Use database barriers at lock acquisition to control admission. Release the holder once the other operation reaches the lock attempt. Both must settle without deadlock or lock timeout. Assert which sessions survive, not elapsed time.
- Test bulk revocation across multiple pages, characters, identical labels, old sessions with no reference and foreign accounts. Test the last target disappearing before commit, two sessions trying to keep only themselves, and a caller revoked or expired at the lock. A transaction failure after rows are selected must leave all of them intact. Drop a committed reply and verify that checking cannot delete a new session.
- Hold one list after admission and request another through an alt on that account. Assert busy without a second page read. Hold the full list allotment before database acquisition, admit both kinds of revocation, fill the remaining slots and prove overflow starts no database work. Release with success, failure and cancellation and check that later requests can proceed.
- Hold the bulk reply while a link settles and advances membership. Exercise both orders of the refresh and reply, and both confirmed and uncertain results. Verify fresh rows and exactly one outcome without a duplicate write. Repeat with a new credential for the same signer and verify the result is discarded instead.
- Hold a row reply during bulk confirmation. Verify immediate dispatch, none after cancellation or viewer replacement before confirmation, and no stale dialog after a response for an old binding. Use barriers for both account lock orders and both reply orders. Exercise success, definite refusal and lost reply independently on each operation. Only a definite bulk refusal restores the row outcome. Test failed read-only checks, stale pages and one or several newer sign-ins. Drive loading and notice timers with a fake clock.
- Hold the account's list slot, open Settings and confirm from the busy state. Verify one bulk request and a confirmed result while the list still fails. Repeat with an unavailable list, a pending retry and a 404 that offers no bulk action.
- Lose a reply with and without rows. Fail Check again, cancel a new confirmation, revisit Settings and fail the returning load. Verify both messages, tab order, focus, no duplicate announcements and no replay. Race a stale read with the next press. Test leaving before the reply, a successful fresh page, confirmed success, repeated uncertainty and replacement by a new credential.
- Hold a dispatched request across navigation. Return before and after each outcome. Assert no reads or second press while waiting, one fresh read after settlement on screen, one announcement and persistent refusal until action. Confirm that a failed first load or no-list refusal makes no claim about earlier single or bulk actions, even on a fresh visit.
- Hold issuance ahead of bulk admission, then reverse the order. The first new credential must be denied and the second must work. Start a third attempt before the request and complete it afterward. Verify it works, including when both operations use the same clock instant. Also cover different signing characters and the same character with a different credential.
- Test the current end day with a legacy deadline and a missing value. Inject local conversion for a UTC instant that falls on the previous local day and another on the following local day, independent of the test host. Other rows never expose an end date.
- A lost delete acknowledgment or restart cannot prove success or failure. Refresh, never replay against a name or device. A pending native sign-in still uses typed completion. Neither a session list nor its metadata grants EVE access.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Independent entry key and authenticated account check | Yes | A leaked end reference would work after sign-out | Replacement of ADR 0023's recovery contract |
| Account-wide transaction, no per-row bulk requests | Yes | More sign-ins may exist than the app has loaded. A stopped loop can leave a lost device authorized. | A reviewed change to the atomicity guarantee |
| Ordered locks and post-wait check | Yes | A caller can lose access while waiting behind unlink or revocation | Equivalent atomic admission proven in database tests |
| Coarse activity with nonblocking failure policy | Yes | Per-request durable writes contend with session removal, and raw identifying data cannot be taken back | Measured need for a different sampling cadence |
| Keyset pages and reserved revocation capacity | Yes | Many linked characters can exceed a bounded reply. List traffic must not crowd out sign-out. | A smaller hard account cap or measured saturation |
| Separate row generation from confirmed operation and uncertainty marker | Yes | A link can change membership during the wait. Closing Settings must not erase a lost result. | A future UI that prevents overlap and loss of feedback |
| Binding fence, single refusal slot and pending reload | Yes | An old completion can hide a new refusal or suppress viewer discovery (#74) | One synchronous owner of all session transitions |
| Push invalidation, device tracking, durable retry outbox | No | The server already decides each admission. A new tracking identity or replay facility would retain more private data. | A separate requirement for live presence or offline management |

## Risks / Trade-offs

- A longer-lived leaked credential lasts longer. Fixed expiry, exact revocation, same-origin cookies and unchanged native memory-only storage limit exposure. No promise of remote deletion from another browser's storage.
- A browser can look like another browser. Labels and coarse times are hints. Only the exact row controls the action.
- Reserved slots protect against list traffic, not other revocations. Before authentication, concurrent revocation requests can still occupy all 16 slots and make a pilot's request return busy.
- Reloading the browser tab discards in-memory feedback. Returning to Settings inside the app does not. After a reload, check the list before choosing to sign out again.
- Ormy accepted that refusal feedback appears only in Settings. A pilot who leaves before the answer and never returns, or closes the app first, will not learn of the refusal.
- Restarting a native app loses the in-memory credential but can leave a session on the server until it expires, the pilot revokes it or D6 evicts it. The list shows valid sessions, not proof that an app is still running. A recent browser can still lose a tie if all sessions were used in the same sampling interval.
- Generating keys and indexing existing rows takes a table lock. Exercise the generated upgrade on populated data before rollout. Roll back the application before removing additive fields. A rollback must not silently shorten issued deadlines.

## ADRs

- **In force, constraining this change:** 0005, 0006 as qualified by 0023, 0010, 0017, 0020, 0021, 0022 and 0023.
- **To record during apply:** no new or superseding ADR. The owner approved a dated follow-up note (2026-12-13) at the end of ADR 0023 pointing to `connected-sessions` for the lifetime, list and authenticated revocation of other sessions. Preserve the accepted decision, date and original consequences, including the historical deferral (`docs/adr/0023-identity-only-sign-in-and-web-session-cookie.md:20`). The change to character authority in ADR 0020 belongs to the next PR.

