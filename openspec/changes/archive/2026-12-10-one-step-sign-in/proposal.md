# One-step sign-in

## Why

Signing in on the web takes two presses today. The pilot approves on EVE's page, comes back, and presses "Finish sign-in" in Settings. The session lives only in the tab's memory, so a reload signs them out. Kaname can also be used signed out: the frame and every page open, and the chip's "Sign in" leads to Settings. This change serves M4 (Privacy and sync) and its first exit criterion: "Signed out, every address shows the sign-in page, which names where the address leads, and nothing else is reachable. Web sign-in opens EVE in a new tab. The server finishes sign-in on its callback, keeps the session in a secure, HttpOnly, same-origin cookie, and tells the pilot they can close the tab. The tab the pilot started in notices without a press and opens the address they wanted; if no Kaname tab answers, the new tab goes there itself. There is no Finish step, and a reload keeps the pilot signed in. [...] Sign-in asks for identity only." It is change 2 of M4's ten and builds on the frame `app-shell-navigation` left. Agent tests check the criterion. The owner checks it in use in step 1 of M4's walk, at milestone close: open a deep link signed out, sign in with one press, close the EVE tab, find the first tab on that page, reload and still be signed in.

## What Changes

- **BREAKING (UI):** signed out, every address of a server-connected app shows the sign-in page and nothing else: no rail, search, chip or bottom bar. This covers the web app always, and desktop and phone apps whenever a server is configured. The page names where the address leads ("Sign in to open Settings") and has one "Sign in with EVE Online" button. On desktop and phone it also names the server and offers Change, which stores another server address on the device. A desktop or phone app with no server keeps today's frame and the desktop's own sign-in. Signed in, the pilot lands on that address.
- **BREAKING (web sign-in):** the button opens EVE's page in a new tab. The server finishes the sign-in on its callback. It sets the Kaname session in a `__Host-` cookie that is Secure, HttpOnly and SameSite=Strict, and shows a page that names the character and says the tab can be closed. The starting tab notices without a press and opens the address the pilot wanted. If no Kaname tab answers, the EVE tab goes there itself. A reload keeps the pilot signed in until the session expires.
- The web Finish button goes away for every web attempt. Granting the skills permission and adding a character also finish on the server's callback, for the session that started them, through the same locked writes a native completion uses. The starting tab shows the result with no press.
- The return address is kept by the server with the attempt and never read back from a URL.
- Cookie-authenticated calls are protected against cross-site requests in three layers: the SameSite=Strict cookie, an Origin header that must equal the install's origin, and a marker header that the app sends and a cross-site form cannot.
- Each tab acts only as the session it shows: its calls name that session by a non-secret reference, and the server refuses them if another tab has replaced it. Sign-out ends that session and clears the cookie; a sign-out whose reply is lost is retried until the server confirms. After an ambiguous unlink on the web, recovery ends the old session by its reference, ordered with the unlink and retried until the server confirms.
- Each outcome has its own words, on the callback page and in the starting tab: signed in, signed in as a guest, no access, cancelled on EVE's page, failed after EVE approved, EVE's sign-in not answering, ended before it finished, not confirmed, already on another account, character added or not, permission granted or not. "Nothing changed" appears only where nothing was committed.
- Sign-in asks EVE for identity only, and an ADR records that this replaces ADR 0006's rule that a login asks for the enabled modules' permissions.
- The archived sign-in security design is amended for the cookie route. The new route restates the old guarantees: the attempt cookie binds the attempt to the browser that started it, each attempt is used once, attempts expire, admission is limited, and nothing on the callback is logged.
- Desktop and phone apps connected to a server keep the typed code, now on the sign-in page. Handing the result back to them is `native-sign-in-return`.
- `strategy.md` closes R45: Kaname ships no shared client ID, and every install registers its own EVE application (R84, owner decision). The roadmap's planned check of CCP's terms is dropped.

## Capabilities

### New Capabilities

- `web-session`: the web session cookie, its CSRF protection, the signed-out sign-in page with its return address and server Change, how the starting tab notices a finished attempt, and the outcomes the pilot sees.

### Modified Capabilities

- `esi-sso`: every web attempt finishes on the server's callback, bound by the attempt cookie, and a permission or add-character write runs for the session that started it; sign-out clears the cookie; sign-in requests identity only; the diagnostics rule covers the session cookie; callback replies stay uncached and unreferred, and the proxy logs no cookie.
- `app-shell`: deep links show the sign-in page signed out and open after sign-in; the signed-out chip remains only in an app with no server; signing out from the chip leads to the sign-in page.
- `member-accounts`: ambiguous-unlink recovery on the web ends the old session by its reference, whatever the cookie holds, ordered with any pending unlink and retried until confirmed; a web link finishes on the callback.
- `app-server-connection`: a server address stored with Change takes the place of the build's address, and an invalid address is shown on the sign-in page; before sign-in an unreachable server shows on the sign-in gate.

## Impact

