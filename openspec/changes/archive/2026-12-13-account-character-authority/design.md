# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The Settings action crosses connected SSO, member accounts, scheduler, vault and desktop journal. |
| T2 State | Yes | A durable per-character revision changes alongside membership and permission writes. The move has distinct parked, reserved and active states. |
| T3 Concurrency | Yes | Callbacks, refreshes, moves and a second session can race unlink or revocation. |
| T4 Boundaries | Yes | New authenticated request shapes, a Postgres migration, EVE approval and the local loopback return. |
| T5 Volume | Yes | Work follows the number of characters and simultaneous attempts. Fetch one target, not its account's full history or a grant per row. |
| T6 Risk | Yes | A mistaken target can disclose private data, move an unrelated reader or resurrect revoked access. |

TIER: FULL

## Context

See the proposal for scope.

- The viewer stores one account, signing identity and session. The live query tests the transfer fence on that **signer** and can select account exclusion. It deletes expired sessions. See `server/kaname_server/lib/src/esi/sso_sessions.dart:18-25,402-443`. Checking that fence alone would miss a transfer of an alt.
- The current approval compares the signer to the expected character. Consent contributes its row ID to the grant fingerprint. Disabling consent deletes the opt-in, not the credential. See `server/kaname_server/lib/src/esi/server_sso_grants.dart:86-118,139-156,202-225`. Retirement already removes the encrypted credential and lease and advances the generation in a transaction (`server/kaname_server/lib/src/esi/server_esi_vault.dart:108-163`).
- Server Skills admits the signer through a whole-call gate. The generated path and principal already use the credential's character. Account, exclusion and ownership generation come separately from the caller (`server/kaname_server/lib/src/esi/sso_skills.dart:37-71,130-144`).
- The server's existing callback and completion routes distinguish a web result read from a native write proof (`server/kaname_server/lib/src/esi/sso_route.dart:883-949`). A `begin` shape can contain extra keys (`server/kaname_server/lib/src/esi/sso_route.dart:313-328`). An old server could silently ignore a new target field on that route.
- The reservation check uses a live viewer, owner's fingerprint, assignment, proof digest and ownership generation (`server/kaname_server/lib/src/esi/sso_handoff.dart:102-138`). The desktop creates a row with an empty owner on Take, but scoped authorization requires a nonempty owner before launching the browser (`app/lib/esi_sso/data/native_account.dart:203-219,317-345`). Local activation already rechecks the fingerprint, source and expiry after browser return (`app/lib/esi_sso/data/native_account.dart:254-281`).

- An EVE Skills result currently becomes two numbers, not stored history. Server projection: `server/kaname_server/lib/src/esi/sso_skills.dart:95-101`. Desktop projection: `app/lib/esi_sso/data/native_account.dart:486-495`. The app carries two numbers and an independent optional retry time, and replaces the result when a read completes (`app/lib/esi_sso/data/account_types.dart:75-82`, `app/lib/esi_sso/logic/account.dart:998-1037`). Neither a retry deadline nor a receipt timestamp identifies the last result the app received.
- Server receipts record metadata only; the log drops excess writes (`server/kaname_server/lib/src/esi/esi_call_log_store.dart:84-107`, `packages/kaname_esi_scheduler/lib/src/scheduler.dart:168-192`). Redis receives scheduler observations, not the response body (`server/kaname_server/lib/src/esi/redis_scheduler_state.dart:292-320`). Public affiliation observations come from an independent lookup (`server/kaname_server/lib/src/affiliation/affiliation_store.dart:94-116`).
- Server policy absence differs from a disabled module or a `never` rule (`packages/kaname_esi_sso/lib/src/scope_policy.dart:76-126`). The older consent operation requires an available policy (`server/kaname_server/lib/src/esi/server_sso_grants.dart:115-125`). Removal must instead use stored grant evidence and the authenticated target, without consulting the permit-to-read path.
- A blocked signer is excluded from session resolution (`server/kaname_server/lib/src/esi/sso_sessions.dart:142-144`). A *locally* blocked authorization is still a returnable completed reservation (`app/lib/esi_sso/data/native_account.dart:102-108,418-457`). The local return journal is written before the actual vault park. Do not equate an intent to stop with confirmation of stopping. When recovering a journal, read the vault and prove parking before reporting that this computer stopped.
- A verified server transfer detaches the target and sets `awaitingSignIn`. A link cannot claim that character until the ordinary sign-in step (`server/kaname_server/lib/src/esi/sso_sessions.dart:839-857`, `server/kaname_server/lib/src/esi/member_accounts.dart:91-112`). A stale link prompt cannot substitute for that step.
- Account writes already order the character, account and acting-session locks and preserve admitted work (`docs/adr/0020-character-ownership-and-account-data.md:27`). The desktop checks the actual vault after journaling Return (`app/lib/esi_sso/data/native_account.dart:418-455`), and the exclusive store wraps vault writes in a local transaction (`app/lib/esi_sso/data/device_store.dart:525-563`).

## Decisions

### D1: Keep the actor and target separate

- **Choice:** Keep `SsoViewer` as the exact session actor. Resolve an immutable target snapshot for one operation. Use that snapshot for the permission, holder and admission checks below.
- **Rejected:** Constructing a second viewer with the target in its identity field. Rechecking that viewer would confuse session and target revocation.
- **Reversal cost:** high, because callers across the grant, handoff and read paths depend on the distinction.
- **Important:** yes, binds future ESI work.
- **Chosen by:** agent. The owner chose account-wide authority.

Treat the target character number as a selector, never as proof. Join its identity to the live actor's account. Require the exact session, signer still linked and unblocked, and target still linked and eligible for the operation. Capture account ID, session ID, target identity, owner, ownership generation and authority revision. Do not query through the roster page, rely on main selection, take an account ID from the app or derive capability grants from an alt. Return a common refusal for an absent or foreign target. Keep the existing no-access gate and proof-based Return path for the signed-in character. No new roster or details appear behind that gate.

Add a nonnegative `authorityRevision` bigint to `SsoIdentityRow`, default zero. Apply a generated migration before serving requests. Increment in the same commit on changed membership, transfer, block state change, consent change, successful grant or removal, even when no credential remains to erase. An already-linked no-op and a main change do not alter it. The field survives detach and relink. Fail the write rather than wrap. Keep ownership generation exclusively for actual owner changes. Do not reuse the holder generation: it protects Return across grant changes and transfer. Compare holder phase and generation separately on approvals and move starts. Advance the same revision on each committed change of assignment phase, including release and join. Keep ordinary holder reconciliation tied to its durable epoch and proof, not a short-lived UI revision.

For writes, look up the candidate signer, then take the existing identity locks on the distinct signer and target in ascending character order. Lock affected accounts by ascending ID, then the exact session, then changed assignment and vault rows. Use the same order if both characters coincide. Re-read under lock; if an observed account changed, refuse rather than acquire another lock out of order. For a proof-bearing write check the target's own transfer fence and ownership generation, not the signer's. Recheck session validity by database UTC after waits, and proof expiry at final admission. A session expiry must commit deletion of that exact row before confirming denial. Roll back partial mutations if freshness fails during writes, then record any expiry separately before returning a definitive session denial. A failed commit is not evidence of success or sign-out. Do not hold a transaction while waiting for EVE.

