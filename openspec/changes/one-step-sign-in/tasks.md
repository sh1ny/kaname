# Tasks

## Test map

Paths are relative to the repository root: `S` is `server/kaname_server/test`, `A` is `app/test`, `C` is `server/kaname_client/test`. A row whose test name repeats the scenario names a new test written in that file. Green rows are carried scenarios whose existing test already passes and must stay green.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| app-server-connection → Desktop and mobile take an optional build-time server address | Address given | `A/server/server_address_test.dart` | native define http://127.0.0.1:8080/ is the target | green |
| app-server-connection → Desktop and mobile take an optional build-time server address | A stored address | `A/server/server_target_test.dart` | a stored address | green |
| app-server-connection → Desktop and mobile take an optional build-time server address | No address | `A/server/server_status_test.dart` | no address gives NotConfigured, makes no call, and the UI shows No server configured | green |
| app-server-connection → Desktop and mobile take an optional build-time server address | Invalid address | `A/esi_sso/native_sign_in_page_test.dart` | invalid address | green |
| app-server-connection → An unreachable server is shown without internal detail | Server stopped | `A/esi_sso/session_gate_test.dart` | server stopped | green |
| app-server-connection → An unreachable server is shown without internal detail | Server stops while signed in | `A/server/server_status_test.dart` | failure or 10s time-out gives Unreachable with no exception text and the shell still navigates | green |
| app-server-connection → An unreachable server is shown without internal detail | Server comes back | `A/server/server_status_test.dart` | Check again after Unreachable shows the new answer | green |
| app-shell → Every destination has a route and deep links work | Deep link on the web | `A/shell/router_test.dart` | a deep link opens its page with its area selected | green |
| app-shell → Every destination has a route and deep links work | Deep link signed out | `A/esi_sso/session_gate_test.dart` | deep link signed out | green |
| app-shell → Every destination has a route and deep links work | The root address | `A/shell/router_test.dart` | the root location redirects to the first visible area | green |
| app-shell → Every destination has a route and deep links work | Unknown path | `A/shell/router_test.dart` | an unknown path shows not-found in place with a way to the first visible area | green |
| app-shell → Areas show only once a module ships and the person may use them | Only Settings has a module | `A/shell/app_frame_test.dart` | only Settings is in the rail, bottom bar and search | green |
| app-shell → Areas show only once a module ships and the person may use them | An area without a module | `A/shell/area_registry_test.dart` | an area with no registered module is never visible | green |
| app-shell → Areas show only once a module ships and the person may use them | A gated area while capabilities are unconfirmed | `A/shell/area_visibility_test.dart` | a gated area is hidden and its address shows not-found in place while unconfirmed | green |
| app-shell → Areas show only once a module ships and the person may use them | A gated area with its capability | `A/shell/area_visibility_test.dart` | a gated area appears when confirmed and shows not-found in place when lost | green |
| app-shell → Areas show only once a module ships and the person may use them | A module declares its own area | `A/shell/area_registry_test.dart` | a declared area sorts after the built-ins and before the foot, in registration order | green |
| app-shell → Areas show only once a module ships and the person may use them | Two modules claim one address | `A/shell/area_registry_test.dart` | two modules with one id (and the other duplicate cases in its group) | green |
| app-shell → Areas show only once a module ships and the person may use them | An area with no page | `A/shell/area_registry_test.dart` | a page-less module is accepted in an area another module gives a page, in either order | green |
| app-shell → Areas show only once a module ships and the person may use them | A module with commands only | `A/shell/area_registry_test.dart` | a page-less module is accepted in an area another module gives a page, in either order | green |
| app-shell → Areas show only once a module ships and the person may use them | A module registers into an area nobody declared | `A/shell/area_registry_test.dart` | registering into an undeclared area fails at startup naming it | green |
| app-shell → The character chip is on every screen | Signed in | `A/shell/character_chip_test.dart` | signed in shows initials and name | green |
| app-shell → The character chip is on every screen | Sign out while an account change finishes | `A/shell/character_chip_test.dart` | Sign out is disabled with a reason while the account is busy | green |
| app-shell → The character chip is on every screen | The session changes with the menu open | `A/shell/character_chip_test.dart` | a replaced session closes the menu, focuses the chip, and the retained Sign out for the old session does nothing | green |
| app-shell → The character chip is on every screen | Signing out from the chip | `A/shell/character_chip_test.dart` | signing out from the chip | green |
| app-shell → The character chip is on every screen | The phone search is open | `A/shell/top_bar_test.dart` | the chip hides while the phone search is open and returns when it closes | green |
| app-shell → The character chip is on every screen | Signed out | `A/shell/character_chip_test.dart` | signed out | green |
| app-shell → The character chip is on every screen | A name too long for the bar | `A/shell/character_chip_test.dart` | a long name ends in an ellipsis and stays the semantic label | green |
| esi-sso → Each mode signs in through its own CCP registration | Confidential browser sign-in | `S/integration/esi/sso_web_callback_test.dart` | confidential browser sign-in | green |
| esi-sso → Each mode signs in through its own CCP registration | Native desktop sign-in | `A/esi_sso/native_sso_test.dart` | Native desktop sign-in | green |
| esi-sso → Each mode signs in through its own CCP registration | Replayed, misrouted or abandoned callback | `S/integration/esi/connected_sso_test.dart` | Replayed, misrouted or abandoned callback | green |
| esi-sso → Each mode signs in through its own CCP registration | User cancels or callback cannot listen | `A/esi_sso/native_sso_test.dart` | User cancels or callback cannot listen | green |
| esi-sso → Connected sign-in verifies the consenting browser | Web and native connected completion | `S/integration/esi/connected_sso_test.dart` | web and native connected completion | green |
| esi-sso → Connected sign-in verifies the consenting browser | The starting session ends before the write is admitted | `S/integration/esi/sso_web_callback_writes_test.dart` | the starting session ends before the write is admitted | green |
| esi-sso → Connected sign-in verifies the consenting browser | The starting session ends after the write is admitted | `S/integration/esi/sso_web_callback_writes_test.dart` | the starting session ends after the write is admitted | green |
| esi-sso → Connected sign-in verifies the consenting browser | The character changed EVE accounts | `S/integration/esi/sso_web_callback_writes_test.dart` | the character changed EVE accounts | green |
| esi-sso → Connected sign-in verifies the consenting browser | A forwarded authorization link cannot yield a session | `S/integration/esi/connected_sso_test.dart` | a forwarded authorization link cannot yield a session | green |
| esi-sso → Connected sign-in verifies the consenting browser | A callback from the wrong browser does not use the attempt up | `S/integration/esi/sso_web_callback_test.dart` | a callback from the wrong browser does not use the attempt up | green |
| esi-sso → Connected sign-in verifies the consenting browser | One client cannot fill the global attempt capacity | `S/integration/esi/connected_sso_test.dart` | One client cannot fill the global attempt capacity | green |
| esi-sso → Connected sign-in verifies the consenting browser | Held completions retain their attempt slots | `S/integration/esi/sso_web_callback_test.dart` | held completions retain their attempt slots | green |
| esi-sso → Sign-in and handoff keep credentials out of diagnostics | Successful login and later refresh | `S/integration/esi/vault_refresh_verification_test.dart` | Successful login and later refresh | green |
| esi-sso → Sign-in and handoff keep credentials out of diagnostics | Secret-bearing upstream or malformed input | `S/integration/esi/sso_secret_sentinel_test.dart` | Secret-bearing upstream or malformed input | green |
| esi-sso → Sign-in and handoff keep credentials out of diagnostics | Web script cannot read the session | `S/integration/esi/sso_web_callback_test.dart` | web script cannot read the session | green |
| esi-sso → Sign-in requests identity only | Plain sign-in | `S/integration/esi/sso_web_callback_test.dart` | plain sign-in | green |
| esi-sso → Sign-in requests identity only | A sign-in token carries a scope | `S/integration/esi/sso_web_callback_test.dart` | a sign-in token carries a scope | green |
| esi-sso → The web callback route keeps the attempt guarantees | A second callback with the same state | `S/integration/esi/sso_web_callback_test.dart` | a second callback with the same state | green |
| esi-sso → The web callback route keeps the attempt guarantees | An expired attempt | `S/integration/esi/sso_web_callback_test.dart` | an expired attempt | green |
| esi-sso → The web callback route keeps the attempt guarantees | Exchanges at their limit | `S/integration/esi/sso_web_callback_test.dart` | exchanges at their limit | green |
| esi-sso → The web callback route keeps the attempt guarantees | Nothing on the callback is logged | `S/integration/esi/sso_web_callback_test.dart` | nothing on the callback is logged | green |
| esi-sso → The web callback route keeps the attempt guarantees | Callback replies are neither cached nor referred | `S/integration/esi/sso_web_callback_test.dart` | callback replies are neither cached nor referred | green |
| esi-sso → The web callback route keeps the attempt guarantees | The proxy logs no cookie | `C/stack/self_host_sso_test.dart` | the proxy logs no cookie | green |
| member-accounts → An ambiguous unlink requires session recovery | An old page arrives during ambiguous unlink recovery | `A/esi_sso/member_accounts_settings_test.dart` | ambiguous unlink fences roster replies until fresh sign-in | green |
| member-accounts → An ambiguous unlink requires session recovery | Revocation orders with an unsettled unlink | `S/integration/esi/connected_sso_test.dart` | exact revocation orders with unlink in either lock order | green |
| member-accounts → An ambiguous unlink requires session recovery | Revocation commits but its acknowledgment is lost | `A/esi_sso/member_accounts_settings_test.dart` | lost revocation acknowledgment requires same-session retry then fresh sign-in | green |
| member-accounts → An ambiguous unlink requires session recovery | Another tab replaces the cookie during web recovery | `A/esi_sso/unlink_recovery_web_test.dart` | another tab replaces the cookie during web recovery | green |
| member-accounts → An ambiguous unlink requires session recovery | Web recovery with no cookie | `S/integration/esi/sso_session_end_test.dart` | web recovery with no cookie | green |
| member-accounts → An ambiguous unlink requires session recovery | Web recovery while the cookie names the old session | `A/esi_sso/unlink_recovery_web_test.dart` | web recovery while the cookie names the old session | green |
| member-accounts → An ambiguous unlink requires session recovery | No session survives web recovery | `A/esi_sso/unlink_recovery_web_test.dart` | no session survives web recovery | green |
| member-accounts → An ambiguous unlink requires session recovery | The tab reloads while the unlink is still pending | `A/esi_sso/unlink_recovery_web_test.dart` | the tab reloads while the unlink is still pending | green |
| member-accounts → An ambiguous unlink requires session recovery | Web recovery reply is lost | `A/esi_sso/unlink_recovery_web_test.dart` | web recovery reply is lost | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | A signed-in member links an unlinked alt | `S/integration/esi/sso_web_callback_writes_test.dart` | a signed-in member links an unlinked alt | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | A canceled, stale or mismatched attempt makes no link | `S/integration/esi/connected_sso_test.dart` | canceled stale revoked or mismatched link makes no change | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | A link proof expires while the membership transaction waits for the release lock | `S/integration/esi/connected_sso_test.dart` | a verified link expires while held at its membership lock | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | An authorization for a link cannot be used for another purpose | `S/integration/esi/connected_sso_test.dart` | sign-in and link proofs cannot cross purposes | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | A link start or completion is refused for the current viewer | `A/esi_sso/member_accounts_settings_test.dart` | $label refusal checks the captured viewer: HTTP $status | green |
| member-accounts → Linking requires fresh CCP proof and a live source session | Forgetting a web link attempt in the tab does not cancel it | `A/esi_sso/write_outcome_test.dart` | forgetting a web link attempt in the tab does not cancel it | green |
| web-session → Signed out, every address shows the sign-in page | A deep link opened signed out | `A/esi_sso/session_gate_test.dart` | a deep link opened signed out | green |
| web-session → Signed out, every address shows the sign-in page | The root address opened signed out | `A/esi_sso/session_gate_test.dart` | the root address opened signed out | green |
| web-session → Signed out, every address shows the sign-in page | An unknown address opened signed out | `A/esi_sso/session_gate_test.dart` | an unknown address opened signed out | green |
| web-session → Signed out, every address shows the sign-in page | The session ends while a page is open | `A/esi_sso/session_gate_test.dart` | the session ends while a page is open | green |
| web-session → Signed out, every address shows the sign-in page | A desktop or phone app with no server | `A/esi_sso/native_sign_in_page_test.dart` | a desktop or phone app with no server | green |
| web-session → The sign-in page names where the address leads | A known page | `A/esi_sso/sign_in_page_test.dart` | a known page | green |
| web-session → The sign-in page names where the address leads | An unknown address | `A/esi_sso/sign_in_page_test.dart` | an unknown address | green |
| web-session → The sign-in page names where the address leads | A connected desktop app | `A/esi_sso/native_sign_in_page_test.dart` | a connected desktop app | green |
| web-session → A desktop or phone app can change its server on the sign-in page | The pilot changes the server | `A/esi_sso/native_sign_in_page_test.dart` | the pilot changes the server | green |
| web-session → A desktop or phone app can change its server on the sign-in page | An invalid address | `A/esi_sso/native_sign_in_page_test.dart` | an invalid address | green |
| web-session → A desktop or phone app can change its server on the sign-in page | An address that isn't secure | `A/esi_sso/native_sign_in_page_test.dart` | an address that isn't secure | green |
| web-session → A desktop or phone app can change its server on the sign-in page | The build's address is invalid | `A/esi_sso/native_sign_in_page_test.dart` | the build's address is invalid | green |
| web-session → Web sign-in opens EVE in a new tab | The pilot presses the button | `A/esi_sso/sign_in_page_test.dart` | the pilot presses the button | green |
| web-session → Web sign-in opens EVE in a new tab | The server is busy or unreachable | `A/esi_sso/sign_in_page_test.dart` | the server is busy or unreachable | green |
| web-session → Web sign-in opens EVE in a new tab | The browser blocks the new tab | `A/esi_sso/sign_in_page_test.dart` | the browser blocks the new tab | green |
| web-session → Attempts from one browser do not displace each other | Two tabs start attempts | `S/integration/esi/sso_web_callback_test.dart` | two tabs start attempts | green |
| web-session → Attempts from one browser do not displace each other | Two first presses at once | `S/integration/esi/sso_web_callback_test.dart` | two first presses at once | green |
| web-session → The server finishes web attempts on its callback | The pilot approves on EVE's page | `S/integration/esi/sso_web_callback_test.dart` | the pilot approves on EVE's page | green |
| web-session → The server finishes web attempts on its callback | The session is never in a page or URL | `S/integration/esi/sso_web_callback_test.dart` | the session is never in a page or URL | green |
| web-session → The server finishes web attempts on its callback | The pilot adds a character | `S/integration/esi/sso_web_callback_writes_test.dart` | the pilot adds a character | green |
| web-session → The server finishes web attempts on its callback | The pilot grants the skills permission | `S/integration/esi/sso_web_callback_writes_test.dart` | the pilot grants the skills permission | green |
| web-session → The server finishes web attempts on its callback | The starting session signed out first | `S/integration/esi/sso_web_callback_writes_test.dart` | the starting session signed out first | green |
| web-session → The session cookie is HttpOnly and same-origin | The cookie's attributes | `S/integration/esi/sso_web_callback_test.dart` | the cookie's attributes | green |
| web-session → The session cookie is HttpOnly and same-origin | A reload keeps the pilot signed in | `S/integration/esi/sso_cookie_csrf_test.dart` | a reload keeps the pilot signed in | green |
| web-session → The session cookie is HttpOnly and same-origin | The deploy guide names the hostname rule | n/a | mechanical check: deploy/README.md names the hostname rule, port sharing and the localhost exception (task 8.3) | n/a |
| web-session → The session cookie is HttpOnly and same-origin | The session has expired | `A/esi_sso/session_gate_test.dart` | the session has expired | green |
| web-session → Cookie-authenticated calls are refused from other sites | The app's own call | `S/integration/esi/sso_cookie_csrf_test.dart` | the app's own call | green |
| web-session → Cookie-authenticated calls are refused from other sites | A cross-site form | `S/integration/esi/sso_cookie_csrf_test.dart` | a cross-site form | green |
| web-session → Cookie-authenticated calls are refused from other sites | Mixed or repeated credentials | `S/integration/esi/sso_cookie_csrf_test.dart` | mixed or repeated credentials | green |
| web-session → A tab acts only as the session it shows | Another tab signs in as someone else | `A/esi_sso/session_credential_test.dart` | another tab signs in as someone else | green |
| web-session → A tab acts only as the session it shows | Another tab signs in as the same character | `S/integration/esi/sso_cookie_dispatch_test.dart` | another tab signs in as the same character | green |
| web-session → A tab acts only as the session it shows | Signing out after another tab signed in | `A/esi_sso/session_credential_test.dart` | signing out after another tab signed in | green |
| web-session → A tab acts only as the session it shows | A capability refusal | `A/esi_sso/session_credential_test.dart` | a capability refusal | green |
| web-session → The starting tab notices a finished attempt | The pilot closes the EVE tab | `A/esi_sso/session_gate_test.dart` | the pilot closes the EVE tab | green |
| web-session → The starting tab notices a finished attempt | The message is lost | `A/esi_sso/session_gate_test.dart` | the message is lost | green |
| web-session → The starting tab notices a finished attempt | The message arrives during a check | `A/esi_sso/session_gate_test.dart` | the message arrives during a check | green |
| web-session → The starting tab notices a finished attempt | A forged message | `A/esi_sso/session_gate_test.dart` | a forged message | green |
| web-session → The starting tab notices a finished attempt | The message arrives while the tab is still starting | `A/esi_sso/session_gate_test.dart` | the message arrives while the tab is still starting | green |
| web-session → A sign-in is confirmed only for the session it issued | Another sign-in replaced the cookie | `A/esi_sso/session_gate_test.dart` | another sign-in replaced the cookie | green |
| web-session → A sign-in is confirmed only for the session it issued | The cookie never arrived | `A/esi_sso/session_gate_test.dart` | the cookie never arrived | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | An ownership change on add-character | `A/esi_sso/write_outcome_test.dart` | an ownership change on add-character | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | A late outcome after the tab changed session | `A/esi_sso/write_outcome_test.dart` | a late outcome after the tab changed session | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | Unconfirmed permission | `A/esi_sso/write_outcome_test.dart` | unconfirmed permission while the session is live | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | Unconfirmed permission after the session was revoked | `A/esi_sso/write_outcome_test.dart` | unconfirmed permission after the session was revoked | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | Cancelled in the tab, approved on EVE | `A/esi_sso/write_outcome_test.dart` | cancelled in the tab, approved on EVE | green |
| web-session → A permission or add-character outcome refreshes what it may have changed | Unconfirmed add-character | `A/esi_sso/write_outcome_test.dart` | unconfirmed add-character | green |
| web-session → The EVE tab goes to the return address when no tab answers | The starting tab was closed | `S/web/closing_page.test.mjs` | the starting tab was closed | green |
| web-session → The EVE tab goes to the return address when no tab answers | Another sign-in replaced the cookie first | `A/esi_sso/landing_test.dart` | another sign-in replaced the cookie first | green |
| web-session → The EVE tab goes to the return address when no tab answers | The starting tab answers | `S/web/closing_page.test.mjs` | the starting tab answers | green |
| web-session → The EVE tab goes to the return address when no tab answers | Another tab answers | `S/web/closing_page.test.mjs` | another tab answers | green |
| web-session → The server holds the return address | A deep link's address | `S/unit/esi/return_address_test.dart` | a deep link's address | green |
| web-session → The server holds the return address | An address that leaves the origin | `S/unit/esi/return_address_test.dart` | an address that leaves the origin | green |
| web-session → The server holds the return address | An address with markup | `S/unit/esi/closing_page_test.dart` | an address with markup | green |
| web-session → The server holds the return address | A return parameter on the callback | `S/integration/esi/sso_web_callback_test.dart` | a return parameter on the callback | green |
| web-session → Sign-out clears the session cookie | The pilot signs out | `S/integration/esi/sso_session_end_test.dart` | the pilot signs out | green |
| web-session → Sign-out clears the session cookie | The server cannot be reached | `A/esi_sso/session_credential_test.dart` | the server cannot be reached | green |
| web-session → Sign-out clears the session cookie | A retry is confirmed | `A/esi_sso/session_credential_test.dart` | a retry is confirmed | green |
| web-session → Sign-out clears the session cookie | The first sign-out ended the session but its reply was lost | `A/esi_sso/session_credential_test.dart` | the first sign-out ended the session but its reply was lost | green |
| web-session → Sign-out clears the session cookie | Another tab signed in before the retry | `A/esi_sso/session_credential_test.dart` | another tab signed in before the retry | green |
| web-session → Sign-out clears the session cookie | A late sign-out reply in another tab's sign-in | `A/esi_sso/session_credential_test.dart` | a late sign-out reply in another tab's sign-in | green |
| web-session → Each sign-in outcome has its own words | Cancelled on EVE's page | `S/integration/esi/sso_web_callback_test.dart` | cancelled on EVE's page | green |
| web-session → Each sign-in outcome has its own words | Failed after EVE approved | `S/integration/esi/sso_web_callback_test.dart` | failed after EVE approved | green |
| web-session → Each sign-in outcome has its own words | EVE is down | `S/integration/esi/sso_web_callback_test.dart` | eVE is down | green |
| web-session → Each sign-in outcome has its own words | The attempt ended | `A/esi_sso/session_gate_test.dart` | the attempt ended | green |
| web-session → Each sign-in outcome has its own words | The outcome was lost | `A/esi_sso/session_gate_test.dart` | the outcome was lost | green |
| web-session → Each sign-in outcome has its own words | A guest | `A/esi_sso/session_gate_test.dart` | a guest | green |
| web-session → Each sign-in outcome has its own words | Already on another account | `S/integration/esi/sso_web_callback_writes_test.dart` | already on another account | green |
| web-session → Each sign-in outcome has its own words | A permission or link whose result is lost | `A/esi_sso/write_outcome_test.dart` | a permission or link whose result is lost | green |
| web-session → An account without access sees why | No access | `A/esi_sso/session_gate_test.dart` | no access | green |
| web-session → An account without access sees why | Access is granted later | `A/esi_sso/session_gate_test.dart` | access is granted later | green |
| web-session → An account without access sees why | A desktop with a reservation has no access | `A/esi_sso/native_sign_in_page_test.dart` | a desktop with a reservation has no access | green |

