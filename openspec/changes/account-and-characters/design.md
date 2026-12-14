# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The shell reads connected state (`app/lib/shell/ui/character_chip.dart:84-99`), the client calls the roster (`app/lib/esi_sso/data/member_account_client.dart:54-65`) and the server scopes it (`server/kaname_server/lib/src/esi/member_roster_store.dart:26-45`). |
| T2 State | Yes | Link currently returns the same result for a repeat and an insertion (`server/kaname_server/lib/src/esi/member_accounts.dart:124-128,190-195`). Undo must distinguish them across requests. |
| T3 Concurrency | Yes | An unlink can lose eligibility between local work and dispatch (`app/lib/esi_sso/logic/account.dart:610-650`). Roster replies race local writes (`app/lib/esi_sso/logic/member_roster.dart:53-70`). |
| T4 Boundaries | Yes | The roster admits one method and numeric cursors (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:92-124`). Both completion paths need new link facts (`server/kaname_server/lib/src/esi/sso_route.dart:1075-1103,1343-1362`). |
| T5 Volume | Yes | The current read takes one lookahead row beyond its page (`server/kaname_server/lib/src/esi/member_roster_store.dart:56-65`). A stable sort and count need the whole account, not that page. |
| T6 Risk | Yes | Detachment changes authority and deletes sessions (`server/kaname_server/lib/src/esi/member_accounts.dart:272-293`). Group rows render identifiers (`app/lib/access_control/ui/access_management_page.dart:503-515`). |

TIER: FULL

## Context

See proposal S1–S7 for scope and attribution. The linked checkout started on the previous merged branch. Both worktrees were clean. Main, origin/main and GitHub agreed at `520d6df`. The reserved change branch was an ancestor with no unique work. We switched to it and advanced it by fast-forward only before creating the change. No change was active.

- The roster reads one live session, the account, main and signer in a repeatable snapshot. Its cursor compares character IDs, not names or grant status (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:22-45`, `server/kaname_server/lib/src/esi/member_roster_store.dart:33-86`). The client currently replaces one page with another (`app/lib/esi_sso/logic/member_roster.dart:85-93`).
- Current member rank combines corporation, alliance and tree rules over unblocked identities (`server/kaname_server/lib/src/affiliation/member_state_reader.dart:128-154`). An explicit guest can exist without a tree (`server/kaname_server/test/integration/esi/member_states_test.dart:140-150`). Group membership and management have different sources (`server/kaname_server/lib/src/access_control/access_group_store.dart:234-240,302-306`).
- The server distinguishes consent, a saved grant and a rejected grant using the holder and matching vault generation (`server/kaname_server/lib/src/esi/character_permission.dart:63-112`). The desktop checks origin, registration, proof, journal stability and the local vault (`app/lib/esi_sso/data/native_account.dart:371-378,389-439`). Details also offer renewal for policy drift (`app/lib/esi_sso/ui/character_details.dart:322-336`). That offer alone is not evidence that EVE rejected a token.
- The web callback stores an outcome before rendering its closing page. Completion currently checks the proof and outcome kind (`server/kaname_server/lib/src/esi/sso_route.dart:1125-1154,1233-1244`). The app checks by origin and credential and handles a settled write without a shown viewer (`app/lib/esi_sso/logic/account.dart:966-984`, `app/lib/esi_sso/logic/sign_in.dart:703-714`). Preserve both fixes from #74.
- The device list releases view state independently of the server request (`app/lib/esi_sso/logic/sessions.dart:165-191,249-264`). Moving its host must not retain rows across visits to work around #77. The existing no-access gate replaces the frame (`app/lib/esi_sso/logic/session_gate.dart:90-99`, `app/lib/esi_sso/ui/gate_page.dart:43-46,285-312`).

## Decisions

The owner set the page order and user actions. Ormy settled the compatibility, snapshot, timing, disclosure and scope choices in S5–S7 on 2026-12-13. The implementation choices marked agent below are mine, not new owner decisions. Ormy accepted the review corrections on 2026-12-13. On the same date the owner approved the design (“Yes, approve it”) and chose A (“Straight from EVE”). This is design approval only, not permission to build.

### D1: Negotiate one version, not a series of fallback writes

- **Choice:** Add a version marker to the verified viewer response. Pin support to that origin and exact credential. Add ordered reads and checked writes beside the legacy methods. Keep all old wire enums and old result shapes. Update the generated server and client together.
- **Rejected:** Changing `page` in place breaks numeric continuations. Probing by trying a mutation twice can detach a different link.
- **Reversal cost:** high
- **Important:** yes, binds independently installed clients.
- **Chosen by:** agent

Use the viewer's extensible fields (`server/kaname_server/lib/src/esi/sso_route.dart:1442-1450`, `app/lib/esi_sso/data/account_types.dart:47-63`). After sign-in, require a successful viewer read before choosing the protocol, including native. An otherwise valid legacy viewer without the marker confirms old support. A malformed value, unknown incompatible version, stale session, refusal, missing route after negotiation or transport failure is not such evidence. Check again on the next viewer refresh. Never switch protocols mid-write. Preserve cookie marker, Origin, named-session and native bearer checks, including on private completion and recovery. Reject mixed credentials and never forward them to a changed origin.

An old app keeps its page order, combined link success and existing interface, including visible IDs until upgraded. A current app on an old server uses the previous roster and confirmation capabilities independently. Keep available roles, names, Make main, Add without Undo and any supported permission controls. Only the established explicit keep-only path may use legacy unlink (`app/lib/esi_sso/data/member_account_client.dart:88-111`). Do not assume missing fields mean no membership, no controller or zero problems. Do not retry an uncertain operation. The old server cannot guarantee a cross-page snapshot: keep its original single-page navigation rather than joining old pages and claiming a complete order. On confirmed legacy success only, announce “The character you chose is on your account.” No name, inferred difference, new-link claim or Undo. A repeated link returns the same legacy success as a new one and native receives no name (`server/kaname_server/lib/src/esi/member_accounts.dart:124-128,190-195`, `server/kaname_server/lib/src/esi/sso_route.dart:1359-1362`). Show loaded count without total on older pages. Omit unsupported reading facts, rank-loss warnings and the pointer to details if those too are unavailable.