### D2: Separate target requests from signer-only wire shapes

- **Choice:** Introduce distinct POST actions under `/auth/esi/` for the target flows. Decode sealed request variants, validate the exact fields and delegate to the same authority checks for the signer and an alt.
- **Rejected:** Adding an optional character to existing routes. A client on an older server could change the signer when it meant an alt.
- **Reversal cost:** high once clients ship.
- **Important:** yes, changes the client contract.
- **Chosen by:** agent.

| Action | Valid inputs in addition to the selected character | Reply |
|---|---|---|
| `character-access` | None | One character's display name, current revision, permission and policy state, reading assignment and permitted actions. No account identifier, owner, raw scopes, secret or proof. |
| `character-allow` | Revision, Skills, proof digest and native flag, plus the normal web return address on web | Bound attempt and authorization URL. Reuse the registered callback and completion route, never a caller-chosen callback. |
| `character-mismatch` | Web: attempt ID and proof. Local PKCE: verified alternate selector. Both require the original authenticated context in D11. | Current roster name or a generic mismatch, never a foreign name. |
| `character-remove` | Revision and Skills | Committed removal or a definite refusal. Stale views must reload before another decision. |
| `character-skills` | Revision | Typed count and total SP, reauthorization, denial, busy or scheduler refusal with its actual deadline, if known. |
| `character-move` | Discriminated prepare, start, reconcile, confirm, release or standalone join payload | Same move-specific generation, fingerprint, proof and epoch rules as D5. Only native bearer requests can operate the local journal. |

Use canonical positive decimal character IDs and unsigned revision strings in signed 64-bit range, including zero only for the revision. Reject duplicates, mixed operation flags, extra fields, invalid proof shapes, oversized input and redirects. A target-aware app never retries a request against a signer-only route. For existing signer-only operations resolve the signer through the same admission checks. Reject unexpected target fields on those operations. In particular disabling the old opt-in must not leave a usable grant or let a stale approval reactivate it. Preserve recovery of already-issued move journals.

Require the current cookie marker, exact origin and one matching session reference on web, or the exact native bearer. Check origin, verb, content type and body limits before work. Keep named-cookie mismatch distinct from ended session and target refusal. For stale observations on Allow, Remove or Read skills use a typed `staleTarget` refusal (403), not the changed-cookie response (409). Reload eligibility without retrying the action. Treat an unsupported route as unavailable, not a successful no-op. A malformed, truncated or lost mutation response has an unknown outcome. Reconcile from a fresh read, never automatically resend. Disclose no credential, proof, owner hash or grant in diagnostics, receipts, addresses or state intended for display.

### D3: Commit consent and authority together

- **Choice:** Record optional consent for the requested Skills permission on the attempt. Save it durably with a successful grant. Retire a server grant transactionally, independently of the EVE approval round trip.
- **Rejected:** Enabling consent before opening EVE or treating removal as a checkbox. Either can leave a credential usable after a cancellation or a required-policy removal.
- **Reversal cost:** medium.
- **Important:** yes, changes when access begins and ends.
- **Chosen by:** agent for the mechanism. The owner requires fresh proof and separate removal without calling EVE to revoke. Ormy confirmed removal while parking and consent-only removal.

Capture D1's snapshot, source session digest, attempt order, permitted scope set, policy fingerprint, requested consent, holder phase and generation and vault generation on begin. Request exactly `esi-skills.read_skills.v1` for the enabled Skills feature. No consent for anything else. A missing or forbidding policy, foreign assignment or unresolved move cannot start approval. Identity sign-in and linking request no scope. Do not store a reusable opt-in on a failed attempt.

Use the existing browser cookie binding, proof, single-use state, deadlines and callback. In a native app, approving access for the server still needs the initiating app proof, original bearer and typed completion code. Do not accept an attempt of another kind or a different session belonging to the same account. Verify JWT claims, exact target and scope set before using a proof. Under D1's locks recheck the full snapshot, policy and D1's target fence. A fresh and otherwise valid proof of another owner for that same target follows the transfer path, never activation. An approval for a different character cannot affect either identity. On success save any required opt-in first within the transaction, derive the final grant fingerprint from its persisted row, activate the vault and write the holder, then advance the revision. Roll back all four on failure. Never issue or replace a connected session on this path.

On server removal, including for a blocked but still linked server-controlled target, lock and compare the selected target and observed permission before any deletion. Delete the opt-in and clear `vaultGeneration`, `grantFingerprint` and `requestedScopes` on the holder. Keep its phase, generation, proof digest, closure fields and `takeOwnershipGeneration`. Park and erase the matching server credential and lease with one vault generation advance. If the vault is already parked, do not advance it twice. Advance D1's revision in the same commit. Do not offer Move without a usable server grant. Preserve assignment history, generation and proof needed for reconciliation or Return. This path does not require the policy still to allow new grants. Order a competing move's initial transition against removal under the target lock. If the move already took control, do not erase its proof or speculate about the destination. While `toDevice` is parking, Remove still retires any server grant and opt-in. The original computer can continue that same move. In `deviceReserved` there is no server credential to erase. Reject stale writes. Do not wait for an open EVE tab. No earlier callback, opt-in, credential lease or refresh can undo the committed removal.

The current parking path asserts a non-null `vaultGeneration` and expects the parked generation to be one higher (`server/kaname_server/lib/src/esi/sso_handoff.dart:267-285`). Replace that assertion. A matching `toDevice` with a cleared grant reference is resumable only when the server vault proves it is parked, with no credential or lease. Under the identity lock, recheck the same phase, assignment generation, proof digest, ownership and parked row before reserving. Without that evidence leave it pending. No new activation can occur in `toDevice`. If the ordinary park and removal cross, the vault lock and generation comparison let only one retire the grant. An in-flight move must still drain admitted work before reservation. If a simultaneous removal invalidates an observed snapshot, reload it under the same proof rather than starting a second move.

### D4: Admit the selected character, attribute the call once

- **Choice:** Use the target's whole-call gate. At admission read signer, account exclusion, target and grant together, then carry immutable values into `readScheduledSkills`.
- **Rejected:** Looking the character up again when a scheduled call finishes. Membership may have changed before a receipt arrives.
- **Reversal cost:** high because historical receipts cannot recover the missing attribution.
- **Important:** yes, binds future reads and data visibility.
- **Chosen by:** agent for the admission mechanism, user for target attribution.

Resolve the live actor before taking the gate. Inside it, verify D1 and the current policy, assignment, opt-in fingerprint, exact scopes and active vault generation in one short consistent database snapshot. Commit before calling EVE. Refusal admits nothing. Use the target for path, credential, rate budget and ownership generation, never a grant borrowed from the signer. Use the account ID and exclusion from that same admission for the principal. Neither a late response nor a sealed release window may change attribution. Preserve existing receipts, membership exclusions, private-history filters, aggregate threshold, retention and sealed totals.