Each implementer packet carries the AGENTS.md "Dart and Flutter code" section and these skills: `dart-use-pattern-matching`, `dart-write-documentation`, `dart-run-static-analysis`, `dart-add-unit-test`; server groups add `serverpod-overview`, `serverpod-auth`, `serverpod-webserver`, `serverpod-configuration`, `serverpod-database`, `serverpod-migrations`, `serverpod-testing`; app groups add `flutter-apply-architecture-best-practices`, `flutter-setup-declarative-routing`, `flutter-setup-localization`, `flutter-add-widget-test`. No test waits on real time: expiry and retries use injected clocks, orderings use event barriers, and the browser check waits on page events under one generous hang guard.

## 1. Records and assumption checks

- [x] 1.1 Write ADR 0023 "Identity-only sign-in and the web session cookie" in `docs/adr/0023-identity-only-sign-in-and-web-session-cookie.md` (supersedes ADR 0006's login-scopes sentence; carries C1, C3, C8 and C9) and add it to the ADR index in `openspec/architecture.md`; verify `mise run spec:validate` passes and the index row links the file.
- [x] 1.2 Verify A2: read the locked `serverpod` and `serverpod_client` sources at the versions in `pubspec.lock` (cookie auth-mode marker, the `allowedOrigins` check, no refusal of a missing `Origin`, web `cookieAuth` setting the marker); record what was read and the result in this task's commit message. A mismatch is design drift: stop and report.
- [x] 1.3 Verify A3: read the locked `serverpod` and `serverpod_shared` sources for `configOverride`, `ServerpodConfig.copyWith(allowedOrigins:, authCookie:)` and the cookie-name checks; record the result in this task's commit message. A mismatch is design drift: stop and report.
- [x] 1.4 [evidence] Verify A1 in headless Chrome (after the gaming check, and with the owner's OK for a Chrome run): a page on `http://127.0.0.1` redirects to a `http://localhost` route that sets a `__Host-` Secure HttpOnly SameSite=Strict cookie, a later same-origin `fetch` on `localhost` sends it, and a window opened during a click and navigated after an awaited fetch is not blocked; capture the script and the observed request headers, with no secrets → evidence/a1-browser-cookie.md

## 2. Server: session reference and ending a session by it

- [x] 2.1 Write failing tests in `S/integration/esi/sso_session_end_test.dart` for every row mapped to it and the design's end-by-reference rows (raw-body 400 cases with no query, several live legacy NULL rows surviving, only the matching row deleted, `ended` for an absent row, cookie cleared only when it names that session, D2 refusals, both lock orders with an admitted unlink under event barriers, a `lock_timeout` giving 503 `retry`); verify they fail for the missing route.
- [x] 2.2 Add the nullable `ref` column with a unique index through a Serverpod migration, write it at sign-in, and add `sessionRef` to the viewer reply (D9); verify the migration applies on a fresh and an existing database in the integration test setup.
- [x] 2.3 Implement `POST /auth/esi/session/end` (strict 32-character lowercase hex check before any query, delete by non-NULL `ref` under `SET LOCAL lock_timeout = '5s'`, `ended` or 503 `retry`) and route web sign-out through it; verify 2.1 passes and flip its rows green.

## 3. Server: return address, attempt record and held outcomes

- [x] 3.1 Write failing tests in `S/unit/esi/return_address_test.dart` for the normalisation table (JSON-encoded length at 1,024 bytes and one over, multi-byte characters, escapes, query and fragment, a maximal `begin` body within 2,048 bytes); verify they fail for the missing normaliser.
- [x] 3.2 Implement the return-address normaliser; keep kind, return address, notice, browser digest and source session digest on the in-memory attempt; hold settled outcomes five minutes, capped at 128, stored before the callback reply is sent, and answer `complete` with `pending`, the outcome or `unknown` (D4); write C4 into the `SsoRoute` doc comment; verify 3.1 passes and flip its rows green.

## 4. Server: cookie session, cross-site checks and stale cookies

- [x] 4.1 Write failing tests in `S/integration/esi/sso_cookie_csrf_test.dart` and `S/integration/esi/sso_cookie_dispatch_test.dart` for every row mapped to them, driving stale-cookie cases through the real generated clients and dispatcher for roster, access, call history and static-data admin; verify they fail for the right reason.
- [x] 4.2 Derive `authCookie` (`__Host-kaname-session`) and `allowedOrigins` from the registered callback origin; require one marker, one exact `Origin` and no bearer for cookie calls in `acceptsRpcSession` and the routes, refusing streaming sessions (D1, D2); verify the cookie and CSRF rows pass and flip them green.
- [x] 4.3 Add the stale-session middleware after the roster and access admission guards: 409 `sessionChanged` on a reference mismatch, 401 for a gone or expired session or a named session with no cookie, pass-through with neither, the roster and access statement budgets for their lookup (D8); verify the dispatch rows pass and flip them green.

## 5. Server: callback finishes web sign-in

- [x] 5.1 Write failing tests in `S/integration/esi/sso_web_callback_test.dart`, `S/unit/esi/closing_page_test.dart` and `S/web/closing_page.test.mjs` (fake channel, fake timer, fake `sessionStorage`) for every row mapped to them, using the route's injected clock; verify each fails for the right reason.
- [x] 5.2 Make sign-in and link authorization ask for identity only and refuse a sign-in token that carries a scope; verify the identity rows pass and flip them green.
- [x] 5.3 Reuse the attempt cookie as a browser value and refuse a wrong-browser callback before the claim (D10); finish web sign-in on the callback, set the session cookie, and serve the closing page: compiled-in script with its CSP hash, HTML-safe data block, broadcast, notice answer, and after 2 s the `kaname-landing` entry then `location.replace` (D3, D5); write C6 into the `SsoSessions.signIn` doc comment; verify the callback, cookie, closing-page, outcome and guarantee rows pass and flip them green.
- [x] 5.4 Update `connected_sso_test.dart` rows "Web and native connected completion" and "A forwarded authorization link cannot yield a session" for the callback path; verify they pass and flip them green.

## 6. Server: permission and add-character on the callback

- [x] 6.1 Write failing tests in `S/integration/esi/sso_web_callback_writes_test.dart` for every row mapped to it, ordering revocations before and after admission with event barriers; verify they fail for the right reason.
- [x] 6.2 Store the source session digest at `begin`, key the grant and link writes and their rechecks by `SessionKey`, return the sealed results, and run them on the callback while it holds its exchange slot (D3); write C9 where the design names it; verify 6.1 passes, the existing native rows in `connected_sso_test.dart` still pass, and flip the rows green.

## 7. Server: standing

- [x] 7.1 Write failing tests in `S/integration/esi/sso_viewer_standing_test.dart` (member, guest, noAccess; summary denied gives 401; either read unavailable gives 503; plain `signedIn` on the callback when standing is unavailable); verify they fail.
- [x] 7.2 Add `SessionStanding` in `server/kaname_server/lib/src/access_control/capability_gate.dart` and `standing` in the viewer reply (D7); verify 7.1 passes and `tools/kaname_tools/test/esi_call_log_boundary_test.dart` passes with its owner list unchanged.

## 8. Deployment and stack checks

- [x] 8.1 Write failing stack checks in `C/stack/self_host_sso_test.dart`: callback headers, cookie-mode refusals with a live cookie, and sentinel cookie and `x-kaname-session` values absent from Caddy's log output on a success, a refusal and the 502 request itself; verify they fail against today's Caddyfile.
- [x] 8.2 Extend `deploy/Caddyfile`'s log filter to delete `request>headers>Cookie` and `request>headers>X-Kaname-Session` next to `request>uri` (C10); verify 8.1 passes in CI's `stack` job and flip the proxy row green.
- [x] 8.3 Update `deploy/README.md`: Kaname needs a hostname of its own and another port on that hostname is not enough (C11); `http://localhost` only for local development behind `KANAME_ESI_SSO_ALLOW_LOCAL_HTTP`; the outer TLS proxy must not log cookies, the reference header or the callback URI (C10); the owner walk's member-state setup; verify the README names each item and mark the hostname row n/a as checked.

## 9. App: server address and health

- [x] 9.1 Write failing tests in `A/server/server_target_test.dart` for every row mapped to it (stored address over the define, Change validates and stores, empty refused, the web ignores storage, a debug web build keeps its define, Change during a held health reply drops it and starts one check for the new target); verify they fail.
- [x] 9.2 Make `serverTargetProvider` a notifier backed by `shared_preferences` on native, derive `serverHealthProvider` from the current target, and fence stale replies in `ServerStatusNotifier` (D11); verify 9.1 passes and the existing `server_status_test.dart` and `server_address_test.dart` rows still pass.

## 10. App: credential, sign-out and web recovery

- [x] 10.1 Write failing tests in `A/esi_sso/session_credential_test.dart` and `A/esi_sso/unlink_recovery_web_test.dart` for every row mapped to them: web clients set `cookieAuth`, send no auth header and send `x-kaname-session`; for each caller a protected read and a mutation map 409 and 401 to a session check and 403 to a refusal and drop late replies; sign-out and recovery retries on the injected clock; the recovery marker written before the unlink is sent; verify they fail.
- [x] 10.2 Add the sealed `SessionCredential` and one client factory; move every caller listed in the design to it and remove `bearerFor`; stop mapping 401 to roster denial (D8); verify the credential rows pass and flip them green.
- [x] 10.3 Implement the sign-out-unconfirmed state, end-by-reference sign-out and web unlink recovery with its `sessionStorage` marker, precedence over the session check and retries (D9); verify the sign-out and recovery rows pass, the green member-accounts rows still pass, and flip the rows green.

## 11. App: gate, sign-in page and outcomes

- [x] 11.1 Add `SignInChannel` in `app/lib/esi_sso/data/sign_in_channel.dart` over the `kaname-sign-in` BroadcastChannel, with a fake for tests, and write C5 into its doc comment; verify `mise run analyze` passes.
- [x] 11.2 Write failing tests in `A/esi_sso/session_gate_test.dart`, `A/esi_sso/sign_in_page_test.dart`, `A/esi_sso/native_sign_in_page_test.dart`, `A/esi_sso/landing_test.dart`, `A/esi_sso/write_outcome_test.dart` and `A/shell/character_chip_test.dart` for every row mapped to them, with a fake channel, fake window opener, fake storage and fake account client; verify they fail for the right reason.
- [x] 11.3 Put the gate in the router: no frame while signed out, the sign-in, waiting, sign-out-unconfirmed, no-access (with Return on a desktop holding a reservation) and unreachable pages, the gate page watching `serverStatusProvider`, and native gating by target (D6); write C7 into the `buildRouter` doc comment; verify the gate and native rows pass and flip them green.
- [x] 11.4 Implement the press that opens the tab first, the waiting note with its "Open EVE Online" link, Cancel that only hides the note, the single-flight check with one rerun, the landing entry, and the outcome words (D5, D10); verify the sign-in page, notice and landing rows pass and flip them green.
- [x] 11.5 Implement D12's refresh table and its session and epoch fence; verify the write-outcome rows pass and flip them green.
- [x] 11.6 Update the chip: signed-out "Sign in" only in a desktop or phone app with no server, and sign-out followed by a viewer check; add the strings to the app's ARB files; verify the chip rows pass and flip them green.
- [x] 11.7 Record the sign-in page and gate in DESIGN.md's "What Kaname changes" section; verify the section names them.

## 12. Browser check

- [x] 12.1 Write `server/kaname_server/test/browser/harness.dart` (server in process, CCP stand-in on `http://127.0.0.1` injected through the integration-test seams) and `server/kaname_server/test/browser/sign_in_browser_test.mjs` (headless Chrome over the DevTools protocol, built web app behind the shipped Caddyfile on `http://localhost`) covering the design's browser row: tab opened on the press, cross-site callback sets the Strict cookie, starting tab signs in, a generated RPC succeeds with the cookie, add-character finishes on the callback, the closed-starter landing and the replaced-cookie landing, exact landing addresses for an accepted and a rejected return address; add it to CI.
- [x] 12.2 Run it once locally only with the owner's OK and after the gaming check, otherwise let CI run it; verify it passes in CI.

## 13. Integration

- [x] 13.1 Run `mise run check`, then `mise run build:web` (after the gaming check; one heavy job at a time, CI if the check says the PC is busy); verify both pass.
- [x] 13.2 Run `mise run spec:validate` and confirm every test map row is green or n/a; verify it passes.

## Workflow follow-up

- Pre-ship review, PR and archive on the PR branch follow specwright-review, specwright-pr and specwright-finish.
- The M4 exit criterion this change serves is judged in step 1 of M4's walk at milestone close, as the proposal says.