### D2: Check the entire ordered run at each page boundary

- **Choice:** Add `memberRoster.ordered` for a typed account page with a bounded continuation and server renewal count. Use the same ingress and account admission as the old page. Read one version per request, not one transaction per visit.
- **Rejected:** A position or key alone skips an unseen row promoted above the cursor and repeats one moved below it. A materialized account snapshot would retain detached characters and require a second revocation system.
- **Reversal cost:** medium
- **Important:** yes, binds pagination, client replacement and access checks.
- **Chosen by:** agent

Accept only the generated body-method and slash routes. Validate the method, media, sizes, unique fields and cursor shape before expensive work. Do not allow query overrides on the new method. Keep the legacy validator and apply the shared permit before database authentication (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:54-80,88-126`). Share the one account slot across methods, modes and credentials. Release in `finally` on every exit. Check the exact viewer inside the read transaction; there is no account selector or admin bypass.

Derive a single scoped relation over linked identities with optional affiliations, holder, matching owner consent and vault metadata. Reuse the authority projection from D3, not one details call per row. Sort by main first, then eligible server renewal, then remaining, with lowercased character name in deterministic database order and numeric character ID as the final tie break within each band. Count the main only once even if it also needs approval. Return total, server renewal total, main, signing identity, access summary, ordered cards and continuation. The first page therefore contains up to six affected names for the picker without a separate query. Keep IDs internal. Serialize wire IDs as decimal strings, counts as checked integers and status as closed alternatives. Absent joins cannot drop a character. A missing main or inconsistent signer fails the read.

Compute a server-side digest over canonical, ordered, length-delimited tuples in that same snapshot. Include account, exact session, main, signer, rank and group summary, identity and owner generation, per-character revision, display name, affiliation IDs and whether an observation exists, rank, block, assignment generation and phase, policy, consent and grant state. Include every authoritative input that changes card order or content. Exclude observation time and lookup order, which the hourly sweep rewrites without a visible change (`server/kaname_server/lib/src/affiliation/affiliation_store.dart:108-113`, `server/kaname_server/lib/src/affiliation/sweep_registrar.dart:89`), changing wall time, token bytes, access sampling and optional picture/name cache hits. Return only an authenticated, versioned offset and digest using a boot-local random key, not a credential, raw keyset or cross-session revision. Check the signature, session and range before admitting a continuation. Treat an obsolete run or a prior boot's cursor as restart, never authority. Compute the digest in Postgres over fixed-size row hashes in order, not a transferred list of identities. Apply the statement budget to sorting, counting and hashing. Do not cache a decision across requests. Bind the read to the exact session on the server and reject any stale viewer on delivery. Isolate a missing per-card fact from the base roster. An unsupported or indeterminate component never defaults to a healthy grant.

On a changed run return restart without rows. Ormy chose an atomic replacement. Keep the prior cards visible only for an ordinary ordering conflict in the same eligible session. Stage pages sequentially from the top until reaching the previous number plus one requested page or the new end. One further change discards staging and restarts it once. Then stop. On failure keep the labelled old cards without a stale count and focus Try again. Retry starts from the top. On success swap the complete prefix once, focus the change notice above the first card and clear it on Show more or departure. Preserve focus on the loading button while waiting. A normal continuation instead appends and focuses the first new card. Reject late replies, repeated cursors, duplicates, inconsistent roles or totals before publishing.

This exception never preserves a view past loss of eligibility, sign-out, origin or credential change, known detachment or uncertain unlink. Discard both runs, actions and private data then. On an old card, fetch the exact target again before acting. Recheck the target revision under lock, including for Make main on the new interface. If the role, link or action changed, refresh instead. A concurrent local write supersedes staging. Do not retain earlier permission values, old action authority or group data on fresh evidence of loss. No push after the final response.

### D3: Separate membership, authority and presentation

- **Choice:** Share the policy expression for per-character rank, full-account maximum and contribution without the selected character. Derive controller, permission, ability to read and rejected grant separately. Keep the server authoritative for assignment and the original computer for its grant. Query only the viewer's active group memberships.
- **Rejected:** Using the signer's role or a page-local maximum misstates access. The details action alone also conflates policy changes with EVE rejection.
- **Reversal cost:** medium
- **Important:** yes, affects account privacy and what pilots see.
- **Chosen by:** agent

Extract the same ranked row expression for the roster and capability admission under ADR 0021. Apply exact corporation, alliance and tree precedence, exclude blocked contributors, preserve explicit none and outside guest rules, then reduce over the full linked set. Preserve the architecture check for unscoped reads. Summary data contains the actual highest contributors and active member group labels only, not manager lists, grants for other accounts or a guessed effective permission list. Distinguish no configured tree, a coalition, no known name and no membership. Do not treat access group names as authorization. The pre-removal check returns the current and remaining ranks and the relevant organisation facts; a changed consequence at the checked write requires fresh confirmation. It is a warning based on observations, not a promise of future rights. Return only the highest rank. Order contributing characters main first then by name. Within the summary name at most three. Group them by distinct corporation, or return the corporation count for a longer list, naming a single shared corporation. Include at most six active member groups in name order. Return only counts for overflow, no extra names or expansion action. If reasons are unavailable keep copy and retry, not stale labels. For member to guest include the remaining guest contributor in the separate checked removal response. Older checks omit the rank warning. The access-control service supplies the own-account membership projection. The state reader supplies the rank projection. Both take the checked transaction and viewer. The roster store must not query protected group tables or create a new caller of the capability gate.

Use a common typed projection for the ordered row and the existing permission read. Match identity, owner, generation, phase and controller. A definite dead grant under a current actionable permission gives the renewal flag. An opt-in without a grant, policy drift, a block, a pending handoff, unknown data or network failure alone never does. Missing or inconsistent vault evidence cannot enable controls. Issue no automatic Skills reads. Fetch current checked details before any targeted action. Web and phone never take a device grant. The permission sheet checks the current linked target, not the signer. Never include a bearer, owner hash, proof or machine name in a card.

Ormy chose local checks on loaded desktop rows only. Never send local IDs, rejection lists or grant evidence to order or count. The current journal and vault support lookup by character (`app/lib/esi_sso/data/device_store.dart:263-267,505-526`); reuse `localReading` without changing the selected pilot. For a confirmed device assignment require this origin, registration, proof, matching assignment and grant generation, current opt-in, unblocked holder and a definite local rejection. Never count independent reading, other origins, pending moves or another computer. A stale or inaccessible local check affects that row only. A matching dead entry needs the same journal-generation and opt-in checks as an active entry. The current local status flag alone is insufficient (`app/lib/esi_sso/data/native_account.dart:371-378,426-443`). It never blocks the roster. A retry rereads the character, not the entire account.

The sets are disjoint within a checked run: the server checks a matching rejected server grant under server control, not the transitional handoff (`server/kaname_server/lib/src/esi/character_permission.dart:53-56,93-102`); local control requires the device phase and exact assignment generation (`app/lib/esi_sso/logic/character_access.dart:89-97`). Apply each answer only to its original session, run, character, controller and generation. On a controller change invalidate the former local contribution before publishing a new count. Add distinct locally known rejections to the server number only inside the app. A local rejection beyond loaded rows is unknown until its card loads. Do not advertise a complete total of renewals. Keep server card order. Never move the card or its menu row for a local rejection. Include it in the warning picker as soon as the row loads, even outside the six menu places. On every platform while another page exists, use “At least” before a nonzero count in the chip, status bar and spoken label. When the last page loads use the unqualified known count. With zero known renewals show and announce nothing. Announce a positive count politely on first appearance and only when its number changes, without stealing focus. A failed local check excludes just that character, uses the same card-level details failure as a server failure, and exposes the specific keyring advice only in its details. A successful renewal removes the warning immediately, not the card. The next continuation reconciles a changed order through D2.

### D4: Keep public enrichment off the account transaction

- **Choice:** Use the shared server scheduler for public organisation names and tickers. Schedule a bounded refresh for missing entries after the transaction. Reuse validated public results across accounts by type and ID, not membership. Load character portraits and corporation and alliance logos only from EVE’s fixed image host. Never send Kaname credentials. Show initials and tickers during loading and on failure.
- **Rejected:** Looking up each organisation synchronously while holding the roster slot turns an EVE outage into an account outage. A client-side ESI client would bypass scheduling.
- **Reversal cost:** medium
- **Important:** yes, changes external requests and privacy.
- **Chosen by:** agent

Use the verified character names already written on link (`server/kaname_server/lib/src/esi/member_accounts.dart:155-174`). Pass only IDs derived from authorised rows or the configured organisation to the public lookups. The shared runtime owns the scheduler (`server/kaname_server/lib/src/esi/server_esi_runtime.dart:12-34`); the generated public routes are `packages/kaname_esi/lib/src/generated/corporation_client.dart:46-51` and `packages/kaname_esi/lib/src/generated/alliance_client.dart:44-49`. No character token, user-supplied lookup ID or private receipt. Validate shape and trim names and tickers. Missing values never replace the last valid affiliation or alter membership. A cache miss returns unknown for this response and schedules work. While refreshing an expired entry, serve its last validated label only for that same public organisation type and ID, never as affiliation evidence. After the roster transaction releases its slot, return a pending-label flag for admitted work. The app can ask once per displayed batch for completion of those labels using a short-lived, session-bound opaque reference to that batch, not arbitrary supplied IDs. Reuse the bounded scheduler work, not the roster slot. Ormy chose four references per account within the existing 128, so opening another tab need not interrupt the first. Collect as each page arrives, including during a restart. Stage labels until the new list is published. Return available results at settlement or timeout and patch matching organisation labels only, including the tree, contributors, main and signer. No polling, second character page, renewal-count change or position reset. A missing, expired or failed batch waits for the next deliberate load. A failed picture keeps the approved fallback and may be requested again on reopening. Do not use the authenticated client, append viewer data, forward credentials, persist a character list for images or expose IDs through image semantics. The image host can see the pilot’s IP address, the requested character, corporation and alliance IDs and possibly the address of the Kaname install. Disclose that before shipping.

**A, approved by the owner on 2026-12-13.** Record the narrow exception in ADR 0005 and update `openspec/architecture.md:48` and `web-build`. ADR 0005’s restriction on calling ESI for server-held characters stays intact. The exception covers public portraits and logos only. App code, renderer assets and fonts still come from the install. No new ESI route or credential is available to the app.

**B.** Use initials and tickers on web. No browser image requests, but the web page loses the approved pictures and differs from the native app. Any retained direct native traffic still needs a documented exception.

**C.** Keep app traffic on the install. Resolve a fixed set of public image variants behind an authenticated, rate-limited route. Check subjects without a general URL fetcher. Put bounded, coalesced fetches through server scheduling, validate type and size, stream from a shared expiring cache and cap both cache bytes and in-flight work. The host sees the server’s address and the public subjects it fetches, not a pilot’s address or a request directly associated with that pilot. Cache misses can still correlate with viewing times. The install now sees and serves all image requests. No new character permissions.

For sizing, not measured traffic: one page of 50 with no shared logos has up to 150 images. At an assumed 20 KiB each that is about 2.9 MiB sent per full uncached client page and up to that much fetched on a cold server. A 128 MiB cache would hold roughly 6,550 such objects before overhead. With 100 cold client pages the server sends up to about 293 MiB at that average, even if its own cache is hot. No permanent database storage is necessary. Estimate four to six additional tasks for admission, scheduling, cache, client transport, tests and operator limits. Prefer a separate reviewed change for C. Keep one replaceable picture source per install so switching later changes transport, not card layout, sizes or fallbacks. C is not part of this change.

### D5: Bind Undo to the committed link, not the current row alone

- **Choice:** Store one nullable verifier and deadline per identity and a main-change generation on the account. Issue a new random proof only in a new link transaction. Carry it privately to the originating app. Consume it under the same ordered locks as unlink, with no permission deletion.
- **Rejected:** A normal keep-only unlink can detach a later link. Using the authority revision as the only guard would invalidate Undo on unrelated permission work but miss a main change that was reversed.
- **Reversal cost:** high
- **Important:** yes, persistent data and irreversible account retirement.
- **Chosen by:** agent

Add server-only fields to `esi_identity` and `member_account` through one additive migration. Existing identities have neither verifier nor deadline; existing accounts start at generation zero. No existing link gains Undo. Generate a fresh 256-bit proof. Persist only a domain-separated digest over the proof, actor session, account, target identity, owner generation and current main generation, plus the UTC expiry. Set both nullable fields together. Clear both on detachment, ordinary attachment and transfer, overwrite on a later new link and never mint on repeat approval. Increment main generation on an actual main change, including transfer-driven replacement (`server/kaname_server/lib/src/esi/member_accounts.dart:242-252`, `server/kaname_server/lib/src/esi/sso_sessions.dart:964-986`). Guard overflow; no wrap. Expired bytes are inert and occupy at most their original fields. Upgrade all writers before advertising support. For rollback disable the feature, invalidate outstanding verifiers and return to the compatible reader before any old writer can bypass invalidation. Do not roll back account data or resurrect retired accounts.

Keep the eligible sole-character check and restrictive delete in the same commit as the link and old session revocation (`server/kaname_server/lib/src/esi/member_accounts.dart:127-148,177-200`). Preserve the original signer's authority. Distinguish new, newly absorbed, already here, on another account, transferred, refused and unconfirmed. Describe retained server permissions only when known, never another computer's grants. Native completion checks the original attempt, code, app proof and bearer before returning private fields. On web, remember negotiated format at begin. Keep private result fields only in the held record. Use an explicit authenticated collection path with attempt proof, cookie protections and the exact live starting session. Never add private fields to generic completion JSON, the closing page, notice, return address, browser storage or logs. Legacy completion stays compatible. Repeat collection cannot mint a new proof or extend either deadline. If no eligible reply arrives, resolve as unknown and refresh, not as a new link. For a repeat, preserve `linked` in generic completion and broadcast so an already open client still settles. Pass a server-only repeat fact from the committed outcome to the closing-page renderer, not through the broadcast, query string or a new wire kind. Render the already-on-this-account words there rather than the current added message (`server/kaname_server/lib/src/esi/closing_page.dart:139-140`, `server/kaname_server/lib/src/esi/sso_route.dart:1075-1076,1146-1149`).

At Undo admission lock signing and target characters in ascending order, account, then actor session, following ADR 0020 (`server/kaname_server/lib/src/esi/member_accounts.dart:227-241,296-307`). Recheck actor, owner, membership, non-main status, proof in constant time and expiry after lock waits. Require the exact live actor, not a second sign-in to the same account. Atomically consume the verifier, clear the link, mark detached, increment authority revision and revoke target sessions. Reuse the detachment path and history protections, with no vault erase, release, approval or new account. One winner only. A second request cannot act on a later generation. No proof becomes a credential. Ambiguity follows ordinary unlink recovery, not another submission.

### D6: Keep confirmation, disclosure and recovery separate

- **Choice:** Extend the checked unlink contract with the membership consequence. Track the original credential, actual local erasure and whether dispatch began independently. Give Undo the same pre-dispatch privacy barrier and exact-session recovery as unlink.
- **Rejected:** Inspecting a later roster cannot establish which press succeeded. Treating local erasure as server failure or replaying removal risks false messages or another change.
- **Reversal cost:** medium
- **Important:** yes, prevents disclosure and explains partial completion.
- **Chosen by:** agent

For ordinary removal preserve the existing server checks on target authority, assignment generation, phase, erase eligibility and final actor admission (`server/kaname_server/lib/src/esi/member_accounts.dart:253-275`). Keep the local-first rule and journal on the original computer. Recompute the rank consequence under the account lock at admission; check it and the reviewed target before either server write. A changed consequence refuses the request and reloads confirmation. Name neither another grant nor a deletion outside the request's reach. Keep the short success when independent reading or a move may leave a permission elsewhere.

For #79, tie completion to the original ended-session transition, not just the absence of a viewer. Extend the guard around `app/lib/esi_sso/logic/account.dart:627-650`. Record only a transient in-process generation for the original loss, not an identifier in the message. Once local deletion is definite, if dispatch never began and that same loss is still shown, show this anonymous alert in place of the ordinary opening line and speak it once: “Your sign-in ended. This computer had already deleted its EVE permission for one character. Sign in again to check your characters.” Preserve the usual end-of-session guidance and sign-in control. Do not reuse `gateLocalDeletionDenied`, which reports a failed removal (`app/lib/l10n/app_en.arb:1422-1423`). Use that only for a confirmed refusal. Discard on any replacement or intervening sign-in attempt, server switch, explicit sign-out or disposal. An unconfirmed local write is not a deletion. A dispatched request with no reliable reply is never a refusal. A confirmed local deletion followed by refusal uses the existing warning. Preserve the same-session local result if eligibility alone changed. Do not attach any old explanation to a new viewer.

Before either potentially detaching request, suspend all affected projections and establish the recovery marker. If that cannot be done, do not send. Extend `app/lib/esi_sso/logic/account.dart:675-739,776-818` to cover Undo with the original session reference, not its proof. Withhold cards, chip data, warnings, assignments, sessions, results and history until exact revocation or confirmed absence followed by a fresh viewer check. After a reload, recover before opening the frame. Never apply the old change to a replacement browser cookie or use the outcome as a reason to clear that cookie.

### D7: Share the account projection, not the contents of every view

- **Choice:** Give the connected shell one account source for main, signer, menu, renewal count and first page. Give each visible page its own continuation and focus. Reuse the details, sign-out and approval owners rather than starting parallel workflows from each entry point. Keep providers in logic, I/O in data and decisions out of widgets.
- **Rejected:** A separate menu query races the account page for its single admission slot. A global copy of every visited row keeps sensitive data after leaving the view.
- **Reversal cost:** medium
- **Important:** yes, affects session isolation and action targets.
- **Chosen by:** agent

Register `/settings/account` under Settings. Keep `/settings#account` for the single offline-capable section link, not a copy control or second list (`app/lib/settings/settings_sections.dart:19-31,47-48`). Back focuses that row. `/settings/account#devices` opens the sign-in list, subject to the existing waiting-refusal focus rule. Do not put an ID, target, approval or masked input in history. Direct visits follow the ordinary gate. No server on desktop leaves the existing frame and local controls. The signed-in no-access gate adds copy only. Opening a row passes a transient target for this viewer, rechecked before details. Keep entry points for current permission controls and interrupted moves. No Today, other future area or new feature read.

Scope a request to origin, credential, membership epoch, current projection run and visit. A newer refresh supersedes a pending one even on the same credential. One first-page read serves simultaneous consumers. A focus check that confirms the same session does not reread the roster or drop loaded pages. For a first-page read only, retry only explicit busy (the typed busy result or the roster route’s busy 429, `server/kaname_server/lib/src/esi/member_roster_endpoint.dart:28,71`). Ormy chose two retries. I chose 300 ms plus 0–150 ms jitter, then 900 ms plus 0–300 ms jitter. The increasing ranges let concurrent tabs separate. Inject the timer and jitter. Keep the chip neutral during initial contention. After the third busy reply show manual retry. A newer viewer, superseding request or loss of the consumer cancels pending timers. No retry on an ambiguous error, general 429, timeout, continuation or write. Serialize pagination and refresh within that account owner. Update facts in place on renewal; reconcile any new card order at the next page load. Refresh after new viewer adoption, membership or permission changes, recovery, local rejection and deliberate retry. Do not retain earlier account data in a new run during ambiguous writes. On a completed renewal, patch confirmed facts and the count in place, keeping server order until the next load. The session list has its own lifecycle. Move the entire section and its result owner, including the return focus exception, current-session local end day and confirmed bulk action. Do not start a parallel read in Settings. Preserve all page-independent revocation results only for the existing origin and credential.

The chip shows the main, not the signing alt. The menu keeps the first six in server order, main first and never derives a total from them. Use the same target checks for the menu, status, card and palette. An ordinary menu row opens details. Ormy chose renewal for a rejected row. Status opens one approval directly or a list of the first six affected loaded characters with names and corporations when several qualify, with All characters for overflow. Keep the existing problem actions (`app/lib/shell/ui/status_bar.dart:14-18`). Names and roles, not numeric keys, identify the targets. Close on viewer replacement before a stale press can run. Preserve arrow keys, Enter, Escape, focus return, the narrow search exception and screen reader feedback. A visible EVE attempt disables duplicate Add and sign-out. The owner chose immediate sign-out after Cancel on the web. Keep the hidden attempt bound to the session that began it. The menu, search and This session can sign out; Add, Allow, Allow again, Remove and Remove from account stay unavailable until settlement or expiry. Show “The approval you cancelled can still go through. Wait up to 5 minutes.” instead of directing the pilot to a hidden note. For other account changes say “An account change is finishing.” Native cancellation has no hidden wait. If sign-out commits first, the server cannot admit a late link or grant. A write that obtained the session lock first may finish before sign-out. Never show a late result to a replacement session. Web opens EVE from the explicit approval press. Native keeps the current code step for a connected approval and the local desktop flow for a device permission.

Cards open details beside the page on wide screens and over it on phones. Reuse checked local state, not the selected solo pilot. Keep Skills results only for the existing view and authority. Track the last successful time separately by credential, linked identity, authority and controller generation. A fresh success advances it; a definitive rejection drops the values but preserves only that time. A retry deadline or affiliation observation is not a read time. On loss of ownership, permission, controller or session, discard even the time. Reject late completions with the operation identity (`app/lib/esi_sso/logic/character_access.dart:171-184,370-397`). Never persist results or infer them from call receipts.

Show a read only when confirmed. For another computer, show control and management there, never its activity. For an independent local character with no server assignment point to local management. Where server and local setups conflict, keep the server facts on the card and the conflict in details. Distinguish never assigned, no current approval, stale policy, missing rules, Skills disabled and EVE rejection. Only a saved permission under earlier rules gets the policy-change action. Missing or disabled rules explain the server limitation once, not a computer limitation. Blocked characters have no grant or Make main action. A move still parking can retain server permission. Only a matching journal can offer Continue after handover. Distinguish lost move confirmation, confirmed local stop and unconfirmed stop. Never infer that nobody reads after a lost Return result. Omit unknown reading fields, retry per character or once above the cards if all are missing. Preserve unrelated role and affiliation facts. Any corrective action still needs a fresh target check.

After an uncertain Add or failed Make main, reload before claiming a current result. Separate an unchanged main, a different current main, the requested main and a failed reload. Check again only reads. Omit reassurance about an unchanged account when the outcome is uncertain. After an expired or refused Undo, refresh without assuming the alt remains, never offer its stale details and offer Account and characters only outside the page. A successful Undo of a standalone move explains that the earlier account stays closed. Use the same short success for removal when a device may retain permission. Keep the confirmation on screen during dispatch. A successful self-removal ends that session and names the reason only there.

**Owner decision after pre-ship review:** If the server confirms Make main but the list fails to reload, keep the success line and show “Kaname couldn't load your characters.” with Check again. Do not say that nothing changed. If another sign-in has since chosen a different main or removed the target, show only the latest confirmed facts. A lost reply still says Kaname could not confirm the change. Check again never repeats the write.

Announce loading once after a second, retain valid rows on ordinary load failure and focus the heading on a successful first retry. Show loaded and total only above the page size, including a final all-loaded count. Keep the access and sign-in sections independent. Focus the character name on opening details, return to its trigger or the heading on close, focus More after a row retry and Your access after a successful access retry. Do not give focus to a transient success. Announce Undo politely and put it next in tab order. Focus the first character in a picker, the main content on the last completed renewal and Cancel on destructive questions. Expose account roles, warning, action and target in spoken labels. Never require colour alone.

### D8: Match the pasted account locally

- **Choice:** Keep the exact assignment target internal. The input masks every character from the first keystroke. Match the canonical account ID only among loaded rows for the current group, kind, viewer and confirmed access. Scope the confirmation to that row. No directory lookup.
- **Rejected:** Looking up the account outside the authorized list would expose whether it exists. A list index can point to another account after a sort or refresh.
- **Reversal cost:** low
- **Important:** yes, changes the handling of private identifiers.
- **Chosen by:** agent

Use the viewer's `memberId`, never the character ID (`server/kaname_server/lib/src/esi/sso_route.dart:1443-1448`). Copy on explicit press only. Do not read the clipboard back. Hide IDs in visual and spoken labels, input echoes, announcements, debug text, tooltips and errors. Disable reveal, suggestions and copying out of the masked entry. Check the real phone and web semantics, not just displayed bullets. Fence late clipboard feedback by viewer and visit. Changes to group, type, privilege or viewer dispose the input, match, rows and open confirmation. Field edits clear the match. Scope appended assignments to a single list run and deduplicate by exact ID. Find moves a match first, not an arbitrary identical row. A miss says only what the loaded set establishes. Never expand delegated authority. Focus Cancel for either removal confirmation, keep last-admin refusal intact and refresh after uncertain results. Show a name only for the viewer's own assignment, using the confirmed main.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | Connected account | Future areas and login changes | medium | yes | user |
| S2 | List | Owner order. A: direct pictures only from EVE, no credentials | B: no web pictures. C: server cache | medium | yes | user |
| S3 | Membership | Narrow Undo, checked ordinary removal | Restore retirement or erase on Undo | high | yes | user |
| S4 | Assignment | Hidden exact match and warning | Visible IDs or mandatory match | low | yes | user |
| S5 | Compatibility | Restart stale runs and retain legacy operations | Mixed versions or replay | medium | yes | agent (Ormy) |
| S6 | Timing and status | Active notice, bounded proof, loaded local checks and actual reasons | Commit-only deadline and uploaded local lists | medium | yes | agent (Ormy) |
| S7 | Issues | #79 only | Reopen #74 or bundle #77 | low | yes | agent (Ormy) |
| D1 | Protocol | Viewer negotiation | Mutating probes | high | yes | agent |
| D2 | Ordering | Live scoped fingerprint of visible facts, not sweep timestamps | Offset only or retained snapshot | medium | yes | agent |
| D3 | Evidence | State and access-control projections plus local checks | Page-local role or button-derived state | medium | yes | agent |
| D4 | Enrichment | One label refresh outside transaction. Direct pictures per S2 | Inline network calls | medium | yes | agent |
| D5 | Undo | Verifier and main generation, private callback repeat fact | Generic unlink | high | yes | agent |
| D6 | Removal | Separate notice for local deletion before dispatch | Infer from membership | medium | yes | agent |
| D7 | Presentation | Shared projection, two busy retries on first load only | Competing reads | medium | yes | agent |
| D8 | Review | Exact scoped match | Directory or list index | low | yes | agent |

## Assumptions

- **A1, direct pictures (A):** The EVE image host serves the intended portrait and logo sizes with cross-origin access usable by skwasm and CanvasKit. The repository does not establish that. Verify actual loading and decoding in browsers on both renderers before starting card work. Test missing and blocked images with initials and tickers. If a renderer cannot show the pictures, return to the owner rather than shipping an all-fallback web layout.

## Carried constraints

- **C1:** Preserve the distinct legacy cursor and never append a page from a different run. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Character pages agree across loads
- **C2:** An exact addition, not an identity or current membership, is the unit of Undo. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Undo removes only the exact addition
- **C3:** Locally rejected permissions count only after loading their cards. No local candidate list goes to the server. Kind: deliberate gap. Destination: spec: specs/esi-sso/spec.md → Requirement: A computer checks renewal on loaded assignments only
- **C4:** Until name search, an unmatched removal requires a warning and the ID stays hidden. Kind: deliberate gap. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Assignment review hides the pilot's ID
- **C5:** Do not use the action offered for policy drift as evidence of EVE rejection. Kind: rejected alternative. Destination: doc comment: server/kaname_server/lib/src/esi/character_permission.dart CharacterPermission
- **C6:** A failed ordinary rebuild may retain labelled cards, never the pre-detachment view of a new or uncertain session. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Character pages agree across loads
- **C7:** The renewal count is a lower bound while there are unloaded rows, including on web and phone. Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: Renewal is visible without interrupting the pilot
- **C8:** Include every authoritative field that changes card order or content in the run digest. Kind: invariant. Destination: doc comment: `server/kaname_server/lib/src/esi/member_roster_store.dart` MemberRosterStore
- **C9:** Never keep device rows across visits to work around busy responses (#77). Kind: rejected alternative. Destination: doc comment: `app/lib/esi_sso/logic/sessions.dart` session list notifier
- **C10:** Direct image requests cover only character portraits and corporation and alliance logos, only from EVE's image host, and never carry Kaname credentials. Any other picture or host needs a new owner decision. Kind: invariant. Destination: ADR: `docs/adr/0005-run-modes-and-one-token-holder.md`

## Diagrams (FULL)

T1. The shell shares one checked roster, not a second copy of the permission or device logic.

```mermaid
flowchart LR
  Shell[Chip, status, page and palette] --> Account[Account projection]
  Account --> Journal[Original desktop journal]
  Account --> Roster[Scoped roster]
  Roster --> DB[(Account, grants and affiliation)]
  Roster --> Public[Public labels]
  Public --> Scheduler[Shared ESI scheduler]
  Shell --> Actions[Existing details and session owners]
  Shell --> Images[EVE images]
```

T2. A later sign-in cannot inherit an unresolved detachment.

```mermaid
stateDiagram-v2
  [*] --> Loading
  Loading --> Ready: exact session and run
  Ready --> Rebuilding: changed continuation
  Rebuilding --> Ready: atomic swap or labelled failure
  Rebuilding --> Hidden: session lost or detach
  Ready --> Offered: new link confirmed
  Offered --> Ready: notice expires
  Offered --> Hidden: Undo dispatched
  Ready --> Hidden: removal dispatched
  Hidden --> Loading: definite answer and same viewer
  Hidden --> Recovery: unknown outcome
  Recovery --> CheckViewer: former session ended
  CheckViewer --> Loading: verified new viewer
  CheckViewer --> SignedOut: no viewer
  SignedOut --> Loading: sign in
```

T3. The second page cannot silently splice in a new ordering.

```mermaid
sequenceDiagram
  participant P as Page
  participant S as Account service
  participant D as Database
  P->>S: First page
  S->>D: Read live snapshot A
  S-->>P: Rows, totals and continuation A
  D->>D: Another session changes main
  P->>S: More with A
  S->>D: Check current snapshot B
  S-->>P: Restart without rows
  P->>P: Keep A visible while staging B
  loop Until requested prefix or end
    P->>S: Next page of B
    S-->>P: Rows of B
  end
  P->>P: Replace A atomically
```

T4. Only the authenticated app can collect a private link proof.

```mermaid
flowchart TD
  Approval[Verified EVE identity] --> Link[Locked link]
  Link --> Stored[(Digest and deadline)]
  Link --> Held[Private held web outcome]
  Link --> Native[Bound native completion]
  Held --> Check[Proof and exact cookie session]
  Check --> App[Originating app]
  Native --> App
  App --> Undo[Exact session and link proof]
  Stored --> Undo
  Undo --> Detach[Keep permissions and revoke target sessions]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Account main generation | Locked account mutation shared by Make main and transfer | Account | Advance on actual replacement | Postgres account |
| Link verifier and expiry | Locked membership writer | One addition | Clear on detach or transfer, ignore expiry | Postgres identity |
| Link result | SSO attempt owner | Attempt and held answer | Proof, expiry, capacity or boot | Committed membership, not the notice |
| Snapshot and continuation key | Roster service | One transaction and one process key | Restart on different basis or boot | Current database and installed policy |
| Local renewal evidence | Native reading owner | Exact journal and credential generation | Recheck origin, proof, assignment and vault | Original desktop store |
| Public labels | Server label resolver | Cache lifetime | Refresh after expiry | Public EVE replies |
| Roles, first page, counts and run | Account projection notifier | Exact viewer | Invalidate on viewer, write, recovery or restart | Server snapshot plus checked local evidence |
| Loaded continuations, selected row and focus | Visible list owner | Visit | Drop on version change or departure | Current run |
| Approval and timed notice | Account action owner | Exact attempt or addition | Monotonic timer, viewer replacement, later action or dismissal | Verified result |
| Detachment recovery and local-deletion feedback | Account notifier | Original credential | Exact revocation, then fresh viewer; never migrate feedback | Server outcome and local erasure completion |
| Session rows and pending bulk result | Session list and bulk operation owners respectively | Visit for rows, exact credential for result | Existing return and revocation rules | Server sessions |
| Last successful time | Character activity owner | In-memory session and authority | Forget on authority change or restart | Successful read, never log |
| Masked value, match and confirmation | Assignment view | Single authorized visit | Clear on edits or scope change | Loaded authorized rows and fresh mutation check |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Viewer or roster | No new grants or guessed identities | Viewer reconciliation or page retry | Read only | Pilot sees unavailable or gate |
| Cursor | No mixed page | D2 restart | Read-only prefix rebuild | Pilot sees refreshed order |
| Public names or pictures | Fallback, no permission effect | Later lookup or reopen | Yes, bounded | Pilot sees missing data |
| Local proof or vault | No assertion of local approval | Existing details and recovery | Read only | Pilot sees unavailable state |
| Callback or native completion | Commit may have happened | Check current viewer and roster | No write replay | Pilot sees uncertainty |
| Undo or removal | Hide account immediately on ambiguity | Revoke exact original session | Revoke only | Pilot sees recovery, not earlier data |
| Original computer deletes first | Server can refuse or never receive removal | D6, never reinstall | Only fresh review | Original pilot only |
| Permission read or renewal | Preserve established facts only | New target check and explicit approval | No automatic approval | Pilot sees actionable state |
| Session list or revocation | No effect on roster availability | Preserve existing return, retry and refusal paths | Reads only | Pilot in account page |
| Clipboard or assignment | Never echo the value | Retry copy or review current group | No mutation replay | Current authorized pilot |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Roster ingress, both forms | Every signed-in screen shares four global slots, one per account. 2 KiB envelope, ordered method body only, 256-byte cursor | Reject excess, busy before auth or page work as appropriate | 10 s envelope and 10 s per statement, matching `server/kaname_server/lib/src/esi/member_roster_endpoint.dart:54-73` and `server/kaname_server/lib/src/esi/sso_sessions.dart:156-157` | No queue. Both versions share slots. First page only: explicit busy allows two retries (300–450 ms then 900–1,200 ms), never more than three attempts |
| Snapshot | 50 cards plus main and signer, totals and continuation; summary limits in D3 | Page or summarize. No per-card round trips | Roster budget | At 500 and 5,000 rows, 10 and 100 requests for a full visit. Each scans its own account, with database sort and aggregate work, never a full app download |
| Desktop evidence | Per loaded row, four active local checks, one outstanding per character and run | Pull work from current rows only. No bulk lookup or ID upload | Failed checks leave just that row unavailable. Stop waiting at 10 s, hold slot to settlement | Render the list first. Discard stale work on run change |
| Label resolver | 2,048 type/ID entries, 24 h freshness, 128 pending distinct lookups, four active, one outstanding per key | Evict least recently used, skip overflow, defer failures for 5 min | 15 s per lookup within scheduler budget, release capacity only on settlement | Missing labels rather than an ESI burst; no locks held |
| Label completion | One follow-up per affected batch, at most 50 cards plus main and signer. Up to 128 outstanding references, four references per account | Expire after 30 s, bind to session, release on consumption. At either limit replace only that account’s oldest reference, or decline if it holds none. Wait for already scheduled lookups only | 15 s maximum. Late work may fill the public cache only | No slot held on the roster service, no new lookup from a reference |
| Pictures and cards | One visible card and viewport cache region per rendered item; one portrait and at most two logos per card, fixed-size variants no larger than 128 px | Lazy images, evict via the app image cache, no disk list | Never block account actions on an image | Keep only visited pages until exit, not a widget per unseen character |
| UI paging | One active roster operation, one coalesced refresh and at most two prefixes during D2 replacement | Two reconstruction attempts at most, then manual retry | 30 s per read, ignore late replies | Peak prior prefix plus requested replacement, never an unrequested account download |
| Private completion | Each outcome adds one proof at most. Preserve 128 held outcomes for at most five minutes (`server/kaname_server/lib/src/esi/sso_held_outcomes.dart:133-141,161-173`) | Eviction leads to unknown, not another link | Original attempt deadline and hold | No extra registry or per-link background work |
| Undo | One verifier and deadline per identity, one displayed notice per session | Unknown, stale or used proofs confer no right | **Chosen by Ormy:** server accepts strictly before link time plus five minutes. Notice counts eight active seconds from display, paused while not in front, hovered or focused | Constant storage per identity, no sweep, no extension on recollection |
| Account operations | One active membership action per viewer. A private completion or Undo carries only fixed selectors and bounded proofs | Disable duplicate activation; refuse malformed bodies | Use the account write budget, never infer failure from timeout | Serialize conflicting writes by ordered locks, not whole installation |
| Group list, copy and times | One active assignment page per view, unique loaded rows only, one selection, one last time per observed character in this session | Drop on departure or authority loss, never persist | Copy feedback 2.6 s, no clipboard polling | No directory lookup, no accumulation across sessions |

## Flow & State Gaps (FULL)

- **Concurrent links:** lock account and target as in D5. An idempotent approval neither creates nor extends an Undo right. An intervening main change invalidates every earlier proof on the account even if the old main is restored. Permission work alone does not. Repeated notifications of a held outcome do not restart the notice. Pause for the union of background time, focus and hover. Pressing Undo freezes the notice, not server time. Use one injected clock across issuing, filtering, lookup and post-lock admission (`server/kaname_server/lib/src/esi/sso_sessions.dart:138-148`), plus an injected monotonic presentation timer.
- **Dispatch:** put private collection and Undo on bounded authenticated POST paths within the existing SSO route, not query strings or broadly logged RPC parameters. Preserve origin and credential checks (`server/kaname_server/lib/src/esi/sso_route.dart:236-258,1921-1939`). Recheck a collected target still belongs to this account before offering a stale action. Losing the reply never proves rejection. An unresolved link refreshes the account and permissions. An unresolved detachment uses D6. Neither can publish the old viewer's result on another sign-in.
- **Changing evidence:** a successful read time belongs to one exact actor and target. A removed grant, stale holder or new viewer supersedes every outstanding read and picture or label association for that view. No cache miss can change the contributor set. An older response cannot resurrect a masked match or change the current target.
- **Shutdown:** the link may have committed even if the app never sees a notice. A restart loses the notice, in-memory results and pending presentation state, not committed membership. Preserve existing web recovery and desktop handoff journals. No new native session persistence.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Session-scoped ordered run and restart | Yes | A renamed or renewed alt crosses a boundary silently | An equally safe cheaper version source for every ordering input |
| Retained server snapshot or cross-session cursor | No | Could outlive detachment | Measured scan pressure plus an equivalent privacy fence |
| Private verifier, main generation and one-use admission | Yes | A stale Undo can otherwise detach a later link | A durable per-addition identity with equivalent invalidation |
| Undo by restoring an account or revoking EVE permissions | No | Would undo unrelated access decisions | New owner policy and migration |
| Bulk local hints | No | The server need not know which of a computer’s grants failed | A different approved privacy boundary |
| Public lookup cache and direct pictures | Yes | Inline calls stall the roster and repeated cards duplicate work | EVE contract or privacy changes |
| Second permissions, login or session manager | No | Competing writers race recovery | A new independent authority boundary |
| Hidden assignment match and explicit warning | Yes | Indistinguishable rows can remove the wrong member | Name-based assignment in the next change |
| Retry after possible write | No | The first attempt may have committed | A future idempotent protocol with durable outcomes |

## Risks / Trade-offs

- The ordered fingerprint spends database work to avoid another persistent roster version and missed updates. Keep the per-account query scoped, inspect plans on generated accounts and test work counts, never elapsed-time correctness thresholds.
- Under A the image host sees the requested subjects and client address and may see the web origin. No Kaname secrets go with them. Missing images and missing public labels are acceptable, not a reason to grant access or suppress a card.
- The notice may outlast its absolute server window. Reconcile what is actually known before offering details after a refusal. A retired account and a deleted local permission are not recoverable by Undo.
- A stale device assignment cannot prove active authority. Evaluate local evidence on the original computer and recheck before every operation. This is not a lost-computer reset. A local rejection on a later page will not contribute to the known count until that row loads.

## ADRs

- **In force, constraining this change:** 0003, 0005, 0006, 0007, 0010, 0016, 0017, 0019, 0020 as amended by 0024, 0021, 0022, 0023 and 0024.
- **To record during apply:** a dated exception in ADR 0005 for public portraits and logos, with no change to token ownership or ESI access. No new account rule: Undo is restricted keep-permissions detachment.