A successful removal must not queue behind a read's network call. Serialize retirement through the database locks in D3, not the dispatch gate's no-wait refusal. A read admitted first can finish with its captured receipt. The original computer uses its own scheduler only for its own local grant. In connected details require a fresh live actor and eligible target check for local reads, with the original proof and generation matching the reservation. Standalone operation remains independent. Never fall back to local ESI on server failure. A retired generation cannot yield another bearer or commit a delayed refresh. Recheck refresh owner conflict against the actual target, pinned ownership generation and vault authorization before transfer. A later owner or newer grant is never overwritten. After a definitive invalid grant show reauthorization only for that target. A temporary EVE failure is not a revoked permission.

### D5: Move an alt using the original computer's proof

- **Choice:** Give the desktop an immutable remote for one origin, credential and selected character. Address the local journal by that character, not the last selection. Reuse its proof for the complete move. Ask EVE once for local Skills and verify the owner against the reservation.
- **Rejected:** A second identity-only login before approval. The signed target and the server's fingerprint already establish whose permission EVE returned. A typed server completion code cannot complete a native PKCE callback.
- **Reversal cost:** high, because a journal may outlive both upgrades and sessions.
- **Important:** yes, binds interrupted moves and changes what the pilot sees.
- **Chosen by:** agent for the mechanism. Ormy confirmed one scoped local approval and typed completion only when authorizing the server from a native app.

Changing the native registration currently checks only the selected character (`app/lib/esi_sso/data/native_account.dart:122-135`). Under exclusive local ownership reject a different registration while any character using the current registration is outside `identified` and `returned`, even if it is not selected. Use an existence check rather than materializing all rows. Keep the existing registration and recovery journal on refusal.

Use a bound remote for every step, including prepare, initial send, reconcile, confirmation, release and standalone join. Keep the existing proof shape and positive generation checks. For an eligible target, a current session can recover a saved move even when it signed in through a different character. Do not recover against a different origin, a different selected target or a missing key. Never send new target-aware requests through the old unbound Take fallback.

1. On explicit confirmation, check registration and local storage before disturbing the source. Prepare under D1 for the target and observed grant. Persist the original proof and epoch before sending start. Use the existing source epoch, closure cooldown and previous-row restoration. Send the observed revision on prepare and start. Do not accept an obsolete prepare after the grant changed. Persist no secret beyond the existing keyring proof. Keep the saved epoch for recovery, not for admitting another start. A fresh request that did not start can be closed only under the existing rules. Reconciliation may close an unused epoch, resume the matching accepted intent or recover a reservation. It cannot initiate a new move. A lost reply says nothing about whether the server stopped.
2. Pause target admission before transitioning the matching source to `toDevice`. Persist the proof digest, assignment and ownership generation before parking. Drain already admitted work. An unresolved intent blocks server dispatch after restart. Inspect and park only the recorded vault generation. Before writing `deviceReserved`, lock again, recheck the actor and target and require the original proof, ownership generation and observed assignment. If eligibility has changed, return pending rather than give a new owner the fingerprint or claim the server did not accept the move. Resume admission in memory on all exits. The stored phase still prevents a second reader.
3. Persist the server reservation and fingerprint before calling EVE. Use the local registration's existing PKCE listener (`app/lib/esi_sso/data/native_pkce.dart:34-84`). Capture a fresh membership and assignment revision before the approval and pass that revision at confirmation. For a first scoped approval on an owner-empty reservation, request only the enabled local Skills class with the explicit pending consent for that target. Do not store a fabricated owner or expose the server's owner claim. Verify every returned claim including the target, exact scopes and the digest of the target number and verified owner. A mismatch fails locally, not as proof for a server transfer. Recheck a saved owner if present. For a returning local authorization reject a changed reservation, registration, consent revision or selected target.
4. Confirm the original assignment immediately before local activation. With the initiating session still live and the same uninterrupted target membership, verify the proof digest, assignment generation, owner fingerprint and **take ownership generation** together. Confirmation is the server admission point. Once it returns, check the unchanged local context and deadline without another network wait. Write the verified owner, consent, encrypted grant and active local row in one SQLite transaction. Reject a changed vault generation. Never read a local grant without the matching live journal. Keep the proof on any interrupted commit. An already authorized local reader does not depend on a perpetual connected session.
5. For local removal, keep the assignment and proof. Disable local consent and retire the actual encrypted credential and lease together, fencing refresh and an older authorization. For Return, persist the intent before parking the real vault, including after a prior interrupted write. Submit only the matching target, proof and generation to the original server. Lock and recheck D1 before recording release. An exact release retry may acknowledge an already recorded release but cannot park another grant. Preserve ordinary Return of a saved reservation under a later owner. A prior owner hash returning does not make an old reservation eligible for activation. A standalone join also requires matching owner and no prior assignment. Neither path activates server reading. Ask separately for fresh server approval. A native app uses the server's typed code for this step.

**Server consent at handover (Ormy).** Today parking erases the credential and lease (`packages/kaname_esi_vault/lib/src/vault.dart:145-186`) but the reservation writes only assignment fields (`server/kaname_server/lib/src/esi/sso_handoff.dart:286-311,505-532`). The opt-in is a separate row keyed by identity and class (`server/kaname_server/lib/src/esi/server_sso_grants.dart:139-178`). It is not a recovery proof. Release uses the generation and proof digest, not that opt-in (`server/kaname_server/lib/src/esi/sso_handoff.dart:326-360`). Local access uses a separate revision (`app/lib/esi_sso/data/native_account.dart:502-512`).

In the transaction confirming `toDevice` → `deviceReserved`, under D1, delete the character's server Skills opt-in and advance the revision with the successful assignment change. A failed compare or failed deletion commits neither. Verify an already confirmed retry, never delete again on a late retry after Return. Forbid independent opt-in writes while the computer controls the character, including from legacy clients. Keep the parked row and all assignment and recovery evidence. While parking is unfinished, apply D3 instead. Confirmed handovers have no remaining server permission to manage. No second button, no remote deletion choice. Return requires fresh approval and records applicable consent again only on success.

During the schema upgrade, with old writers stopped, delete only server Skills opt-ins whose identity joins by character to a current `deviceReserved` assignment. Match the opt-in by identity, not a character-shaped account number (`server/kaname_server/lib/src/esi/sso_opt_in_row.spy.yaml:1-12`, `server/kaname_server/lib/src/esi/sso_identity_row.spy.yaml:1-12`, `server/kaname_server/lib/src/esi/sso_holder_row.spy.yaml:1-12`). Advance the new revision once for each affected identity in the same migration. Leave rows without an assignment and `serverHeld`, `serverReserved` and `toDevice` untouched. Do not change any proof, journal, vault row or generation. Running the cleanup again finds nothing. A rollback must not reconstruct consent. Require fresh approval instead.

### D6: Keep outcomes bound to the operation, not the visible row

