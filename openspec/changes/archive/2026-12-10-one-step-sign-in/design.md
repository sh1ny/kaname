# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | New callback page script, the app's sign-in page, tab channel and server address store, alongside the SSO route, Serverpod's cookie mode, the grant and link writes and the generated clients |
| T2 State (persistent state, caches, 3+ state machine) | yes | Browser cookie state; the attempt gains kind, return address, notice and source session; held outcomes; the gate has confirming, signed out, waiting, sign-out unconfirmed, signed in, no access and unreachable; a stored server address on native |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Several tabs, a callback racing a focus check, concurrent first presses, a callback write racing a sign-out or unlink, and the callback page's wait |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | The `/auth/esi/*` contract changes for the web; the viewer reply gains two fields; the grant and link writes return reasons; a same-origin broadcast message; a new end-by-reference route; a migration adds the session `ref` column |
| T5 Volume (grows without a fixed bound) | no | Attempts, held outcomes and exchanges have fixed caps (`server/kaname_server/lib/src/esi/sso_route.dart:211`, `:309`; held outcomes in Resource Bounds) |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | Session credential transport, CSRF, which session a tab and a callback write act as, and unlink recovery |

TIER: FULL

## Context

- **Web completion today.** `begin` sets a `__Host-kaname-sso` attempt cookie, SameSite=Lax, five-minute Max-Age (`server/kaname_server/lib/src/esi/sso_route.dart:118-119`, `:283`). The callback exchanges the code, verifies the identity, stores it on the attempt and shows "Return to Kaname to finish" (`:292-350`, text at `:341-344`). The app then posts `complete` with its attempt proof, and the browser binding is the cookie again (`:353-372`). Only then are the session, the scoped grant or the link written (`:395-437`), each looking up the source session from the bearer the app sends.
- **Session credential.** `signIn` runs in one transaction and returns null with nothing committed when the proof is stale, the identity is blocked or the proof expires (`server/kaname_server/lib/src/esi/sso_sessions.dart:407-424`, `:449-490`). It creates a 43-character bearer whose digest is stored, with a fixed 24-hour expiry (`:561`), and returns it in the JSON reply (`:575`). The app holds it only in memory (`app/lib/esi_sso/data/connected_account.dart:61-71`) and sends it as `Authorization: Bearer`. A reload loses it.
- **Session lookup is by digest.** Every bearer lookup reduces to `_live(digest: ssoDigest(bearer))` (`server/kaname_server/lib/src/esi/sso_sessions.dart:190-226`, `:280-330`). The grant write passes the bearer to `viewerForRefresh` inside its locked transaction, with the attempt order as the transfer fence (`server/kaname_server/lib/src/esi/server_sso_grants.dart:185-299`); the link rechecks the acting session from the bearer before `MemberAccounts.link` (`server/kaname_server/lib/src/esi/sso_route.dart:390-406`). Both can commit an ownership transfer and still return false, and the link refuses without writing when the character's account holds other characters (`server/kaname_server/lib/src/esi/member_accounts.dart:41-90`).
- **Exact-session checks in the app.** A refresh accepts a viewer only for the same account and character (`app/lib/esi_sso/data/connected_account.dart:78-95`), which cannot tell two sessions of one character apart; today the bearer itself is exact.
- **Unlink recovery.** After an ambiguous unlink the notifier keeps the former session and uses its bearer only to revoke it (`app/lib/esi_sso/logic/account.dart:300-417`); sign-out by digest acknowledges deletion or absence (`server/kaname_server/lib/src/esi/sso_sessions.dart:585-593`). The member-accounts spec requires this ("An ambiguous unlink requires session recovery").
- **Bearer callers in the app.** `connected_account.dart`, `member_account_client.dart`, `call_log_client.dart`, `access_client.dart`, `admin_client.dart` and their notifiers (`account.dart`, `call_log.dart`, `connected_access.dart`, `admin_session_notifier.dart`, `member_roster.dart`) each take a bearer; `member_account_client.dart:20-35` maps 401 and 403 alike to roster denial.
- **RPC authentication.** Serverpod passes the header key to `ServerSso.authenticate` (`server/kaname_server/lib/server.dart:39-40`). `acceptsRpcSession` already refuses streaming sessions for the roster and access endpoints and checks the request's effective origin (`server/kaname_server/lib/src/esi/sso_route.dart:630-665`). Serverpod 4.1.2 (locked in `pubspec.lock`) has its own cookie mode for RPC calls (A2).
- **No logging on SSO routes.** The route is middleware ahead of Serverpod's request handling and runs its work with `enableLogging: false` (`server/kaname_server/lib/src/esi/server_sso.dart:132`). Every route reply carries `Cache-Control: no-store` and `Referrer-Policy: no-referrer` (`server/kaname_server/lib/src/esi/sso_route.dart:718-728`). Caddy listens on plain HTTP behind the operator's TLS proxy, skips logging `/auth/esi/*` and the private API paths, deletes `request>uri` from its log, and does not set `log_credentials` (`deploy/Caddyfile`).
- **App frame and router.** The router's top-level redirect sends `/` to the first visible area and errors to the not-found path (`app/lib/shell/logic/router.dart:46-49`); the shell builder always builds the frame (`:52-57`).
- **Server target.** `main` resolves the server address once from the build's `KANAME_SERVER_URL` define and the page origin (`app/lib/main.dart:37-51`, `app/lib/server/data/server_address.dart`), whose doc comment calls the define a stand-in until a connect flow exists. `AccountNotifier` already rebuilds when the target changes (`app/lib/esi_sso/logic/account.dart:171-184`). The app already depends on `shared_preferences` for the theme choice.
- **Desktop solo.** A desktop app with no server signs in through its own holder with a client ID the pilot registers (`app/lib/esi_sso/data/native_account.dart:68`, `:122-142`); phones have no holder (`app/lib/esi_sso/data/desktop_platform_io.dart:14-16`). R45 is closed by R84: there is no shared client ID.
- **Standing.** The server can read an account's member state (`server/kaname_server/lib/src/affiliation/member_state_reader.dart:102-106`) and this exact viewer's capability summary, which rechecks the session and can answer denied or unavailable (`server/kaname_server/lib/src/access_control/capability_gate.dart:125-171`).
- **Stack tests.** CI's `stack` job builds the web app, starts the Compose stack and runs the `stack`-tagged tests on an Ubuntu runner (`.github/workflows/ci.yml:148-186`). CCP's hosts are fixed in code (`packages/kaname_esi_sso/lib/src/ccp_oauth.dart:76`), so the shipped stack cannot reach a stand-in, and none is added.
- **R82's proof.** R82 removes the app proof needed to *issue* a web session or finish a web write. The design keeps the attempt proof for one thing: the starting tab reading its attempt's held outcome.

## Decisions

### D1: The web session travels only in an HttpOnly cookie, through Serverpod's cookie mode