- Server: `server/kaname_server/lib/src/esi/sso_route.dart` (callback completion for every web kind, cookie session, session reference, return address, closing page, held outcomes, CSRF checks on cookie calls), `server_sso.dart` (Serverpod `authCookie` and `allowedOrigins` derived from the registered origin), `sso_sessions.dart`, `server_sso_grants.dart` and `member_accounts.dart` (writes keyed by the session digest, sealed results, ending a session by its reference), `capability_gate.dart` (the session's standing). One migration adds a `ref` column with a unique index to the session table; no new table; attempts and outcomes stay in memory. The closing page script is compiled into the server.
- App: `app/lib/esi_sso/` (one credential factory for every client, the sign-in page, the waiting note, the tab channel, web unlink recovery), `app/lib/shell/` (signed-out gate in the router), `app/lib/server/` (stored server address and Change), the callers in `access_control/` and `static_data/`, localisation strings.
- Tests: a Node test for the closing page script, a browser check through the shipped Caddy configuration with a test harness standing in for EVE's login, and Caddy log checks in the stack tests.
- Docs: ADR 0023 amending ADR 0006, `strategy.md` and `roadmap.md` (R45 closed), `DESIGN.md` "What Kaname changes" (the sign-in page), `deploy/Caddyfile` (the log filter drops the session reference header and cookies), `deploy/README.md` (a hostname used only by Kaname, session cookie on the local stack, the outer proxy must not log cookies or the session reference header, and the owner walk's member-state setup). Before the walk, the walking character's account must show as a member or guest, or hold a capability; otherwise the deep link opens the no-access page.
- No new dependency. Serverpod 4.1.2's cookie-auth mode and `shared_preferences` are already in the lockfile.

## Decision Making

DECISION_MAKING: all
- **Source:** setting
- **Owner approval:** the owner answered S1–S5 on 2026-12-09 and chose a third design review round. Round 3 returned REVISE; the owner then chose S6 and S7 and a fourth round after the fixes. Round 4 returned REVISE and the owner chose a fifth round, which approved with changes; the changes are applied. The owner approved building it on 2026-12-09.

### S1: Shared client ID (R45)

- **Choice:** Kaname ships no shared client ID. Every install, a server or a standalone desktop app, registers its own EVE developer application and uses its own client ID. R45 is closed in `strategy.md` (R84), and the check of CCP's terms is dropped.
- **Rejected:** one shared native client ID shipped in the app; reading CCP's developer terms first.
- **Reversal cost:** low
- **Important:** yes
- **Chosen by:** user (owner, 2026-12-09)

### S2: Which apps the signed-out gate covers

- **Choice:** The web app always; desktop and phone apps whenever a server is configured. Their sign-in page names the server they connect to and offers Change. A desktop or phone app with no server keeps today's frame and the desktop's own sign-in until solo mode (M4b).
- **Rejected:** gating every app, with a local sign-in on the no-server page; gating only the web app.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner, 2026-12-09)

### S3: Permission and add-character flows on the web

- **Choice:** Granting the skills permission and adding a character finish on the server's callback too, with no Finish step, for the session that started them and through the same locked writes a native completion uses.
- **Rejected:** finishing them in the starting tab by itself (design round 2); keeping the Finish button.
- **Reversal cost:** medium
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner, 2026-12-09)

### S4: Guest and no-access outcomes

- **Choice:** A guest signs in normally and sees a notice that they are signed in as a guest. An account with member state none and no capability sees a page saying this Kaname gives them no access yet and to ask their admin, with Sign out.
- **Rejected:** an operator-set contact line; a stored per-account reason set by admins.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (owner, 2026-12-09)

### S5: Session length

- **Choice:** Keep today's 24-hour session from sign-in; the cookie expires with it. A longer session comes with `account-and-characters`.
- **Rejected:** 30 days renewed on use now; 7 days fixed now.
- **Reversal cost:** low
- **Important:** yes (changes what users see: a daily sign-in)
- **Chosen by:** user (owner, 2026-12-09)

### S6: The cookie's boundary is the hostname

- **Choice:** A production install serves Kaname on a hostname used only by Kaname; another port of the same hostname is not enough, because browsers send the cookie to every port. Plain `http://localhost` stays allowed for local development only.
- **Rejected:** no requirement, only a warning in the deploy guide.
- **Reversal cost:** low
- **Important:** yes (a deployment requirement)
- **Chosen by:** user (owner, 2026-12-09)

### S7: Web unlink recovery keeps the exact guarantee

- **Choice:** A web tab ends the old session through a small route keyed by the session's reference, under the same lock an unlink takes, and retries a lost acknowledgment until the server confirms.
- **Rejected:** treating a replaced or missing cookie as proof the old session is gone.
- **Reversal cost:** low
- **Important:** yes (security)
- **Chosen by:** user (owner, 2026-12-09)

## Branch gate

Orca created `feat/one-step-sign-in` before the branch gate ran, and the gate refuses it only because the checkout is not on `main`. As the dispatch directs for this case, the check was done by hand. The Specwright 0.39.1 binary and its licence notice were installed only in this worktree, after its SHA-256 matched the release's `SHA256SUMS`; it reported interface 3. The tree was clean, the branch matched freshly fetched `origin/main` at `0657e56`, and no archived change carries this name. No branch was switched or recreated.