- **Choice:** Keep the existing signed-in account state as the sole writer of the session. Introduce a character detail controller in `logic/`. Bind a short-lived request to the current origin, credential, membership epoch, selected target and operation sequence. Use typed failures at the `data/` boundary. The owner of pending browser attempts outlives the detail sheet.
- **Rejected:** A global selected character on the connected session. Changing rows while an EVE tab is open would send a late result to the wrong character.
- **Reversal cost:** medium.
- **Important:** yes, protects private state and supplies the next account page.
- **Chosen by:** agent.

Open details on demand for one roster row. Replace signer-only connected permission and read controls rather than maintaining a second grant path. Keep connected sign-in, session management, unrelated Settings and standalone operation intact. Apply D5’s registration guard across characters. Opening a sheet never changes the signed-in identity. Route status through the existing account checks; avoid a second writer of sign-in state. Treat a definite ended session, a changed cookie, a denied target and an unavailable viewer as distinct outcomes. On an uncertain viewer check keep the last known session but do not grant new authority.

A different origin or credential invalidates all private detail, in-flight presentation and text, even when the new session signed in through the same character. A membership change or newer target read invalidates stale detail results. Never drop reconciliation of a potentially committed write just because the initiating sheet closed. On settlement recheck the browser session, refresh the affected target if still open and reload roster and history if membership may have changed. A transfer of an alt must not sign out an unaffected actor. Never show a success for that alt under a different target or credential. Distinguish cancellation before sending from closing an already-open web approval. Block another pending link or permission in the same app while awaiting the outcome; other sessions remain subject to the server checks. No unbounded per-character result map or automatic resubmission.

### D7: Show control, not a guess about a remote computer

- **Choice:** A confirmed handover seen from anywhere except the original computer says “Another computer”. It identifies neither the computer nor the permissions it holds. Only the original computer's journal or the server's unfinished parking operation can establish that a move is incomplete. A lost Return reply cannot establish which side is reading now.
- **Rejected:** Sending a new activation acknowledgement. It would still go stale when a computer went offline, removed Skills or returned the assignment.
- **Reversal cost:** medium.
- **Important:** yes, changes what a pilot sees.
- **Chosen by:** agent (Ormy). The screens may state only what the server or the original computer knows.

| Evidence | What the app can say |
|---|---|
| Matching local proof and journal with a confirmed assignment | Show local permissions and the actual local step. The original computer can finish an interrupted move or give control back. |
| The server is still parking the source | The move is unfinished. The server cannot claim the computer started. A remaining server grant or opt-in can still be removed without cancelling the move. |
| Confirmed assignment on a different device, or no matching local proof | “Another computer”. Do not name it, claim activity, display a remote permission as allowed or denied, or offer remote changes. |
| Move request lost before confirmed parking | The outcome is unknown. Reconcile from the original computer, without asserting that reading stopped. |
| Return acknowledgement lost after a local park | The local reader stopped. Check the original release, without claiming that the server is inactive. |
| Confirmed release with no new server grant in a fresh read | The server needs fresh approval. A later check may already show a different state. |

### D8: Show the last successful read only in its original context

- **Choice:** Store at most one successful result for the current details in memory. Associate the count and total SP with the time the app accepted the reply, origin, exact session, selected character, authority revision and reading source. Retain the numbers during a retry and after a temporary failure for that same authority. Display the success time, never the retry time, as the last good read.
- **Rejected:** Reading the call log for a timestamp. A diagnostic entry contains no result, can be missing and need not correspond to this app's read. A persistent result cache would create new private storage.
- **Reversal cost:** low.
- **Important:** yes, changes the data and time shown after a failed retry.
- **Chosen by:** agent (Ormy chose the in-memory lifetime and clearing rules).

Use the injected app clock for both the success timestamp and its relative display. Only a current successful reply advances the timestamp. A temporary refusal may carry a separate deadline. Disable a repeat until that deadline only when supplied, without automatic retry. With no successful result, omit both the numbers and the date. Never claim that another app or session has never read the character.

Invalidate pending reads on removal, authority loss, transfer, detachment, a different assignment, sign-out or replacement of the origin, session or target. A reply received after invalidation cannot repopulate the result. An uncertain or stale permission view cannot display cached private data as current. On a confirmed removal discard the in-memory result, not call receipts or independent public affiliation records. No new history, response-body storage or persistence across app restarts. A different app can act only on revocation it has learned about; there is no remote wipe of an offline app.

### D9: Separate local retirement, Return and server-policy checks

- **Choice:** Resolve local retirement from the original computer's own journal and credential. A blocked server target does not prevent local retirement and does not become eligible for release. For server access check the grant and consent separately against the authenticated actor’s removal authority, not the current policy’s grant or read predicate.
- **Rejected:** Treating local retirement as a handoff, or treating a missing policy as proof that no grant is stored. Both can misstate who still controls access.
- **Reversal cost:** medium.
- **Important:** yes, determines which actions are available when reading is prohibited.
- **Chosen by:** agent (Ormy).

A blocked server identity and a locally blocked grant are distinct. With a blocked server target, the original computer may stop locally and erase the grant and consent. Keep the saved assignment, server origin, generation and proof. Do not submit a release as a different signer to bypass the block. When the target becomes eligible, preserve ordinary proof-based Return even if a local owner mismatch still prevents reading. An unfinished Take is not a completed reservation. A browser, phone or other computer cannot erase a local credential or return it. No status report to the server is added.

When a policy is absent or invalid, distinguish it from a valid policy that disables the module or never requests Skills. Neither allows new server grants, renewals or reads. If there is a saved permission and the viewer is authorized to remove it, offer removal in either case. A saved server grant requires a server vault row that is active or dead awaiting renewed approval and matches the current holder’s `vaultGeneration`. A parked row, leftover fingerprint or scope list, or an assignment alone is not proof of a saved grant. This matters after transfer and Return (`server/kaname_server/lib/src/esi/sso_sessions.dart:833-898`, `server/kaname_server/lib/src/esi/sso_handoff.dart:338-356,513-518`). Distinguish an owner-matching opt-in without such a grant. Allow the pilot to clear that consent through Remove or unlink without suggesting Skills was ever approved. A successful move must not present old server metadata as local consent. Consent alone proves neither that EVE once approved access nor that it never did. Say the server has no current EVE approval for reading. If eligible, offer Allow as well as removal. With no applicable policy or a blocked target, offer only removal. An inaccessible or inconsistent vault is not evidence of absence. Refuse an unsafe write and require a fresh read. Do not apply a server's missing scope policy to local grants.

### D10: Bind the unlink choice to the confirmed character

- **Choice:** Replace the single-argument unlink call with a distinct generated RPC that requires the target, snapshot and explicit permission choice. Order local deletion before detachment on the original computer.
- **Rejected:** Two independent server calls to revoke and then unlink. A crash could apply only one of them.
- **Reversal cost:** high.
- **Important:** yes, binds clients and data loss handling.
- **Chosen by:** agent for the protocol; Ormy chose the initial selection, unresolved-move and uncertain-result rules.