- **Choice:** On the web the session is the same 43-character credential, issued only as `__Host-kaname-session` (Secure, HttpOnly, SameSite=Strict, Path=/, no Domain, Max-Age = seconds to the session's expiry). RPC calls use Serverpod's cookie mode: the server derives `authCookie` and `allowedOrigins` from the registered callback's origin at startup, and web clients set `cookieAuth`. The `/auth/esi/*` routes read the same cookie under the same checks (D2). Cookie mode is accepted only on HTTP method calls; any streaming session that would authenticate by cookie is refused. Native apps keep the bearer header. A browser sends a cookie to every port of its hostname, so the cookie's boundary is the hostname, not the origin. A production install must therefore serve Kaname on a hostname used only by Kaname; another service on another port of that hostname would receive the session (owner, 2026-12-09). The deploy guide and the web-session spec say so. Plain `http://localhost` stays allowed only for local development, behind the existing opt-in `KANAME_ESI_SSO_ALLOW_LOCAL_HTTP` with the exact `http://localhost` callback (`server/kaname_server/lib/src/esi/server_sso.dart:49-64`).
- **Rejected:** a Kaname-only middleware that copies the cookie into an `Authorization` header before Serverpod sees the request, because it duplicates a reviewed framework path; a readable token in `localStorage`, because any script on the origin could take it.
- **Reversal cost:** medium (the client's credential model and the route contract change together)
- **Important:** yes (binds future changes: the session transport every module's client uses)
- **Chosen by:** user for the HttpOnly same-origin cookie (roadmap M4 exit criteria, R82) and for requiring a dedicated hostname (owner, 2026-12-09); agent for using Serverpod's cookie mode

### D2: Cross-site protection without a stored token

- **Choice:** A cookie authenticates a call only when all of these hold: the cookie is SameSite=Strict; the request carries exactly one `x-serverpod-auth-mode: cookie` header; it carries exactly one `Origin` equal to the install origin; it carries no `Authorization` header; it is not a streaming session. Kaname checks these in `acceptsRpcSession` and in the route, so a missing `Origin` is refused although Serverpod lets it through. A request failing any check is treated as carrying no credential.
- **Rejected:** a per-session synchronizer token, because every call already comes from our own origin as JSON and the token adds state to lose on reload; a double-submit readable cookie, because it adds a script-readable value for the same protection.
- **Reversal cost:** low
- **Important:** yes (security; binds every cookie-authenticated route)
- **Chosen by:** user (owner confirmed the strict cookie, Origin check and custom header, 2026-12-09)

### D3: Every web attempt finishes on the callback, for the session that started it

- **Choice:** For a web attempt, the callback finishes the work after the exchange and verification, while still holding its exchange slot. A sign-in calls `signIn` and sets the session cookie. A permission or add-character attempt needs a live session at `begin`, which is a cookie call (D2, D9); `begin` stores that session's digest on the attempt, never the credential. The callback then runs the existing grant or link write with the stored digest in place of the bearer. To make that possible without a second path, the writes and their rechecks take a `SessionKey` (the digest) instead of the bearer, and the bearer callers digest at the edge. Because every lookup was already `_live(digest: …)`, the lock order, the admission checks, the `viewerForRefresh` transfer fence, the acting-session recheck and `admit()` stay as they are; a session signed out, unlinked or expired before admission fails the recheck and nothing is written. Work admitted before a revocation settles under the existing rules (esi-sso "Connected admissions require a live signing session"). The grant and link writes return a sealed result instead of `bool`: granted or linked; `onAnotherAccount` (refused before any write); `ownershipChanged` (a transfer was recorded, nothing granted or linked); refused. Native attempts keep their typed code and `complete` path unchanged.
- **Rejected:** finishing permission and add-character in the starting tab with its proof (round 2 draft), because the owner chose the server finish (2026-12-09) and a lost write reply could not be reconciled; rechecking the source session by its row ID (round 1 draft), because that bypassed the transfer fence; keeping the Finish button.
- **Reversal cost:** medium
- **Important:** yes (security: which session a write acts as; changes what users see)
- **Chosen by:** user for finishing on the server (owner, 2026-12-09); agent for the digest key and the sealed results

### D4: The attempt keeps kind, return address, notice and source session in memory; settled outcomes are held briefly

- **Choice:** `begin` takes `returnTo` (normalised per the spec) and stores on the in-memory attempt its kind, a random notice value returned to the app, and for permission or link the source session digest. When a web attempt settles, the route moves a held outcome into a table keyed by attempt ID, kept for five minutes after it settles and capped at 128 entries, oldest dropped first; held outcomes do not count against the attempt limits. An attempt that expires unclaimed settles as `ended`. A held outcome is one of `signedIn`, `guest`, `noAccess`, `cancelled`, `failed`, `eveDown`, `ended`, `granted`, `notGranted`, `linked`, `notLinked`, `onAnotherAccount`, `ownershipChanged`, with the character name, and for a sign-in the issued session's `sessionRef` (D9). The route stores the held outcome before it sends the callback reply, so a tab told by the page always finds it. `complete` with the attempt ID and matching proof, and no attempt cookie needed, answers `pending` for a live attempt, the held outcome, or `unknown`. `unknown` is never mapped to "nothing changed": a restart, an eviction or the end of the hold loses the evidence, not the write. Nothing new is persisted.
- **Rejected:** a table for attempts, because attempts live five minutes and a restart already drops them today; holding outcomes only until the attempt's original expiry (round 2), because an attempt that expires has nothing left to hold.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D5: The callback page tells the starting tab by notice; focus is the backup

- **Choice:** The callback page's script is a Dart raw-string constant compiled into the server, so the server image needs no extra file; the server computes its SHA-256 once and serves it inline under `script-src 'sha256-…'`. The page's data (notice, outcome kind, and for a sign-in success the return address) sits in a `<script type="application/json">` block written by a serializer that escapes `<`, `>`, `&`, U+2028 and U+2029 as `\u` sequences; the character name is HTML-escaped text. The script posts `{type: 'kaname-sign-in', notice, outcome}` on the `kaname-sign-in` BroadcastChannel; only the tab holding that notice answers `{type: 'kaname-sign-in-seen', notice}`. The answer is coordination between cooperating tabs of one origin, not proof of who sent it: any listener sees the notice, and the page only uses an answer to decide whether to stay. After a sign-in success with no matching answer within 2 seconds the page writes `{sessionRef, name}` of the issued session under `kaname-landing` in its own tab's `sessionStorage` and then calls `location.replace(returnTo)`; other outcomes never navigate. The app reads and deletes that entry at start, before its first viewer check. If the viewer reports the same reference, the page opens signed in with "Signed in as" the name. If it reports another session, the landing is not presented as that sign-in: the tab shows the session the viewer reports with the notice "Another sign-in in this browser replaced it", and with no session it shows the not-confirmed words. `sessionStorage` is per tab and survives a same-origin `location.replace`, so no other tab reads the entry. In the app, a message (matching or not) or a focus makes a waiting tab check: one check at a time, and a message or focus during a check sets a flag that runs exactly one more check after it. The automatic path has no cooldown and no polling. The check asks the server (D4) and acts only on its answer.
- **Rejected:** the waiting tab polling the viewer (load and slower pickup); `localStorage` events (older API, writes to storage); a separate script file read at start (round 2), because the server image ships only the compiled bundle (`deploy/server.Dockerfile:87-89`); the issued reference in the return address's query (it would reach history and the address bar).
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user for the message from the EVE tab with focus as backup (owner, 2026-12-09); agent for the mechanics

### D6: The gate lives in the router and builds no area page while signed out

- **Choice:** The gate's state is a projection of the existing `AccountNotifier`, which stays the only owner of the connected session. The router takes it as a `refreshListenable`. While the gate is not signed in, the top-level redirect returns null, so `/` and unknown paths keep their address, and both the shell builder and the router's `errorBuilder` return the sign-in, waiting, sign-out-unconfirmed, no-access or unreachable page in place of `AppFrame`, which therefore never mounts its navigator or branch pages. When the gate becomes signed in, the router refreshes: `/` redirects to the first visible area and an unknown path goes to not-found, as today. The gate applies on the web always and on desktop and phone whenever the target is `ConfiguredServer` or `InvalidServer`; `NoServer` keeps today's frame and the desktop's own sign-in in Settings. A native typed-code sign-in runs on the sign-in page itself, since Settings is not reachable there. Before sign-in the status bar and Settings → Server are not built, so a server that does not answer shows as the gate's unreachable page with Try again, driven by the viewer check; the health check's status bar and Check again appear once the frame is shown. The app-server-connection delta restates its startup scenario for this. The gate page watches `serverStatusProvider`, as the status indicator does once the frame shows (`app/lib/server/ui/server_indicator.dart:10-22`), so the first health check still starts at app start with the frame unmounted. On Change, the provider rebuilds for the new target: a check in flight for the old target is dropped (D11) and one check starts for the new target, so single-flight holds per target. On a desktop app, the no-access page also offers Return whenever the account section would (`app/lib/esi_sso/ui/esi_account_section.dart:60-75`, `:201-205`): the same `returnDesktop` call with the server's existing signer, device proof, generation and parking checks (`server/kaname_server/lib/src/esi/sso_handoff.dart:326-360`), so a desktop holding a reservation is never stuck behind the no-access page.
- **Rejected:** a gate widget above `MaterialApp.router` (the redirect for `/` and unknown paths would still change the address); a redirect to a `/sign-in` path with a `from` parameter (changes the address and carries the return address in the URL); a second notifier with its own authority over the session.
- **Reversal cost:** medium
- **Important:** yes (binds future changes: every module page sits behind it)
- **Chosen by:** user for which apps are gated (owner, 2026-12-09); agent for the router placement

### D7: The viewer reply carries the account's standing, as presentation only

- **Choice:** The viewer reply gains `standing`: `member`, `guest` or `noAccess`. The route does not read member state itself: the privacy boundary check (`tools/kaname_tools/test/esi_call_log_boundary_test.dart:97-120`) keeps `MemberStateReader` to its listed owners. A new `SessionStanding` read in `capability_gate.dart`, which already owns both reads, takes a `SessionKey`, reads the capability summary for that exact session and then the member state, and returns standing, denied or unavailable. The boundary test's owner list does not change. After the viewer transaction, the route calls it. A summary that answers denied means the session ended between the reads, and the reply is the ordinary 401. Either read unavailable makes the reply 503, and the gate shows the unreachable page with Try again. `noAccess` means member state none and no capability in the summary. The two reads can straddle a policy change; standing then lags by one check, which is acceptable because it only chooses a page and every call is authorized on its own. A reply without the field is accepted only from a native app's server of an older version and reads as `member`; on the web, where app and server ship together, a missing, unknown or mistyped value is malformed and reads as unavailable. The callback computes standing the same way for a sign-in outcome. If it is unavailable there, the outcome is plain `signedIn`: the callback page says "Signed in as" the name without the no-access or guest words, and the tab's viewer check decides the page. The spec says the callback page names no access only when it knows the standing.
- **Rejected:** the app reading the roster and access calls itself (two more calls at every start); reading standing inside the viewer transaction (the capability gate opens its own transaction, and standing is not an authorization).
- **Reversal cost:** low
- **Important:** yes (changes the viewer contract)
- **Chosen by:** agent

### D8: The app's credential is a sealed type, and every client is built from it

- **Choice:** `ConnectedSession` holds a `SessionCredential`: `BearerCredential(token)` on native or `BrowserCookieCredential(sessionRef)` on the web. One factory builds every route client and generated client from it: a bearer sets `authKeyProvider`; the cookie sets `cookieAuth`, sends no auth header and sends `x-kaname-session` (D9). `bearerFor` goes away, and each caller listed in Context switches to the factory. Refusal handling is the same everywhere: a 409 `sessionChanged` or a 401 sends the session to `AccountNotifier.checkSession`, which checks the viewer and adopts what it reports; a 403 is a capability refusal shown by the caller and never touches the session. Results of calls made before the check are dropped by the notifier's epoch. `member_account_client` stops mapping 401 to roster denial, and `member_roster` reads through the notifier's current session instead of holding its own.
- **Stale sessions on the dispatch path:** a null `session.authenticated` does not always reach the app as 401: static-data admin and call history return a typed denial (`server/kaname_server/lib/src/static_data/static_data_admin_endpoint.dart:19-63`, `server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart:55-65`, `:109-115`). So the stale-session answer is given before dispatch. The SSO middleware, which already runs ahead of Serverpod's request handling, checks every cookie-mode RPC request that carries a session cookie: a `x-kaname-session` that does not match the cookie's reference gets 409 `sessionChanged`, and a cookie whose session is gone or expired gets 401. A cookie-mode request that names a session in `x-kaname-session` but carries no session cookie also gets 401: the cookie was cleared or expired, which is session loss. A cookie-mode request with neither passes through, so public reads keep working without sign-in. The reference comparison is pure computation and runs first; the liveness lookup is the only database work, and it runs in a middleware registered after the roster and access admission guards (`server/kaname_server/lib/server.dart:121-122`), so for roster and access it never runs ahead of the limits that protect authentication's database work, and it uses the same statement budgets authentication uses for those two (`server/kaname_server/lib/src/esi/sso_sessions.dart:154-172`). The ingress guards pass other endpoints through: for call history and static-data admin the lookup runs with the default budget before the endpoint takes its own slots or work tokens, as authentication already does today. Endpoints keep their typed denials for capability refusals. A session that ends between the middleware's check and `authenticate` gets one typed denial; the next call gets the 401.
- **Rejected:** a null bearer meaning "cookie", because a null already means "no session for this origin" in several call sites (`app/lib/esi_sso/logic/account.dart:153`, `:309`, among others).
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D9: A tab names the session it shows; sign-out and recovery end exactly that session

- **Choice:** The viewer reply gains `sessionRef`: the first 32 hex characters of SHA-256 over a fixed label and the stored session digest. It cannot be turned back into the credential, cannot authenticate a call, and is given only in that session's own viewer reply and held outcome. The session row stores it in a new nullable `ref` column with a unique index, written at sign-in; rows from before the migration keep it NULL, which costs nothing, because every cookie session is issued after it, and a NULL never equals a supplied value. The web app sends it as `x-kaname-session` on every cookie call except the viewer check. The route and `ServerSso.authenticate` compare it with the cookie's session, including a cookie whose row is gone, and on a mismatch change nothing (D8 answers 409 `sessionChanged` before dispatch).
- **Ending a session by reference (owner, 2026-12-09):** web sign-out and web unlink recovery use one route, `POST /auth/esi/session/end` with the reference, under D2's Origin and marker checks and with no cookie required. Before any database work the route requires exactly one `sessionRef` field holding exactly 32 lowercase hex characters, and answers 400 otherwise; an empty, missing, repeated or malformed value never reaches a query. It then deletes the row whose non-NULL `ref` equals it, so a legacy row is never matched. The delete runs with `SET LOCAL lock_timeout = '5s'`, since it may wait on an unlink's row lock; a timeout, like any database failure, answers 503 `retry`, which the tab treats as inconclusive and never as `ended`. The delete takes that row's lock, the same lock an unlink takes on its exact acting session (`server/kaname_server/lib/src/esi/member_accounts.dart:220-237`), so an unlink admitted under the session settles first, and a later one fails its recheck. The route answers `ended` whether it deleted the row or found none, because either way that session can no longer act, and it clears the session cookie only when the request's cookie names the same session. The reference's only power is ending its own session, which only its own tab is ever told. Native apps keep sign-out and recovery by bearer.
- **Retry until confirmed:** a sign-out or recovery with no reply, or with a transport, database or unavailable reply, keeps the tab in its unconfirmed state with the reference. The tab retries on Sign out again or Try again, on focus, on the browser's online event, and on its own after 2, 4, 8, 16, 32 and then every 60 seconds on the notifier's injected clock, until the server answers `ended`. While unconfirmed, the tab does not adopt that session from a viewer check. After an ambiguous unlink, recovery takes precedence over D8's session check while its marker is present: a 401, a 409, a missing cookie or an inconclusive viewer reply proves nothing and recovery keeps going; only a definitive unlink result or `ended` ends it. After `ended` the tab runs a fresh viewer check and resumes the roster and own history only for the session that check confirms, whether a replacement another tab signed in or a new sign-in; with no session it shows the sign-in page. If writing the marker fails, the unlink is not sent and the tab shows the fixed failure words. A reload forgets the sign-out state and shows what the cookie holds, which is then the truth; unlink recovery's marker, holding the session's reference, is written to `sessionStorage` before the unlink request is sent and removed only on a definitive unlink result or `ended`, so a reload at any point after the press, even before any reply, resumes recovery and withholds the roster and own history.
- **The clearing reply:** the reference decides which session the server ends; it does not order the clearing reply against a later cookie. If another tab signs in after this request's cookie was read and before its reply lands, the reply clears the newer cookie; that tab's next call gets 401, it shows the sign-in page and the pilot signs in again. Nothing acts as the wrong session.
- **Rejected:** comparing account and character only (cannot tell two sessions of one character apart); a per-tab cookie name (cookies are browser-wide); accepting "the cookie is gone or replaced" as absence (round 3: an unlink under the old session could still be pending when a new session reads the pre-unlink roster; the owner chose the exact guarantee); keeping the bearer readable to script for recovery.
- **Reversal cost:** low
- **Important:** yes (security: which identity a call acts as; amends member-accounts recovery for the web)
- **Chosen by:** user for exact web recovery through a route keyed by the reference and retrying until confirmed (owner, 2026-12-09); agent for the reference and the retry schedule

### D10: The press opens the tab; the attempt cookie binds a browser

- **Choice:** The button's handler calls `window.open('about:blank', '_blank')` during the press, sets the new window's `opener` to null, then calls `begin`. On success it sets that window's location to the authorization URL; on refusal or a network failure it closes the window and shows the fixed message. If the browser returns no window, the waiting note's "Open EVE Online" link opens the same authorization URL. The attempt cookie becomes a browser value: `begin` reuses a live value the request carries and refreshes its Max-Age, or issues a new one; each attempt stores the value's digest. Callbacks never clear it. Two attempts of one browser therefore both pass the browser check, and nothing orders replies against each other. The one race left is two first presses with no cookie whose replies cross: the browser keeps one value, and the other attempt's callback is refused. A callback whose browser value does not match is refused before the attempt is claimed (`server/kaname_server/lib/src/esi/sso_route.dart:292-305`), so it exchanges nothing and does not use the attempt up. A crossed first press and a forwarded link look the same to the server, and both stay refused. The attempt stays live: its own browser can still finish it, and if none does it expires and settles as `ended`. Cancel in the starting tab only hides the waiting note; it never cancels the attempt on the server. For a permission or add-character attempt the tab keeps the attempt record in memory until it reads an outcome, so a later message or focus check still reads it and D12 drives the refresh; the epoch advance drops any old roster page still in flight. A viewer reply with the same session and standing is therefore never what reveals a link. The record ends with the outcome, which at worst is `unknown` five minutes after the attempt settles. A sign-in attempt is found by the viewer check, so its record is dropped on Cancel.
- **Rejected:** awaiting `begin` before `window.open` (browsers can refuse an open that follows a network wait); one live web attempt per browser with conditional cookie clearing (round 2), because a reply cannot know which cookie the browser holds when it applies.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** agent

### D11: A native app stores the server address chosen with Change

- **Choice:** `serverTargetProvider` becomes a notifier. On native it reads a stored address from `shared_preferences` and falls back to the build's define. On the web it keeps today's resolution unchanged, the page origin or, in a debug web build, a non-empty define (`app/lib/server/data/server_address.dart:42-43`); the web never reads storage and Change is not shown. Change validates with `ServerAddress`'s existing rules, stores the address, and replaces the target at once. `AccountNotifier` already rebuilds on a target change. The health client is built today once from the startup target (`app/lib/main.dart:46-51`): `serverHealthProvider` becomes derived from the current target, and `ServerStatusNotifier` tags each run with the target it started for and drops a reply whose target is no longer current. Change refuses an empty address, so a connected app cannot drop to no server; a no-server build still connects through its define until M4b's connect flow. Sign-in stays disabled with a fixed line when the target is not secure (`https`, or `http://localhost`), as `ConnectedAccount.secure` already decides.
- **Rejected:** a server field in Settings (Settings is behind the gate for a connected app); clearing to no server from the sign-in page (solo entry is M4b's design).
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user for Change on the native sign-in page (owner, 2026-12-09); agent for storage and the empty-address rule

### D12: A write outcome refreshes what it may have changed, and is announced only to the session that started it

- **Choice:** When the starting tab presses for a permission or add-character attempt, it records the `sessionRef` it shows and its membership epoch with the attempt. On the outcome the tab acts by kind:

  | Outcome | Membership epoch, roster cursors, own history | Holder and permissions | Words |
  |---|---|---|---|
  | `linked` | advanced, cleared | reloaded | added |
  | `ownershipChanged` | advanced, cleared | reloaded | not added / not granted, ownership changed |
  | `granted` | unchanged | reloaded | granted |
  | `unknown` for add-character | advanced, cleared | reloaded | couldn't confirm, reloaded |
  | `unknown` for a permission (the callback may have recorded a transfer, `server/kaname_server/lib/src/esi/server_sso_grants.dart:201-246`) | advanced, cleared | reloaded | couldn't confirm, reloaded |
  | `notLinked`, `notGranted`, `onAnotherAccount`, `cancelled`, `failed`, `eveDown`, `ended` | unchanged | unchanged | their own words |

  The refresh runs for whatever session the viewer check confirms, since a reload is harmless. When it confirms no session, as after a permission's transfer deletes the starting session, the tab shows sign-in with no words (owner, pre-ship F7). The words are shown only while the tab still shows the recorded `sessionRef` and the epoch has not moved past the recorded one for another reason; otherwise the tab drops them and runs a session check. The server write stays bound to the digest `begin` stored (D3). "Already on another account" belongs to add-character only: a permission attempt never returns it.
- **Rejected:** refreshing only on `linked` (round 3 finding: `ownershipChanged` and `unknown` can change membership too); announcing any outcome the tab hears (a late outcome for A would show under B).
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Shared client ID (strategy R45, closed by R84) | None; every install registers its own EVE app (R84) | One shared client ID; a CCP terms reading | low | yes | user |
| S2 | Gate coverage | Web always; native with a server, naming it with Change; native without a server keeps today's frame | Gate every app with a local sign-in page | low | yes | user |
| S3 | Permission and add-character on the web (strategy R82) | Finish on the server's callback | Finish in the starting tab; keep Finish | medium | yes | user |
| S4 | Guest and no access | Guest notice; no-access page says to ask the admin | Contact setting; stored reason | low | yes | user |
| S5 | Session length | Keep 24 hours; longer in `account-and-characters` | 30 days renewing; 7 days | low | yes | user |
| S6 | Cookie boundary | A production install needs a hostname used only by Kaname; `localhost` for local development only | Port separation; a warning only | low | yes | user |
| S7 | Web unlink recovery | Exact: end the old session by its reference under its lock; retry until confirmed | Browser-only absence | low | yes | user |
| D1 | Web session transport | HttpOnly `__Host-` cookie through Serverpod's cookie mode, HTTP calls only | Header-copy middleware; localStorage token | medium | yes | user (cookie), agent (mode) |
| D2 | CSRF | Strict cookie + one marker + one exact Origin, no bearer alongside | Synchronizer token; double-submit cookie | low | yes | user |
| D3 | Callback writes | Every web attempt on the callback; writes keyed by the stored session digest; sealed results | Starting-tab finish; recheck by row ID | medium | yes | user (server finish), agent (mechanism) |
| D4 | Attempt data | In memory; held outcomes 5 min after settling; `unknown` is not "nothing changed" | Attempt table; hold until original expiry | low | no | agent |
| D5 | Tab notice | BroadcastChannel by notice + focus; single-flight check with one rerun; script compiled in | Viewer polling; localStorage; script file | low | yes | user (message + focus), agent (mechanics) |
| D6 | Gate placement | In the router; frame not built while signed out | Gate above the router; `/sign-in` redirect | medium | yes | user (coverage), agent (placement) |
| D7 | Standing | `standing` in the viewer reply from an exact-session reader in the capability gate, presentation only; denied → 401; unavailable → 503 | App reads roster and access; route reads member state | low | yes | agent |
| D8 | App credential | Sealed `SessionCredential`; one client factory; stale cookie answered 409/401 before dispatch; 401/409 → session check, 403 → refusal | Null bearer means cookie | low | no | agent |
| D9 | Stale tabs, sign-out, recovery | `sessionRef` on every cookie call; 409 on mismatch; one end-by-reference route under the session's lock; retry until `ended` | Account and character check; absence from the browser | low | yes | user (exact recovery), agent (mechanism) |
| D10 | Opening EVE | Open on the press; attempt cookie binds the browser and is reused | Open after `begin`; one attempt per browser | low | yes | agent |
| D11 | Native server address | Stored over the define; Change on the sign-in page; no empty address; web resolution unchanged; health follows the target | Settings field; clear to no server | low | yes | user (Change), agent (storage) |
| D12 | Write outcomes in the tab | Refresh by outcome kind; words only for the recorded session and epoch | Refresh on `linked` only | low | no | agent |

## Owner answers after round 3

Round 3 of the design review returned REVISE. The owner answered on 2026-12-09:

1. **Review limit:** fix both critical findings and all moderate ones, then run review round 4.
2. **Dedicated hostname:** production installs serve Kaname on a hostname used only by Kaname; port separation is not enough; plain `localhost` stays allowed for local development (D1, C11).
3. **Web unlink recovery:** keep the exact guarantee through a route keyed by the old session's reference, and retry a lost sign-out acknowledgment until the server confirms (D9).

## Assumptions

- **A1:** Browsers keep a SameSite=Strict cookie set on the response to EVE's cross-site redirect and send it on the app's later same-origin requests; Chrome accepts `__Host-` Secure cookies on `http://localhost`; a window opened during a press and navigated after a network wait is not blocked. Browser behaviour, so not provable in code; checked by the browser check in CI in Chrome, and by the owner's walk (M4 step 1) in their own browser. Depends on it: D1, D2, D10.
- **A2:** Serverpod 4.1.2 takes the RPC auth key from a configured auth cookie when the request carries `x-serverpod-auth-mode: cookie`, after refusing an `Origin` outside `allowedOrigins`; a request with no `Origin` is not refused; the web client's `cookieAuth` sets the marker header. Checked in the locked package source (`serverpod/lib/src/server/server.dart`, around lines 342-352 and 538-561; `serverpod_client/lib/src/cookie_auth.dart`, around lines 33-40), outside this repository. Depends on it: D1, D2.
- **A3:** Serverpod applies `configOverride` to its config before it starts, `ServerpodConfig.copyWith` accepts `allowedOrigins` and `authCookie`, and cookie names are checked only against RFC 6265 separators. Checked in the locked package source (`serverpod/lib/src/server/serverpod.dart` around line 598; `serverpod_shared/lib/src/config.dart` around lines 393-416 and 1286-1288). If an upgrade changes it, the fallback is Serverpod's environment settings plus a startup check against the registered origin. Depends on it: D1.
- **A4:** Caddy writes `Cookie`, `Set-Cookie` and `Authorization` as redacted in its logs unless `log_credentials` is set (Caddy's global options documentation). The stack test checks the result in Caddy's actual log output. Depends on it: the esi-sso scenario "The proxy logs no cookie".

## Carried constraints

- **C1:** On the web, the Kaname session is only in the HttpOnly `__Host-kaname-session` cookie; no reply body, page or URL carries it, and native apps keep the bearer. Kind: invariant. Destination: ADR 0023
- **C2:** A cookie authenticates only an HTTP call with one marker header, one exact install `Origin` and no bearer; a missing `Origin` is refused for cookie mode even though Serverpod allows it. Kind: invariant. Destination: spec: specs/web-session/spec.md → Requirement: Cookie-authenticated calls are refused from other sites
- **C3:** Sign-in and linking request identity only; scopes come only from a separate permission request. Kind: invariant. Destination: ADR 0023
- **C4:** The return address is only the server-normalised value stored with the attempt. Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/esi/sso_route.dart SsoRoute
- **C5:** The callback page's message carries no secret; a receiver asks the server for its attempt's outcome before showing any result. Kind: invariant. Destination: doc comment: app/lib/esi_sso/data/sign_in_channel.dart SignInChannel
- **C6:** The 24-hour session and the list of signed-in browsers belong to `account-and-characters`. Kind: deliberate gap. Destination: doc comment: server/kaname_server/lib/src/esi/sso_sessions.dart SsoSessions.signIn
- **C7:** A desktop or phone app with no server skips the gate and has no way to add one until M4b's connect flow. Kind: deliberate gap. Destination: doc comment: app/lib/shell/logic/router.dart buildRouter
- **C8:** `sessionRef` is derived from the session digest, never authenticates a call and is given only to its own session; its one power is ending that session. A cookie call naming another session changes nothing. Kind: invariant. Destination: ADR 0023
- **C9:** A callback write acts only as the session whose digest `begin` stored, through the same locked write a native completion uses. Kind: invariant. Destination: ADR 0023
- **C10:** No proxy logs cookies, the `x-kaname-session` header or the callback URI. The shipped Caddyfile's log filter deletes `request>uri`, `request>headers>Cookie` and `request>headers>X-Kaname-Session` in every log, including the runtime error log a 502 reaches; the outer TLS proxy is the operator's duty. Kind: invariant. Destination: doc: deploy/README.md; config: deploy/Caddyfile
- **C11:** A production install serves Kaname on a hostname used only by Kaname; port separation is not enough; `http://localhost` is for local development only. Kind: invariant. Destination: spec: specs/web-session/spec.md → Requirement: The session cookie is HttpOnly and same-origin; doc: deploy/README.md

## Diagrams (FULL)

```mermaid
sequenceDiagram
  participant T1 as Starting tab
  participant S as Kaname server
  participant T2 as New tab (EVE, then callback)
  T1->>T2: window.open(about:blank) on the press
  T1->>S: POST /auth/esi/begin {kind, returnTo} (Origin, marker)
  S-->>T1: attemptId, notice, authorizationUrl + attempt cookie (reused or new)
  T1->>T2: location = authorizationUrl
  T1->>T1: waiting note
  T2->>S: GET /auth/esi/callback?code&state (attempt cookie)
  S->>S: claim, exchange, verify, signIn (one transaction), standing
  S->>S: held outcome {signedIn, name, sessionRef}
  S-->>T2: closing page + Set-Cookie session (Strict, HttpOnly)
  T2-->>T1: BroadcastChannel {notice, outcome}
  T1-->>T2: {seen, notice}
  T1->>S: POST /auth/esi/complete {attemptId, proof}
  S-->>T1: held outcome
  T1->>S: POST /auth/esi/viewer (cookie, Origin, marker)
  S-->>T1: viewer + standing + sessionRef
  T1->>T1: frame at the same address; notice only if sessionRef matches
  Note over T2: no matching answer in 2 s → sessionStorage kaname-landing {sessionRef, name}, then location.replace(returnTo)
```

```mermaid
sequenceDiagram
  participant T1 as Starting tab (signed in)
  participant S as Kaname server
  participant T2 as New tab
  T1->>S: begin {link or scoped} (cookie, Origin, marker, sessionRef)
  S->>S: store source session digest on the attempt
  S-->>T1: attemptId, notice, authorizationUrl + attempt cookie
  T2->>S: callback (attempt cookie; Strict session cookie not sent)
  S->>S: exchange, verify, then link or activate keyed by the stored digest: same locks, fence, admit()
  S->>S: held outcome
  S-->>T2: page: added / granted / not added / on another account
  T2-->>T1: BroadcastChannel {notice, outcome}
  T1->>S: complete {attemptId, proof}
  S-->>T1: held outcome
  T1->>T1: refresh by outcome kind (D12); words only if sessionRef and epoch still match
```

```mermaid
stateDiagram-v2
  [*] --> Confirming
  Confirming --> SignedOut: viewer says sign-in required
  Confirming --> SignedIn: viewer ok
  Confirming --> NoAccess: viewer ok, standing noAccess
  Confirming --> Unreachable: viewer unavailable or malformed
  Unreachable --> Confirming: Try again or focus
  SignedOut --> Waiting: press, begin ok
  SignedOut --> SignedOut: press, begin refused (tab closed, message)
  Waiting --> SignedOut: cancel, or outcome cancelled, failed, eveDown, ended
  Waiting --> Confirming: outcome signedIn, guest, noAccess or unknown
  SignedOut --> Confirming: message or focus
  SignedIn --> Confirming: sessionChanged or 401
  SignedIn --> SignOutUnconfirmed: sign-out reply lost
  SignOutUnconfirmed --> SignOutUnconfirmed: retry (button, focus, online, backoff)
  SignOutUnconfirmed --> Confirming: server answers ended
  SignedIn --> Confirming: sign-out answers ended
  NoAccess --> Confirming: sign-out answers ended
```

```mermaid
flowchart LR
  App[Web app] -- cookie + marker + Origin + sessionRef --> Caddy
  Caddy --> Route[SsoRoute /auth/esi/*]
  Caddy --> RPC[Serverpod RPC, cookie mode]
  RPC --> Accept[acceptsRpcSession]
  Accept --> Auth[ServerSso.authenticate + sessionRef check]
  Route --> Sessions[SsoSessions]
  Auth --> Sessions
  Route --> Grants[ServerSsoGrants, keyed by SessionKey]
  Route --> Members[MemberAccounts, keyed by SessionKey]
  Route --> Standing[SessionStanding in CapabilityGate]
  Route --> Held[Held outcomes]
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Session row, digest and `ref` | `SsoSessions` | 24 h from sign-in | Sign-out, unlink, transfer, expiry | Postgres |
| Session cookie | Server via Set-Cookie (callback sets; ending the session it names clears) | Until the session's expiry | Cleared on sign-out; an expired or revoked one is ignored | Postgres row; the cookie is a copy of the credential |
| Attempt cookie (browser value) | Server | 5 min from the last `begin` | Expires on its own; never cleared by a callback | Digest on each attempt |
| Attempt (kind, return address, notice, browser digest, source session digest, identity) | `SsoRoute` | 5 min, or until it settles | Moved to held outcomes on settle or expiry; lost on restart | Server memory |
| Held outcome | `SsoRoute` | 5 min after settling | Dropped at the end of the hold, at the 128 cap oldest first, or on restart | Server memory |
| App session and gate state, including sign-out-unconfirmed | `AccountNotifier`; the gate is a projection | Tab lifetime | Viewer check on start, message, focus, 401, `sessionChanged`, sign-out | Server viewer reply |
| Stored server address | `ServerTargetNotifier` (native) | Until changed | Change on the sign-in page | `shared_preferences` |
| Broadcast message | Callback page | One post | None; receivers ask the server | None (a hint) |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Callback before `signIn` commits | Transaction rolls back; no session, no cookie | Pilot presses the button again | Yes | Pilot: failed words in both tabs |
| Callback after commit, reply lost | Session row exists, cookie not set; held outcome says signed in | Starting tab gets signedIn, the viewer finds no matching session, it shows "couldn't confirm"; the orphan session expires in 24 h | Yes | Pilot |
| Grant or link write commits, callback reply lost | Write committed; held outcome records it | Starting tab reads the held outcome, advances the membership epoch, reloads account views | Yes (the attempt is spent) | Pilot |
| Server restart or held outcome dropped | Evidence gone; the write may or may not have committed | Tab hears `unknown`: for sign-in it shows what the viewer reports or "couldn't confirm"; for a write it says it couldn't confirm and reloads account, roster and permission views; nothing is replayed | Yes | Pilot |
| CCP exchange or JWKS down | No session, no write | Pilot tries later | Yes | Pilot: EVE-down words |
| Message lost or BroadcastChannel missing | Starting tab not told | Focus checks; a sign-in's EVE tab navigates after 2 s and its landing is checked against the issued reference | Yes | Nobody needs to |
| Message during an in-flight check | Would be lost behind the check | Rerun flag runs one more check | Yes | Nobody needs to |
| Viewer or standing read unavailable | Gate cannot decide | Unreachable page with Try again; focus retries | Yes | Pilot |
| Sign-out reply lost | Server session may live | Sign-out-unconfirmed page with Sign out again; retried on focus, online and a backoff until `ended`; the same session is not re-adopted in this tab | Yes | Pilot |
| Unlink reply lost (web) | Unlink may have committed | Recovery ends the former session by its reference under its lock; retried until `ended`; views stay withheld until then and resume only for the session a following viewer check confirms | Yes | Pilot |
| `window.open` refused even on the press | No new tab | "Open EVE Online" link in the waiting note | Yes | Pilot |
| Stored server address unreadable | No stored value | Falls back to the define; Change can store again | Yes | Pilot |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Live attempts | 128 global, 4 per client (unchanged) | Busy reply | 5 min expiry | Same caps |
| Held outcomes | 128 entries | Oldest dropped; its tab then hears `unknown` | 5 min after settling | Same cap |
| Concurrent code exchanges and callback writes | 8 (unchanged); a slot is held until the write settles | Busy page; attempt stays unclaimed | CCP client timeouts (unchanged); the write's proof deadline | Same cap |
| Return address | JSON encoding ≤ 1,024 UTF-8 bytes | Server stores `/`; the app sends `/` | — | — |
| Begin body | 2,048 bytes (unchanged, `server/kaname_server/lib/src/esi/sso_route.dart:156-158`); the address limit keeps a maximal body under it | 400 | 10 s read | — |
| Callback page wait | One 2 s timer per sign-in page | — | 2 s | — |
| Tab checks | One in flight plus one queued rerun | Further triggers fold into the rerun | — | — |

## Flow & State Gaps (FULL)

- **Two signed-out tabs, one sign-in:** both hear the message; only the starter answers; the other checks on its own focus and opens its own address after the viewer check.
- **Two tabs both start attempts:** both attempts carry the same browser value and finish on their own. If both were first presses, at most one callback passes; the other settles as `ended`.
- **Cancel, then approve anyway:** the attempt is live, the callback signs in, no tab answers, the EVE tab opens the return address signed in; the cancelled tab finds the session on focus.
- **Another tab signs in while a tab is signed in:** the cookie now names the new session; the first tab's next call gets `sessionChanged`, it checks the viewer and shows the new session (D9).
- **Forwarded callback link in another browser:** no attempt cookie, refused before the claim and any exchange; failure page. The attempt stays live for its own browser.
- **EVE tab lands after another sign-in replaced the cookie:** the landing entry names the issued session; the viewer reports another, so the tab shows that session with "Another sign-in in this browser replaced it" and never "Signed in as" the first character.
- **Message arrives while the tab is still confirming at start:** the rerun flag runs one more check after the first viewer check.
- **Add-character callback after the source session signed out:** the write's recheck finds no live session; nothing is linked; "wasn't added".
- **Reload while waiting:** the tab forgets its attempt and starts at Confirming; the viewer finds any session the callback set.
- **Reload while sign-out is unconfirmed:** the tab shows whatever session the cookie holds; the session is real until the server ends it.
- **Native app changes server while a native attempt waits:** the target change rebuilds `AccountNotifier`, which drops the attempt as it does today.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Required single `Origin`, single marker, no bearer on cookie calls | Yes | Serverpod lets a missing Origin through; CSRF on a security boundary | — |
| CSP hash for the one inline script and an HTML-safe data block | Yes | The callback page is the most sensitive page on the origin | — |
| Notice per attempt | Yes | Ties answers and outcomes to the tab that started the attempt | — |
| Held outcomes | Yes | A missed message must not hide a cancellation, failure or committed write | — |
| `sessionRef` on cookie calls and in held sign-in outcomes | Yes | A stale tab must never act as, or announce, a session it does not show | — |
| `SessionKey` digest for callback writes | Yes | The callback has no session cookie; the write must keep its locks and fence | — |
| End-by-reference route under the session's row lock | Yes | Without it a replaced or missing cookie leaves an unlink's ordering unproved (owner chose the exact guarantee) | — |
| Automatic retry of an unconfirmed sign-out or recovery | Yes | The owner asked for retries until the server confirms | — |
| Synchronizer CSRF token | No | Origin and marker cover our same-origin JSON calls (D2) | A route that must accept a non-JSON or cross-origin request |
| Broadcast on sign-out to other tabs | No | Other tabs find out on their next call or check | Owner asks for instant sign-out across tabs |
| Attempt persistence across restart | No | Five-minute attempts; `unknown` is reported honestly | Frequent restarts during sign-in |
| Revoking older sessions on a new sign-in | No | Not a guarantee today; the signed-in browsers list comes in `account-and-characters` | — |
| A CCP stand-in in the shipped stack | No | CCP's hosts are fixed in code; an issuer switch would be a production risk | — |

## Risks / Trade-offs

- [A sign-out reply delayed past a newer sign-in in another tab clears the newer cookie] → the reference check decides only which session the server revokes, not which cookie the reply clears. The other tab then gets 401 and shows the sign-in page; nothing acts as the wrong session, and the pilot signs in again. A lost sign-out reply leaves the old session live until the pilot signs out again or it expires.
- [The Strict cookie is not sent on the first page load from a chat link] → the app's HTML is static and every authenticated call is a same-origin fetch, which sends it (A1).
- [Older web builds still expect `complete` to return a session] → the web app and server ship from one stack; a cached old app gets an outcome reply it does not know, shows its fixed failure, and a reload fixes it.
- [A leaked `sessionRef` lets its holder end that session] → it is only in that session's own replies and is kept out of logs (C10, stack test); ending a session is the least harmful power, and the reference cannot read or act.
- [Another service on the same hostname] → would receive the cookie; a dedicated hostname is a deployment requirement (C11).
- [Standing read across two reads] → can lag one policy change; it only picks a page.

## ADRs

- **In force, constraining this change:** 0005 (run modes and one token holder), 0006 (privacy, its login-scopes rule is superseded in part), 0017 (holder handoff), 0020 (character ownership: transfer, absorption and lock order; supersedes 0019), 0021 (member state), 0022 (account capabilities).
- **To record during apply:** 0023 "Identity-only sign-in and the web session cookie": supersedes ADR 0006's sentence that a login asks for the scopes the enabled modules need; sign-in and linking ask for identity only; the web session lives only in an HttpOnly cookie, native apps keep the bearer; a cookie call names its session by a non-secret reference; a web callback write acts as the session `begin` stored, by digest, through the native write path. The same task updates the ADR index in `openspec/architecture.md`.

## Tests

| What | Layer | Where |
|---|---|---|
| Callback finishes sign-in, sets the Strict HttpOnly `__Host-` session cookie with Max-Age ≤ session, leaves the attempt cookie, page has no session value, no-store and no-referrer; held outcome carries the issued `sessionRef` | Server integration | `server/kaname_server/test/integration/esi/sso_web_callback_test.dart` |
| A callback with a valid state and the wrong browser value is refused before the claim, and the right browser then finishes the same attempt; the held outcome is stored before the callback reply is sent (event barrier on the reply) | Server integration | `server/kaname_server/test/integration/esi/sso_web_callback_test.dart` |
| Callback replay, expiry (injected clock), missing or wrong attempt cookie, exchange cap, slot held until the write settles past expiry (event barrier), cancel, exchange failure, verify failure, scope in token, return parameter | Server integration | same |
| Browser value: a second `begin` reuses it; both attempts finish; two first presses with crossed replies leave one callback refused, its attempt live, and `ended` after expiry (injected clock) | Server integration | same |
| Held outcomes: each kind returned to the matching proof, refused to a wrong proof, `pending` while live, `unknown` after the hold (injected clock) and at the 128 cap | Server integration | same |
| Web grant and link on the callback: granted, linked, `onAnotherAccount`, `ownershipChanged` with the transfer recorded, refused; source session signed out or unlinked before admission (nothing written) and after admission (settles), ordered by event barriers | Server integration | `server/kaname_server/test/integration/esi/sso_web_callback_writes_test.dart` |
| Grant and link writes keyed by `SessionKey` behave as before for native bearers | Server integration | existing `connected_sso_test.dart` rows, unchanged |
| Return address table: JSON-encoded length at the limit and one byte over, multi-byte characters, escapes, query and fragment; a maximal `begin` body fits 2,048 bytes | Server unit | `server/kaname_server/test/unit/esi/return_address_test.dart` |
| Closing page: CSP hash equals the served script; `</script>` and U+2028 in the return address stay data; the character name is escaped text | Server unit | `server/kaname_server/test/unit/esi/closing_page_test.dart` |
| Closing page behaviour with a fake channel and a fake timer: matching answer stays, other notice or none navigates, non-sign-in outcomes never navigate | Node test (script extracted from the Dart source) | `server/kaname_server/test/web/closing_page.test.mjs` |
| Cookie auth on RPC and routes with a known live cookie: accepted with one marker and the install Origin; refused with foreign, missing or repeated Origin, missing or repeated marker, a bearer alongside, a streaming session | Server integration | `server/kaname_server/test/integration/esi/sso_cookie_csrf_test.dart` |
| `sessionRef`: mismatch refused on routes and RPC for a replacement by the same character and by another account | Server integration | same |
| Viewer `standing` and `sessionRef` through `SessionStanding`: member, guest, noAccess; summary denied → 401; either read unavailable → 503; the callback says plain signed in when standing is unavailable | Server integration | `server/kaname_server/test/integration/esi/sso_viewer_standing_test.dart` |
| The privacy boundary check passes with its owner list unchanged | Tool test | existing `tools/kaname_tools/test/esi_call_log_boundary_test.dart` |
| Stale cookie before dispatch, through the real generated clients and dispatcher: a mismatched reference gets 409, a gone or expired session 401, and a named session with no cookie 401 (call history and static-data admin included); these on roster, access, call history and static-data admin calls; for roster and access the liveness lookup runs only after their admission guards admit the call and under their statement budgets, while call history and static-data admin get the same 401/409 before their own slots are taken; a capability refusal keeps its typed denial; a cookie-mode public read with no session cookie still answers | Server integration | `server/kaname_server/test/integration/esi/sso_cookie_dispatch_test.dart` |
| Through the shipped Caddy: callback headers, cookie-mode refusals with a live cookie, credential sentinels absent from Caddy's log output on success, refusal and a 502 | Stack (CI) | `server/kaname_client/test/stack/self_host_sso_test.dart` |
| Browser: built web app served by the shipped Caddyfile at `http://localhost`, upstream a test harness running the server in-process with a CCP stand-in injected through the integration-test seams and served from `http://127.0.0.1`, a different site, so the callback really is cross-site; the exact landing address is asserted for an accepted return address with query and fragment and for a rejected one (lands on `/`); the press opens a tab, the cross-site callback sets the Strict cookie, the starting tab signs in, a generated RPC succeeds with the cookie, an add-character finishes on the callback, the EVE tab navigates when the starter is closed and opens signed in as the issued session, and shows the replaced notice when another sign-in replaced the cookie first | Browser check in CI: headless Chrome driven over the DevTools protocol from Node's built-in WebSocket | `server/kaname_server/test/browser/sign_in_browser_test.mjs` and `server/kaname_server/test/browser/harness.dart` |
| Landing entry: matching reference shows "Signed in as"; another session of another account, and another session of the same character, show the replaced notice; no session shows not-confirmed; the entry is deleted after one read | Widget, fake storage and fake account client | `app/test/esi_sso/landing_test.dart` |
| Write outcomes by kind (D12), including a committed permission transfer whose held outcome is lost, and an add-character cancelled in the tab that commits later, found on focus with a viewer reply showing the same session and an old roster page still in flight: epoch, cursors, own history, holder and permissions refreshed per the table; words dropped when the tab now shows another session or the epoch moved | Unit and widget with fake clients | `app/test/esi_sso/write_outcome_test.dart` |
| Gate: a message arriving during the first viewer check at start runs one more check; with the starter open and the message lost, focus finds the outcome | Widget, fake channel | `app/test/esi_sso/session_gate_test.dart` |
| Sign-out: an activation already stale locally does nothing; a request sent while the cookie already names a replacement ends only the old session and the viewer check shows the replacement; a delayed clearing reply after another tab's sign-in leaves that tab at the sign-in page on its next call (401); a lost acknowledgment retries on focus, online and the backoff (injected clock) until `ended` | Unit and server integration | `app/test/esi_sso/session_credential_test.dart`, `server/kaname_server/test/integration/esi/sso_cookie_csrf_test.dart` |
| Health follows the target: Change while an old health reply is held drops that reply; a debug web build with a define keeps the define | Unit | `app/test/server/server_target_test.dart` |
| Gate: confirming, signed out at a deep link, at `/` and at an unknown path with no area page built, unknown path → not-found after sign-in, waiting, outcome kinds, `unknown` never says nothing changed, message → server → viewer → frame, notice only with matching `sessionRef`, forged message stays waiting, message during a check reruns once, no access, unreachable, sign-out unconfirmed not re-adopted | Widget, fake channel and fake account client | `app/test/esi_sso/session_gate_test.dart` |
| Native gate: the no-access page offers Return when the desktop holds a reservation for the signer, and Return completes through the existing checks; the first health check starts at app start with the frame unmounted, and Change during a check drops the old reply and starts one check for the new target; configured, invalid and insecure targets show the sign-in page; no server keeps the frame; typed-code sign-in on the sign-in page with the frame unmounted | Widget | `app/test/esi_sso/native_sign_in_page_test.dart` |
| Press opens the window first; refusal closes it; no window → link | Widget with a fake window opener | `app/test/esi_sso/sign_in_page_test.dart` |
| Sign-in page names the page, Kaname, or the native server with Change | Widget | same |
| Server address: stored value over the define, Change validates and stores, empty refused, web ignores storage | Unit | `app/test/server/server_target_test.dart` |
| Credential factory: web clients set `cookieAuth`, no auth header, send `x-kaname-session`; native set the bearer; for each caller (account, member account, roster, call log, access, static-data admin) a protected read and a mutation map 409 and 401 to a session check, 403 to a refusal, and drop late replies | Unit and widget with fake clients | `app/test/esi_sso/session_credential_test.dart` |
| Web unlink recovery: a reload while the unlink request is still held keeps the roster withheld and recovers; `ended` with the cookie naming the old session, with another tab's session in the cookie, and with no cookie; transport, database and unavailable replies keep recovery and retry on the injected clock; a reload keeps recovering; a failed marker write sends no unlink; a 401, 409 or missing cookie during recovery does not end it; after `ended` views resume only for the session the following viewer check confirms, and with none the sign-in page shows | Unit | `app/test/esi_sso/unlink_recovery_web_test.dart` |
| End by reference: through the HTTP route with raw bodies, a missing, empty, duplicate-key, upper-case, short or long reference gets 400 with no query; with several live legacy sessions (NULL `ref`) they all survive; a valid reference ends only its own session; deletes only the matching row; answers `ended` for an absent row; clears the cookie only when the request's cookie names that session; refused without the install Origin or marker; with an unlink admitted under the session it confirms only after the unlink settles, and an unlink arriving after it fails its recheck, in both lock orders (event barriers) | Server integration | `server/kaname_server/test/integration/esi/sso_session_end_test.dart` |
| Migration adds the indexed `ref` column; rows from before it keep working by bearer | Server integration | `server/kaname_server/test/integration/esi/sso_session_end_test.dart` |
| Sentinel cookie and `x-kaname-session` values, sent on a success, a refusal and the 502 request itself, are absent from Caddy's log output | Stack (CI) | `server/kaname_client/test/stack/self_host_sso_test.dart` |

No test waits on real time: the 2-second wait is driven by a fake timer in the Node test, attempts and held outcomes expire on the route's injected clock, orderings use event barriers, and the browser check waits on page events with one generous hang guard.