Remove the old write from supporting servers. Old clients can classify the missing RPC as ambiguous and end their session even though no write ran (`app/lib/esi_sso/data/member_account_client.dart:106-113`, `app/lib/esi_sso/logic/account.dart:534-559`). Upgrade the server and app together. Do not retain a second unlink entry point. The existing RPC takes only a character number (`server/kaname_server/lib/src/esi/member_account_endpoint.dart:25-27`). The app writes a browser recovery marker before it sends and treats an ambiguous response as unsettled (`app/lib/esi_sso/logic/account.dart:492-510,517-539`, `app/lib/esi_sso/data/member_account_client.dart:85-99`). Use a distinct endpoint and migrate generated clients, action owners, admission allowlists and tests. An old server that lacks character access returns the exact unsupported-route response (`server/kaname_server/lib/src/esi/sso_route.dart:276-285`). Only after this preflight, a live account check and a separate explicit keep-only confirmation may the app call the old unlink contract on that server. Keep the earlier operation only as an explicit older-server call in the client data layer, with the same captured credential and recovery marker. Do not retain it in the new server or generated interface. A generic network or API failure is not protocol detection. Never fall back after dispatch. Do not send new parameters to an old endpoint that could ignore them. Do not keep a second server unlink path with weaker checks.

For a supporting server read fresh access, assignment and eligibility before confirmation. Disable confirmation without a usable snapshot. Pass `unlinkCharacter(characterId, revision, assignmentGeneration, phase, removePermissions)` with an explicit boolean, never a server default. Compare both presence and value of assignment fields. No raw proof or account ID travels on this path. A confirmed assignment to a different computer suppresses the choice and explains why: by D5 there is no server permission left to delete. During server parking do not claim a computer has control or a local grant. If the original computer has an unresolved Take, stop or release, warn that permissions may stay and suppress the choice regardless of where the server last recorded control. Permit unlink with the checked snapshot and explicit false. If Take is unresolved, warn that the server might still have access. If the local stop is unproven, warn that the computer may keep reading. If parking is proven but release uncertain, say the computer has stopped and the server might already hold new access. Do not retry or discard the journal. After unlink, reconciliation needs a fresh eligible session for that character on the original server. If control changed after preflight, refuse and require another check. When this computer controls the assignment, explain that it stays in control. Advise giving it back first while eligible. If a move is unresolved, do not claim the server can erase a device grant. Where the server knows it is parking and the original computer’s uncertain-move exception does not apply, offer to erase remaining server access only. A true choice still erases the credential or opt-in in `toDevice`, without releasing the assignment. Undo in the following change always passes false. An eligible direct move between accounts does not call unlink: update the link and revision, retire the former account and sessions and preserve the character's own access. Keep the existing sole-character and no-durable-product-data tests (`docs/adr/0020-character-ownership-and-account-data.md:29`).

Use D1's locks and recheck the main, exact session, membership and confirmed state before writing. A stale snapshot requires another confirmation. Before a local write compare the observed registration, journal proof, grant revision and assignment, and serialize against local moves, approval and renewal until the unlink settles. For server-controlled access and a true choice, use D3 retirement inside this same transaction. On either choice detach, advance the membership revision and end the detached character's sessions together. Never change the assignment proof. Do not reset the revision when the character signs in elsewhere. Existing unlink recovery also invalidates the target view, pending activation and result. Require confirmation of the original session's termination and a later viewer check before restoring private data. Never replay a possibly committed unlink. Describe only what this request would have done if committed. Another session may unlink or relink before a later roster read, so membership cannot prove what happened. If the cookie changed, show no removal message, character data or alert from the prior account. Keep the replacement session once the exact old session has ended and a subsequent viewer check confirms the replacement (`openspec/specs/member-accounts/spec.md:245-269`). Keep no operation receipt.

A local vault and the server cannot commit atomically. When the original computer has saved access and the pilot selects removal, first stop and remove locally, preserving proof. Do not send unlink if that cannot be confirmed. Say this request did not go out, not that the character must still be linked. If local retirement succeeds but the server refuses or the app stops before sending, local access stays removed and the membership can remain. Report the two facts separately and refresh details. Do not assume the assignment or membership is unchanged. On uncertainty recover membership before showing it again. Never reinstall the erased credential. Send the server only a keep-assignment choice for the matching device reservation. The server cannot attest to a local deletion. A browser or another device cannot request local removal. A local block does not remove the choice while local consent or a credential remains. A server block never permits a release.

### D11: Resolve a wrong approval only for the original account

- **Choice:** Give the initiating app a typed mismatch. Resolve a name only against the authenticated current membership. Keep proof-only results generic.
- **Rejected:** Returning the EVE name on the callback. Another tab or a holder of just the attempt proof could learn a non-member’s name.
- **Reversal cost:** medium.
- **Important:** yes, controls disclosure.
- **Chosen by:** agent for the mechanism; the owner chose the naming rule. Ormy chose an unnamed callback directing the pilot back to Kaname, with character-specific guidance only in the initiating app.

The held web outcome can serialize a name and a proof alone can retrieve an outcome (`server/kaname_server/lib/src/esi/sso_held_outcomes.dart:49-72,159-169`). For a mismatched approval do not put the approved character number or name into that public result, the closing page, a notification or a URL. For a wrong character hold only its verified selector and the initiating session binding privately alongside the bounded result. Distinguish wrong character from missing scope only after signature and claim checks. Hold a missing permission as its own outcome, not as a failed sign-in. If both apply, report the wrong character. For web approval without a code, the wrong-character callback says “You approved as another character, so go back to Kaname and try again there.” followed by “You can close this tab.” Use this for server approval after a Return too. In the initiating app only, tell the pilot to choose Switch character on EVE’s page and retry as the requested character. Do not run transfer or record consent on a mismatched character.

Use a new authenticated `character-mismatch` read. Web supplies the original attempt ID and proof, in addition to the current named cookie. Require a live match to the held source session and the starting target and check that the approved character is linked to that same account. Read its current roster name, not the name in the token. Check both identities in one snapshot. For a native server completion use the verified character from the code-bound attempt and perform that same lookup in the completion reply.

For native server approval, a verified wrong character or missing permission discards the CCP grant at the callback, before returning a code. Keep only a refusal outcome, the verified selector needed for a mismatch, the original binding and single-use completion checks until completion or expiry. Do not follow the early rejection that would leave the native app waiting for a code (`server/kaname_server/lib/src/esi/sso_route.dart:498-508,887-908`). Above the usual code, show the unnamed outcome Ormy chose:

- Wrong character: “You approved as another character. Enter this code in Kaname, then try again there.”
- Missing Skills: “EVE didn't give Kaname the Skills permission. Enter this code in Kaname, then try again there.”

On these two refusal pages only, follow the outcome with “Do not share it with anyone or enter it anywhere else.” Keep the ordinary code page’s warning unchanged. After a confirmed Return, the app keeps the specific reason and any character-selection hint, then says “No approval was saved. This computer has already given control back to your Kaname server.” Never say “Nothing changed.” Retry starts only a fresh approval. Close reloads the current details. Ormy specified this wording.

Submitting the code with the original proof and bearer consumes the attempt under the usual expiry, session and membership checks. Return the typed refusal and offer a fresh attempt. There is no credential to install, and a refusal cannot enter the grant, consent, transfer, membership or control write paths. If the session or membership no longer qualifies, do not reveal an approved name. The web callback without a code for missing Skills says “EVE didn't give Kaname the Skills permission. Nothing was saved.” then “You can close this tab.” Both flows report the wrong character first if both checks fail.

A local PKCE target mismatch uses its verified character to request the same authenticated membership lookup for the original eligible session and target, with no EVE token or owner sent. Use a distinct payload for that native lookup. It can return only information already visible on the caller's own roster. Never echo a missing or foreign number. Recheck origin, credential and membership epoch before displaying the result. Unavailable, expired or unconfirmed membership means “another character”. A replacement session sees no notice. Ormy chose an unnamed callback sentence directing the pilot back to Kaname. The usual successful grant page can still name its matching target.

### D12: Open details from the existing roster

- **Choice:** Use the approved Settings details, shared permission sheet and move steps. Use a name and action for the reader, not an instant toggle.
- **Rejected:** A switch. Moving can stop midway and requires a separate EVE approval.
- **Reversal cost:** medium.
- **Important:** yes, changes what the pilot sees.
- **Chosen by:** user (item 389, 2026-12-13).

- Details is available on every roster row. Keep main, signing character, affiliation, Make main and Unlink rules. Show the selected character beside the page on wide windows and over it on narrow ones. Start focus at its name. Return to the initiating button or page heading. Do not show earlier permissions while loading, on a failed read or against an old server. Offer Try again only for a recoverable read. Show the actual server address, never an invented organization name, machine name or numeric identity.
- Label the one permission Skills. Distinguish not allowed, required, active, needs approval again, unavailable rules, rules that disable Skills and a historical owner block. Never infer current ownership from a block. Present Allow, Allow again, Remove and Read skills only where the state permits. No automatic Skills request. Show a temporary failure with an actual wait when known. With no current result use “No skills loaded right now.”
- Name the target and requested access and explain Switch character before the EVE press. Use the existing new-tab flow, including its fallback link. Closing the web wait does not cancel a later server callback. A native server approval focuses the code field, selects a rejected code for correction and never replaces an approval with a different session. The local browser return has no code. Distinguish a wrong character, missing Skills, cancellation, timeout, unavailability, signed-out actor, lost target, verified transfer and uncertainty. A transfer requires ordinary sign-in by the new owner before another link. Never offer an immediate link as a remedy.
- An unconfirmed write first checks current state. Only say that details reloaded after a successful read. On a second failure offer Check again, not a second write. After control has returned to the server, an unsuccessful approval does not mean “Nothing changed”. The pilot can finish later. A definite refusal of removal does not prove a grant is working. Do not show a tick on a refused or unconfirmed row.
- Use “Read by” for an established reader and “Controlled by” for an assignment without known activity. Show the desktop registration field or keyring instruction before a move if needed. Confirm before parking, show the three steps, permit Finish later during approval, and always distinguish an unconfirmed Take, an unconfirmed local stop and an unconfirmed server release. A journaled Return must inspect the real vault before reporting that this computer stopped. A blocked local grant offers Remove if a credential or consent remains; after deletion preserve the block and focus the remaining Return action if the server target is eligible.
- While parking, confirmation of server removal says that it clears only the server access and that the move can still finish. An uncertain reply offers Check again, never an automatic retry. After success, focus Skills and announce server removal. Do not offer Allow until the move settles. The same limit applies when removing permission as part of unlink.
- Unlink first checks the target. Announce loading after one second if still pending. On failure retry the check, not the mutation. Explain character-specific sign-outs, blocked status and self-unlink before any permission choice. Omit a choice for no saved access. Update the consequence when the pilot toggles the checkbox. Keep the confirmation open without Escape during the write. Distinguish stale control, a new main, local deletion failure, local deletion followed by server refusal and an uncertain server result. Confirm only known effects, and focus Linked characters on success unless this session ended.
- Constrain dialogs to their own focus traversal. Focus the heading for approval, Cancel for destructive confirmations, and a persistent inline error on failure. Announce loading, steps and results without exposing secret values. Return focus to the row or remaining action. Use the existing 2.6-second notice (`app/lib/esi_sso/ui/sessions_section.dart:370`), announce it politely and pause it on hover or focus. Stack controls in bottom sheets on narrow screens with at least 44 logical pixels per touch target. Localize the full flow, retain keyboard operation, support both themes, large text and the 390-pixel layout. Keep character-menu and command entries out of this change.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Account access | One sign-in, target proof | Switch sessions | high | yes | user |
| S2 | Remove | Erase saved authority in Kaname | Optional toggle only | high | yes | user |
| S3 | Unlink | Pilot chooses, Undo keeps | Fixed outcome | high | yes | user |
| S4 | Device | Original proof, no reset before M7 | Takeover | high | yes | user |
| S5 | Settings | Approved details and selective naming | Name foreign characters | medium | yes | user |
| S6 | Initial choice | Remove selected except remote or unresolved control | Keep selected | low | yes | agent (Ormy) |
| S7 | Scope | Skills, existing returns, memory only | Extra permissions and persistence | medium | yes | agent (Ormy) |
| S8 | Controller | Clear remaining server access, never release implicitly | Release on deletion | high | yes | agent (Ormy) |
| D1 | Authentication | Actor plus target | Substitute viewer | high | yes | agent |
| D2 | Transport | Distinct targeted actions | Optional target ignored by old servers | high | yes | agent |
| D3 | Consent | Commit with grant, retire atomically even during parking | Persist before approval | medium | yes | agent |
| D4 | Receipts | Immutable admission | Resolve after response | high | yes | agent |
| D5 | Desktop | One local approval, bound journal, clear server consent on confirmation | Second login | high | yes | agent (flow confirmed by Ormy) |
| D6 | Result ownership | Scoped details controller | Global character selection | medium | yes | agent |
| D7 | Remote state | Report control only | Activation telemetry | medium | yes | agent (Ormy) |
| D8 | Last success | In-memory timestamp | Infer from logs | low | yes | agent (Ormy) |
| D9 | Retirement | Check credential and consent independently, retain proof | Treat as release | medium | yes | agent (Ormy) |
| D10 | Unlink | Check control and local deletion, report only known effects | Separate server calls | high | yes | agent |
| D11 | Mismatch | Authenticated lookup, unnamed outcome, refusal-only code on native | Disclose on callback | medium | yes | agent |
| D12 | Presentation | Details and approval sheet | Instant switch | medium | yes | user |

## Assumptions

None.

## Carried constraints

- **C1:** The signer authenticates the account. The selected character supplies the grant and receipt attribution. Kind: invariant. Destination: ADR 0024
- **C2:** Removing access does not release a device reservation. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Stopping local access is not a release
- **C3:** No proof-only or callback disclosure of an approved character that differs from the requested one. Kind: invariant. Destination: spec: specs/web-session/spec.md → Requirement: Each sign-in outcome has its own words
- **C4:** Undo keeps permissions and never recreates a retired account. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Unlinking ends the removed character's account access
- **C5:** A live assignment is not evidence that a remote device currently reads. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Reading status distinguishes control from current activity
- **C6:** Lost proof cannot be replaced by a login before the separate M7 decision. Kind: deliberate gap. Destination: spec: specs/esi-sso/spec.md → Requirement: Transfer preserves a known device holder

- **C7:** Every committed change to membership, block state, consent, grant or assignment phase advances the identity's authority revision in the same commit, never resetting it. Kind: invariant. Destination: ADR 0024
- **C8:** Skills results are never persisted and never outlive their session, character and authority. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Skills results belong to the current session and character

- **C9:** The server holds no Skills consent for a character while a computer's assignment is confirmed, and accepts no write that would create it. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: A connected desktop can move reading for a linked character

## Diagrams (FULL)

### T1. Components and trust boundaries

```mermaid
flowchart LR
  R[Settings roster] --> D[Character details]
  D --> A[Signed-in account]
  A --> C[Connected client]
  C --> S[SSO routes]
  S --> M[Live actor and target]
  M --> P[(Postgres)]
  S --> G[Grant and handoff]
  G --> V[Server vault]
  S --> J[Skills admission]
  J --> E[Server scheduler]
  E --> H[Receipt writer]
  D --> L[Native journal]
  L --> K[Local vault and PKCE]
  L --> C
```

### T2. One character's reading assignment

```mermaid
stateDiagram-v2
  [*] --> NoGrant
  NoGrant --> Server: Matching server approval
  Server --> NoGrant: Remove server permission
  Server --> Parking: Persist Take intent
  Parking --> Parking: Drain or reconcile
  Parking --> Reserved: Confirm server park
  Reserved --> Computer: Confirm assignment and activate locally
  Computer --> Reserved: Remove local permission
  Computer --> Returning: Persist Return intent
  Reserved --> Returning: Give back before activation
  Returning --> Returning: Park or reconcile
  Returning --> Returned: Server confirms release
  Returned --> Server: Fresh server approval
```

These are observable reading states, not replacements for the assignment phases. A reservation is not evidence that a device activated a grant.

### T3. Removal wins while the browser is open

```mermaid
sequenceDiagram
  participant P as Pilot
  participant S as Server
  participant E as EVE
  participant B as Second session
  P->>S: Allow Skills for the alt
  S-->>P: Attempt bound to revision n
  P->>E: Approve as the alt
  B->>S: Remove Skills at revision n
  S->>S: Retire grant and advance revision
  S-->>B: Removed
  E->>S: Complete the earlier approval
  S->>S: Compare actor, target and revision under lock
  S-->>P: No grant installed
  P->>S: Check session and affected views
```

### T4. Inputs to the scheduled request and its receipt

```mermaid
flowchart TD
  A[Exact session] --> L[Live admission]
  T[Selected character] --> L
  V[Current permission and vault] --> L
  L -->|target and grant generation| C[Generated Skills call]
  L -->|account, target, owner generation, exclusion| P[Principal]
  P --> Q[Scheduler]
  C --> Q
  Q -->|original principal| R[Receipt]
  Q -->|count and total SP| U[Current details only]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Signing session | Session service | Until revoked or expired | Exact viewer check and existing expiry deletion | Session row |
| Membership and ownership | Account and transfer transaction for each identity under the character lock | Identity lifetime | Detach, link or transfer | Identity and account rows |
| Authority revision | Locked identity update used by every D1 mutation | Identity lifetime | Increment, never reset | Identity row |
| Attempt, pending consent, proof digest | SSO route's attempt registry | Until expiry or consumption | Single claim, restart loses it | Server memory |
| Settled web result | Held outcomes | Until eviction | Read with original proof, otherwise unknown | Server memory |
| Server permission | Grant transaction | Until superseded, retired or made ineligible | Recheck policy, opt-in and grant fingerprint | Grant metadata and opt-in rows |
| Server credential and lease | Vault store under its character lock | Grant generation | Retirement or replaced generation | Encrypted vault row |
| Reading assignment | Assignment transition under the target lock | Character lifetime | Phase and generation compare-and-set | Holder row |
| Admitted principal | Skills admission | One scheduled call | Immutable, discarded after settlement | Captured snapshot |
| Recorded attribution | Receipt writer | Existing history retention | No reattribution | Receipt row |
| Connected viewer | Account notifier | One origin and credential | Sign-out or replacement | Confirmed viewer |
| View operation and visible target | Details notifier | Mounted selection | Refresh or selection change | In memory only |
| Last good Skills result and time | Details notifier | Same character, source and session only | Replace on success, retain through temporary failure, clear on removal or loss of authority | One in-memory result, never restored |
| Unsettled unlink | Account notifier | Through confirmed recovery | Original session termination then fresh viewer | Existing browser marker or native memory |
| Local browser attempt | Native PKCE | One launch | Completion, cancellation, timeout or restart | Listener in app process |
| Desktop credential and journal | Exclusive device store | Across restarts | Confirmed transition for the same target | SQLite and original OS keyring |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Detail read | No trusted target | Check session, refresh details | Read only | Pilot at the row |
| EVE or key verification | No new authority | Preserve committed grant unless a definitive rejection retires it | Fresh request only | Pilot in approval sheet |
| Callback or native completion | Outcome missing or commit uncertain | Reconcile viewer and affected state | Never replay a mutation on timeout | Pilot in initiating app |
| Database or vault | No partial activation or removal | Read back authoritative state after an uncertain commit | Only a fresh explicit action | Pilot, operator via secret-free failure category |
| Scheduler | Busy, denied or delayed | Use the actual refusal and any supplied deadline | Explicit new read | Pilot at Skills |
| Account changes | Stale actor or target | Drop private state, reconcile current session | Never under a replacement credential | Pilot in current context only |
| Source park or acknowledgement | Original proof remains required | Reconcile same proof and epoch | Yes, bound reconciliation only | Pilot on original desktop |
| Local approval or keyring | No confirmed local activation | Keep journal, recover only with valid storage | Fresh approval, never reset | Pilot on original desktop |
| Return acknowledgement | Local source remains parked | Repeat the same proof-bound release | Yes, never a new Take | Pilot on original desktop |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| HTTP request and reply | 2,048 request bytes, 8,192 response bytes on SSO routes | Refuse input, classify lost write reply as uncertain | 10 seconds on body input and client request | Reject oversize, never buffer a roster of grants |
| Connected attempts | 128 active, four per client, eight exchanges | Refuse before additional work | Five minutes per attempt, no extensions | Share the same counters across all targets |
| Settled web outcomes | 128 | Eviction means unknown, not failure | Five minutes | Reconcile instead of expanding history |
| Skills | 16 running, one dispatch per target | Busy without a waiter | Existing scheduler and EVE operation deadlines | Fixed capacity, explicit retry |
| Detail and move operations | One visible detail, one target per operation and at most one mistaken approval lookup per check. Cap new non-exchange target work at 16 in flight per server process, with four slots unavailable to detail reads. Skills uses its own 16 slots and never holds one of these while waiting for EVE. | Busy before database work. Release in finally, including on client disconnect once work settles. | One-second lock wait, bounded by the remaining eight-second transaction budget | No per-roster fan-out, reject excess |
| Browser and desktop | One pending link or permission per app, one local PKCE listener pair and one journal operation at once | Disable competing actions | Five minutes for local PKCE. No timeout implies parking. | No per-character background listeners |
| Last successful read | One count, total SP and timestamp for the current details | Replace, never append | Ends with the current authority or app lifetime | Constant space, no result history |
| Saved state | One revision per identity, one grant class, one assignment and current local journal per character | Refuse overflow or storage failure | No automatic expiry of reservations or proof | Linear in identities, no new attempt history or detached cache |

Existing limits: `server/kaname_server/lib/src/esi/sso_route.dart:206,261-262,340,470`, `server/kaname_server/lib/src/esi/sso_held_outcomes.dart:113-125`, `server/kaname_server/lib/src/esi/sso_skills.dart:32-35`, `app/lib/esi_sso/data/connected_account.dart:803-843`, `app/lib/esi_sso/data/native_pkce.dart:54-69`. The separate limit for new non-exchange work and its reservation for mutations are implementation choices.

## Flow & State Gaps (FULL)

| Race or interruption | Observable result and test boundary |
|---|---|
| An alt leaves and rejoins, or an owner changes twice while EVE is open | Release the callback after the second commit. D1 must still reject the old proof. The signer's own fence is not a substitute. |
| A second tab revokes the initiating session or replaces the cookie | Exercise before browser completion, before native code submission, during database waits and before result delivery. Distinguish revoked credentials from a different browser reference. Do not write as the replacement. |
| A late permission approval, removal and refresh | Barrier each side of the write lock and after EVE exchange. A committed removal defeats an earlier approval. A delayed removal for an earlier revision cannot erase a newly approved grant. A stale refresh cannot publish a bearer, restore a lease or transfer a later owner. |
| Actor or target changes as Skills starts | Hold before admission and after the scheduler takes the immutable principal. The former refuses; the latter records its original attribution even if it finishes after unlink or transfer. The app drops stale private data. |
| A different linked character signed in | Exercise both main-to-alt and alt-to-main, with distinct credentials, ownership generations and grant statuses. Also test signer equals target, a foreign target, a blocked signer and another eligible target on a later roster page. |
| Take and removal compete | Serialize the start against D3. A move cannot park a replacement credential. A confirmed reservation needs confirmed original proof; ordinary Return is never a substitute for fresh approval. |
| A response disappears during handoff | Kill or interrupt at durable intent, source park, assignment commit, local response save, local activation and return acknowledgement. Reopen the original store, use the same proof and prove no dual dispatch. Test a new owner and the same owner returning in a later generation. |
| The pilot leaves Settings during approval | Dispose the sheet before the result arrives. Reconcile the original operation once, without reporting the result under the next selected character. Repeat with a server, session and membership change. |
| Upgrade or rollback | Preserve existing credentials, receipts, pending journals and ownership generations. Clear only consent for already confirmed handovers. Missing target support never causes a signer fallback. Deploy the migration before new handlers. Drain old writers before enabling the new path. Do not roll back to writers that ignore the revision while new attempts can settle. |

Use recorded or synthetic CCP responses. Inject one clock into writes, reads, deadline checks, expiry and filters. Hold the database or exchange at a named barrier rather than sleeping. Assert resulting authority, principal, visible state and order, not elapsed time. Check the real callback route, original desktop store, keyboard focus and screen-reader labels in addition to the cheapest isolated tests.

Unlink with local removal can stop after local commitment but before sending the server request. Reopen with the saved proof intact, access removed and membership read afresh. A server refusal cannot restore the local credential. Test both outcomes and a lost acknowledgement with an intervening replacement session. For an eligible direct move, test a stale approval on the retired account and a successful read on the receiving account with unchanged target authority.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Separate actor and target | Yes | Signer-only proof can authorize the wrong character. | Removing account-wide delegation |
| Durable authority revision | Yes | Detach and reattach can leave the same owner, holder and account. A required rule may have no opt-in row to fence removal. | An equivalent durable version over all those transitions |
| Separate target routes and strict decoders | Yes | Old routes may ignore extra fields. | A mandatory negotiated protocol version |
| Locked retirement without waiting on EVE | Yes | Queued refresh or approval could restore removed access. | A credential backend with equivalent transactional retirement |
| Existing move journal, no automatic takeover | Reuse | A missing acknowledgement cannot prove the other reader stopped. | A separately approved recovery protocol |
| Bound unlink RPC and explicit choice | Yes | Older servers can ignore new fields and detach without removing access. | Protocol negotiation that proves the supported action |
| Authenticated mismatch lookup | Yes | Attempt proof does not establish current membership. | An equally strong authenticated completion path |
| One targeted read on demand | Yes | One page of 50 characters must not start 50 permission or EVE requests. | A measured need for a bounded summary on the next page |
| Mirror another computer's grants on the server | No | The server cannot observe offline grant changes. | A new consented synchronization protocol |
| Revoke the grant at EVE | No | The owner chose removal in Kaname only. | A change of product policy |
| Poll or retry a mutation after uncertainty | No | Another attempt may already have committed. | An operation with durable idempotency, such as existing proof-bound recovery |

## Risks / Trade-offs

- Ormy accepted a gap after a lost Return reply. If another computer takes control before the first can confirm release, the first computer's old generation and proof can no longer match (`server/kaname_server/lib/src/esi/sso_handoff.dart:340-350`). Its details continue to show that reading stopped here but Return is not confirmed. Try again can check only that original move. It cannot reclaim control or unlock a change to the shared EVE registration. Keep the journal and proof for later recovery. Other characters can still use the existing registration and the pilot can still use account actions, including unlink with the unresolved-move warning.

- A stolen account session reaches more characters. Check the exact live session on every admission, require EVE approval for new authority and preserve remote session revocation.
- Losing the original proof can strand a reservation. Never equate missing proof, a failed response or elapsed time with parking.
- A successful read may settle after the pilot removes access. Keep the receipt at its admission account and generation. Never call it a new read by a later owner.
- Current permissions and what was read historically are different facts. A receipt proves a past call, not current consent or a credential that still works.

## ADRs

- **In force, constraining this change:** 0005 (one reader), 0006 (privacy), 0007 (ESI calls and credentials), 0010 (app state), 0016 (scheduler), 0017 (handoff), 0020 (identity and transfer), 0022 (capabilities) and 0023 (browser sign-in).
- **To record during apply:** ADR 0024 supersedes ADR 0020’s signer-only EVE authority and its unconditional retention of grants and opt-ins on ordinary unlink. Retain the original direct-move rule, all transfer safeguards and the original computer requirement. Record the retained guarantees explicitly and update the architecture index and affected sections, not the accepted record.
