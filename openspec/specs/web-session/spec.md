# web-session Specification

## Purpose
Signs a pilot in to a connected Kaname with one press and keeps them signed in: the signed-out sign-in page with its return address, the web session cookie and its cross-site protection, how the starting tab notices a finished attempt, and the outcomes the pilot sees.

## Requirements

### Requirement: Signed out, every address shows the sign-in page

Until a session is confirmed, the web app and any desktop or phone app with a configured server SHALL show only the sign-in page. On desktop and phone, saved sign-in checks and recovery from inconclusive checks SHALL stay on that page. It SHALL have no rail, search, character chip or bottom bar. No area page SHALL be built behind it, and nothing else SHALL be reachable. The address SHALL stay as opened, including `/`, unknown paths, queries and fragments.

#### Scenario: A deep link opened signed out
- **WHEN** the web app opens the Settings path with no session cookie
- **THEN** the sign-in page appears, the address stays the Settings path, and there is no rail, search, chip, bottom bar or area page

#### Scenario: The root address opened signed out
- **WHEN** the web app opens `/` with no session cookie
- **THEN** the address stays `/` and the page says "Sign in to Kaname"

#### Scenario: An unknown address opened signed out
- **WHEN** the web app opens a path no area owns with no session cookie
- **THEN** the address stays at that path on the sign-in page; after sign-in the app shows not-found

#### Scenario: The session ends while a page is open
- **WHEN** a signed-in pilot is on a page and the viewer check confirms the session is no longer valid
- **THEN** the sign-in page replaces the frame and the address stays where it was

#### Scenario: A desktop or phone app with no server
- **WHEN** a desktop or phone app has no configured server
- **THEN** it shows the frame; a signed-out desktop offers Sign in through EVE on this computer in Settings, and a phone shows a non-interactive Standalone label in the chip position

#### Scenario: A native app cannot confirm the saved sign-in
- **WHEN** a connected desktop or phone app opens a protected address and its initial viewer check or a retry is inconclusive
- **THEN** the check and retry states keep that address and expose neither the signed-in frame nor an area page

### Requirement: The sign-in page names where the address leads

The sign-in page SHALL have one "Sign in with EVE Online" button. It SHALL say "Sign in to open" followed by the public page name, Settings for bare `/settings`, Admin for a protected Admin address or Corp for a protected Corp address. For `/` or an unknown address it SHALL say only "Sign in to Kaname". Native apps SHALL name the target server and offer Change; web SHALL NOT offer Change.

#### Scenario: A known page
- **WHEN** the signed-out address is `/settings`
- **THEN** the page says "Sign in to open Settings"

#### Scenario: An unknown address
- **WHEN** the address is a path no area owns
- **THEN** the page says "Sign in to Kaname" and names no path

#### Scenario: A connected desktop app
- **WHEN** a desktop app configured for a server shows the sign-in page
- **THEN** the page names that server's address next to the button, with Change

#### Scenario: An old Settings link names the public destination
- **WHEN** the signed-out address is `/settings#server`
- **THEN** the page says "Sign in to open Server connection" and leaves the address untouched until sign-in finishes

#### Scenario: A protected Admin bookmark does not name its page during sign-in
- **WHEN** the signed-out address is a known Admin address or `/settings/static-data/report`
- **THEN** the page says "Sign in to open Admin" and keeps the original address through sign-in
- **AND** neither address builds the Admin page until the current viewer confirms the required capability

#### Scenario: An old or new Corp link
- **WHEN** a signed-out pilot follows `/settings/access`, `/corp/access` or a group detail link
- **THEN** the page says "Sign in to open Corp" without naming a page or group and retains the original address through sign-in
- **AND** signing in does not bypass the Corp access check

### Requirement: A desktop or phone app can change its server on the sign-in page

Change on a desktop or phone sign-in page SHALL take a new server address, check it with the same rules as the build-time address, store it on the device and use it from then on in place of the build's address. An address that fails the rules SHALL be refused with a fixed message and nothing stored. Change SHALL NOT offer an empty address.

#### Scenario: The pilot changes the server

- **WHEN** the pilot enters `https://kaname.example/api/` under Change and confirms
- **THEN** the page names the new server, its health is checked, and the same address is used after the app restarts

#### Scenario: An invalid address

- **WHEN** the pilot enters an address that is not an absolute `http` or `https` URL
- **THEN** the page says the address can't be used and the stored address is unchanged

#### Scenario: An address that isn't secure

- **WHEN** the configured address is `http` to a host other than `localhost`
- **THEN** the page names the server, says sign-in needs a secure address, disables the button and offers Change

#### Scenario: The build's address is invalid

- **WHEN** a desktop app was built with an invalid server address and nothing is stored
- **THEN** the sign-in page says the server address can't be used, the button is disabled, and Change is offered

### Requirement: Web sign-in opens EVE in a new tab

On the web, the press SHALL itself open a new tab, which then loads EVE's page once the server has started the attempt. If the server refuses or cannot be reached, the opened tab SHALL close. The starting tab SHALL show "Finish on EVE Online in the other tab. Kaname will notice." with an "Open EVE Online" link and Cancel. If the browser blocks even the pressed tab, that link SHALL open EVE's page. A second press SHALL NOT start a second attempt while one waits.

#### Scenario: The pilot presses the button

- **WHEN** a signed-out pilot presses "Sign in with EVE Online" on the web
- **THEN** a new tab opens on that press, loads EVE's page, and the starting tab shows the waiting note

#### Scenario: The server is busy or unreachable

- **WHEN** the server refuses to start an attempt as busy or cannot be reached
- **THEN** the opened tab closes and the sign-in page shows the matching fixed message, with the button available again

#### Scenario: The browser blocks the new tab

- **WHEN** the browser returns no window for the press
- **THEN** the waiting note is shown and its "Open EVE Online" link opens EVE's page for the same attempt

### Requirement: Attempts from one browser do not displace each other

The attempt cookie SHALL bind a browser, not a single attempt: `begin` SHALL reuse a live browser value the request carries and issue a new one only when it carries none. Each attempt SHALL record the browser value's digest. A callback SHALL NOT clear the attempt cookie; it expires on its own. Several attempts of one browser SHALL each finish or fail on their own, within the per-client limit.

#### Scenario: Two tabs start attempts

- **WHEN** two tabs of one browser each start an attempt, the second after the first received its cookie, and the pilot approves both
- **THEN** both callbacks pass the browser check and each finishes its own attempt

#### Scenario: Two first presses at once

- **WHEN** two tabs with no attempt cookie start attempts at the same moment and the browser keeps only the later cookie
- **THEN** the callback of the attempt whose browser value was overwritten is refused before any exchange, and its tab says "This sign-in ended before it finished. Nothing changed."

### Requirement: The server finishes web attempts on its callback

For a web attempt, the callback SHALL finish the attempt itself after verifying the attempt and CCP's identity, with no request from the app: a sign-in issues the session only as a cookie; a permission grant or an added character runs the same locked write as a native completion, for the session that started it. The page SHALL give the outcome and say the tab can be closed. Name the character except when EVE approved a different character from the one requested.

#### Scenario: The pilot approves on EVE's page

- **WHEN** EVE returns a valid code and state for a live web sign-in attempt to the browser that started it
- **THEN** the callback reply sets the session cookie and its page says "Signed in as" the character's name and that the tab can be closed

#### Scenario: The session is never in a page or URL

- **WHEN** the callback finishes a web sign-in
- **THEN** neither the page, its address, nor any JSON reply carries the session value

#### Scenario: The pilot adds a character

- **WHEN** a signed-in pilot starts adding a character on the web and approves it on EVE's page
- **THEN** the callback adds the character, its page says the character was added, and the starting tab shows the character in the account with no press

#### Scenario: The pilot grants the skills permission

- **WHEN** a signed-in pilot starts the skills permission on the web and approves it on EVE's page
- **THEN** the callback stores the grant, its page says the permission was granted, and the starting tab shows the skills permission as granted with no press

#### Scenario: The starting session signed out first

- **WHEN** the session that started an add-character attempt has ended before its callback
- **THEN** the callback adds nothing and its page says "The character wasn't added. Sign in and try again."

### Requirement: The session cookie is HttpOnly and same-origin

The session cookie SHALL be named with the `__Host-` prefix and set with Secure, HttpOnly, SameSite=Strict and Path=/, without a Domain. Its Max-Age SHALL end no later than the session's expiry. The server SHALL accept it only for the install's own origin. Browsers send it to every port of the hostname, so a production install SHALL use a hostname that serves only Kaname; plain `http://localhost` SHALL be allowed only for local development.

#### Scenario: The cookie's attributes

- **WHEN** the callback sets the session cookie
- **THEN** its Set-Cookie has the `__Host-` name, Secure, HttpOnly, SameSite=Strict, Path=/, no Domain and a Max-Age no longer than the session's remaining lifetime

#### Scenario: A reload keeps the pilot signed in

- **WHEN** a signed-in pilot reloads the page before the session expires
- **THEN** the app confirms the session with the cookie and shows the page at the same address, signed in

#### Scenario: The deploy guide names the hostname rule

- **WHEN** an operator reads the deploy guide's web section
- **THEN** it says Kaname needs a hostname of its own, that another service on another port of that hostname would receive the session cookie, and that `http://localhost` is for local development only

#### Scenario: The session has expired

- **WHEN** the browser sends a cookie whose session has expired or was revoked
- **THEN** the viewer check reports sign-in required and the sign-in page is shown

### Requirement: Cookie-authenticated calls are refused from other sites

A call that authenticates with the session cookie SHALL be an HTTP request carrying exactly one Origin header equal to the install's origin and exactly one of the app's cookie marker header. A call missing either, repeating either, carrying another origin, carrying a bearer header as well, or arriving over a streaming connection SHALL NOT be authenticated by the cookie and SHALL change nothing. Kaname SHALL refuse a missing Origin itself, because Serverpod's cookie mode admits one.

#### Scenario: The app's own call

- **WHEN** the web app makes an RPC or account call with the cookie, its marker header and its own origin
- **THEN** the call is authenticated as the cookie's session

#### Scenario: A cross-site form

- **WHEN** another site submits a form or script request to a Kaname account route or RPC while the browser holds a live session cookie
- **THEN** the request is not authenticated by the cookie and no state changes, whether the Origin is foreign, missing or the marker header is absent

#### Scenario: Mixed or repeated credentials

- **WHEN** a request carries a live session cookie with a bearer header too, two Origin headers or two marker headers, or opens a streaming connection with the cookie
- **THEN** the cookie does not authenticate it

### Requirement: A tab acts only as the session it shows

Every cookie call from the web app other than the viewer check SHALL name the tab's session by a non-secret reference from the viewer reply. On a mismatch the server SHALL change nothing: a route answers "session changed", an RPC is unauthenticated. After either, or any 401, the tab SHALL check the viewer, adopt the session it reports, and drop late replies made for the old one. A capability refusal SHALL NOT change the session.

#### Scenario: Another tab signs in as someone else

- **WHEN** a tab shows one account and another tab of the same browser signs in to a different account, and the first tab then reads its roster
- **THEN** the server refuses the read as session changed, and the first tab shows the new account after its viewer check, never the new account's roster under the old name

#### Scenario: Another tab signs in as the same character

- **WHEN** a tab shows a session and another tab signs in again as the same character, and the first tab then reads its roster
- **THEN** the server refuses the read as session changed, and the first tab shows the new session after its viewer check

#### Scenario: Signing out after another tab signed in

- **WHEN** a tab shows a session, another tab signs in again as the same character, and the first tab then chooses Sign out
- **THEN** the server ends only the first tab's session and leaves the new cookie in place, and the first tab checks the viewer and shows the new session

#### Scenario: A capability refusal

- **WHEN** a signed-in tab calls a route its account has no capability for
- **THEN** the tab shows the refusal and keeps its session

### Requirement: The starting tab notices a finished attempt

A web tab waiting on an attempt SHALL notice its outcome without a press: from a same-origin message from the callback page naming the attempt by a non-secret notice value, and when it regains focus. A message or focus during a check SHALL cause one more check after it. The tab SHALL ask the server for the outcome with its attempt proof and act only on that answer.

#### Scenario: The pilot closes the EVE tab

- **WHEN** the callback page reports success and the pilot returns to the starting tab
- **THEN** the starting tab is signed in at the address the pilot opened, and shows "Signed in as" the character's name

#### Scenario: The message is lost

- **WHEN** the starting tab does not receive the callback page's message and then regains focus after the attempt settled, whether it succeeded, was cancelled or failed
- **THEN** the tab asks the server for its attempt's outcome and shows it as above

#### Scenario: The message arrives during a check

- **WHEN** the callback page's message arrives while a focus-started check of the same attempt is still waiting for its reply, which says pending
- **THEN** the tab asks again after that reply and shows the outcome

#### Scenario: A forged message

- **WHEN** a same-origin message claims success but the server reports the attempt still pending
- **THEN** the tab stays on the waiting note and does not show a signed-in state

#### Scenario: The message arrives while the tab is still starting

- **WHEN** a signed-out tab is still on its first viewer check when the callback page's message arrives
- **THEN** the tab checks once more after that check and shows the session the server reports

### Requirement: A sign-in is confirmed only for the session it issued

A held sign-in outcome SHALL carry the reference of the session it issued. The starting tab SHALL show "Signed in as" that character only when its viewer check reports that same reference. If the viewer reports another session the tab SHALL show that session without the notice; if no session, the not-confirmed words.

#### Scenario: Another sign-in replaced the cookie

- **WHEN** an attempt's sign-in succeeded but another tab's sign-in set the cookie before the starting tab's viewer check
- **THEN** the starting tab shows the session the viewer reports and does not say "Signed in as" the first attempt's character

#### Scenario: The cookie never arrived

- **WHEN** the server recorded a sign-in but the starting tab's viewer check finds no session cookie, for example because the callback reply was lost
- **THEN** the starting tab says "Kaname couldn't confirm the sign-in. Try again." and offers the button again

### Requirement: A permission or add-character outcome refreshes what it may have changed

After a permission or add-character outcome, the starting tab SHALL reload, for the session its viewer check confirms, what the write may have changed: after an added character, an ownership change or an unconfirmed outcome, the account, roster and own history; after a grant, an ownership change or an unconfirmed outcome, the holder and permissions. With no session it SHALL show sign-in. It SHALL show the words only while it shows the starting session and epoch.

#### Scenario: An ownership change on add-character

- **WHEN** an add-character callback records that the character changed EVE accounts and links nothing
- **THEN** the starting tab reloads the account, roster, own history, holder and permissions, and says the character wasn't added

#### Scenario: A late outcome after the tab changed session

- **WHEN** an add-character attempt started by one session links a character after another tab's sign-in replaced the cookie, and the starting tab now shows the new session
- **THEN** the starting tab reloads its views and does not say the character was added

#### Scenario: Unconfirmed permission

- **WHEN** the starting tab hears that its permission outcome is unknown, its viewer check still reports the session that started the attempt, and no other change moved the epoch
- **THEN** the tab says Kaname couldn't confirm the change and reloads the account, roster, own history, holder and permissions

#### Scenario: Unconfirmed permission after the session was revoked

- **WHEN** a permission callback recorded that the character changed EVE accounts, which revoked the session that started the attempt, and its held outcome was lost, so the starting tab hears unknown
- **THEN** the tab's viewer check finds no session, and the tab shows the sign-in page without the couldn't-confirm words or any other permission words

#### Scenario: Cancelled in the tab, approved on EVE

- **WHEN** the pilot cancels the waiting note for an add-character attempt, then approves on EVE's page and the callback links the character
- **THEN** on the tab's next focus it reads the outcome, reloads the account, roster and own history, and drops any older roster page still arriving

#### Scenario: Unconfirmed add-character

- **WHEN** the starting tab hears that its add-character outcome is unknown, its viewer check still reports the session that started the attempt, and no other change moved the epoch
- **THEN** it says Kaname couldn't confirm the change, and reloads the account, roster, own history, holder and permissions

#### Scenario: An alt's permission finishes in a second tab

- **WHEN** a pilot asks for Skills for a linked alt, returns to another character's details and the first attempt settles
- **THEN** the app checks the original session and refreshes the affected authority without attributing the outcome to the character now open or changing the signer
- **AND** if the old session no longer matches, the app discards its private result and follows the current browser session

#### Scenario: The tab stops waiting before approval

- **WHEN** a pilot stops waiting for a web permission and the original EVE tab later completes a still-valid approval
- **THEN** closing the prompt does not undo the approval, and a subsequent authenticated read shows the committed state, not the dismissed prompt
- **AND** a later removal defeats the earlier approval even if the EVE tab finishes last

#### Scenario: A completion may have changed another linked character's membership

- **WHEN** an alt's approval or a Skills refresh proves a transfer, or the app cannot tell whether the write committed
- **THEN** the app reconciles the actor and affected membership, history and permission views without signing out an unaffected signer, replaying the write or disclosing the former target to another session

#### Scenario: An exact link outcome reaches its starting tab

- **WHEN** a new link settles and the original tab presents the attempt proof with its original live session
- **THEN** only that eligible tab receives the private result needed for Undo, never via the callback document, browser message, URL or a cookie readable by the app
- **AND** checking the same outcome again cannot grant another lifetime or replay a link

#### Scenario: Another sign-in replaces the cookie before collection

- **WHEN** the starting tab still knows its proof but a different session now holds the cookie, even for the same account
- **THEN** the server withholds private link details and Undo, and the app checks the viewer without transferring the old notice to the replacement

#### Scenario: Uncertain Undo while the browser changes sessions

- **WHEN** a tab reloads while Undo may have committed and another session has replaced the cookie
- **THEN** the tab continues recovery against only the former reference before loading a fresh viewer and never revokes the replacement or renders the old roster

### Requirement: The EVE tab goes to the return address when no tab answers

After a web sign-in succeeds, the callback page SHALL wait for an answer carrying the same notice, which coordinates tabs and does not prove its sender. Without one in time it SHALL open the return address itself, handing the issued session's reference to that tab only. That page SHALL say "Signed in as" the character only for that session, otherwise that another sign-in replaced it. An answer with another notice SHALL NOT stop it. A permission or add-character page SHALL never navigate.

#### Scenario: The starting tab was closed

- **WHEN** the pilot closed the starting tab before approving on EVE's page
- **THEN** after the wait the EVE tab opens the return address signed in and says "Signed in as" the character

#### Scenario: Another sign-in replaced the cookie first

- **WHEN** the starting tab was closed, the EVE tab said "Signed in as" one character, and before its wait ended another tab's sign-in, by another account or by the same character, replaced the browser's session
- **THEN** the EVE tab opens the return address showing the session the browser now holds, says another sign-in in this browser replaced it, and does not say "Signed in as" the first character

#### Scenario: The starting tab answers

- **WHEN** the tab that started the attempt answers the callback page's message
- **THEN** the EVE tab does not navigate and keeps saying the tab can be closed

#### Scenario: Another tab answers

- **WHEN** only a tab that did not start the attempt answers, with another notice value
- **THEN** the EVE tab still opens the return address after the wait

### Requirement: The server holds the return address

The server SHALL keep the return address with the attempt and use only that value. It SHALL accept a same-origin path with query and fragment whose JSON encoding is at most 1,024 UTF-8 bytes, that starts with one `/`, has no backslash or control character and names no scheme or host, and SHALL store `/` for anything else. The app SHALL send `/` for a longer address. No callback parameter SHALL change it.

#### Scenario: A deep link's address

- **WHEN** a sign-in starts from `/settings/access?tab=groups#members`
- **THEN** the EVE tab, if it navigates, opens `/settings/access?tab=groups#members`

#### Scenario: An address that leaves the origin

- **WHEN** an attempt is started with `//evil.example/`, `https://evil.example/`, `/\evil.example` or a path whose JSON encoding exceeds 1,024 bytes
- **THEN** the server stores `/` as its return address and `begin` still succeeds

#### Scenario: An address with markup

- **WHEN** an attempt is started from a path containing `</script><b>`
- **THEN** the callback page carries it as data, renders no markup from it, and the EVE tab opens that same path

#### Scenario: A return parameter on the callback

- **WHEN** a callback URL carries an extra parameter naming another address
- **THEN** the callback is refused as malformed and no address from it is used

### Requirement: Sign-out clears the session cookie

Signing out on the web SHALL end exactly the session the tab shows, by its reference, and clear the cookie when the request's cookie names that session. Without a confirming reply the tab SHALL stop acting as that session, say sign-out wasn't confirmed, offer Sign out again, and retry until the server confirms; until then it SHALL NOT adopt that session from a viewer check. A reload SHALL show whatever session the cookie holds.

#### Scenario: The pilot signs out

- **WHEN** the pilot chooses Sign out
- **THEN** the session no longer authenticates any call, the reply clears the cookie, and the sign-in page is shown

#### Scenario: The server cannot be reached

- **WHEN** the sign-out request fails
- **THEN** the sign-in page says "Sign-out couldn't be confirmed." with Sign out again, a focus check does not sign the tab back in, and the tab keeps retrying

#### Scenario: A retry is confirmed

- **WHEN** a retry or Sign out again reaches the server, whether it ends the session or finds it already gone
- **THEN** the tab checks the viewer and shows the sign-in page, or the session the browser now holds if another tab signed in

#### Scenario: The first sign-out ended the session but its reply was lost

- **WHEN** the server ended the session and cleared the cookie, the tab never saw the reply, and the tab retries
- **THEN** the server confirms the session is gone, and with no other session in the browser the plain sign-in page is shown

#### Scenario: Another tab signed in before the retry

- **WHEN** the first sign-out's reply was lost and another tab signed in before the retry
- **THEN** the retry ends only the first session, leaves the other tab's session and cookie in place, and this tab's viewer check then shows the other session

#### Scenario: A late sign-out reply in another tab's sign-in

- **WHEN** the server read this tab's cookie for its sign-out, another tab's sign-in then set a new cookie, and only after that did the sign-out reply arrive
- **THEN** that other tab's next call is refused as signed out and it shows the sign-in page; no call acts as the ended session

### Requirement: Each sign-in outcome has its own words

The callback page and the starting tab SHALL show each web attempt outcome in fixed words: signed in, as a guest, no access, cancelled, failed after approval, EVE down, ended, not confirmed, already on this account, already on another account, added, granted, not added, not granted, missing permission, wrong character. No page SHALL show a code, token or internal detail. "Nothing changed" SHALL appear only where the server committed nothing.

#### Scenario: Cancelled on EVE's page

- **WHEN** the pilot cancels on EVE's page
- **THEN** both tabs say "Sign-in cancelled. Nothing changed." and the starting tab offers the button again

#### Scenario: Failed after EVE approved

- **WHEN** EVE approved but Kaname could not verify the identity, or the proof expired before the sign-in was written
- **THEN** both tabs say "Kaname couldn't finish signing you in. Nothing was saved." and no session cookie is set

#### Scenario: EVE is down

- **WHEN** CCP's token exchange or signing keys cannot be reached
- **THEN** both tabs say "EVE Online's sign-in isn't answering. Try again when it's back." and nothing retries by itself

#### Scenario: The attempt ended

- **WHEN** the attempt expired before its callback, or its browser value was overwritten
- **THEN** the starting tab says "This sign-in ended before it finished. Nothing changed." and offers the button again

#### Scenario: The outcome was lost

- **WHEN** the server no longer knows the attempt, after a restart or once its held outcome was dropped
- **THEN** the starting tab checks the viewer and shows that session, or "Kaname couldn't confirm the sign-in. Try again.", and never says nothing changed

#### Scenario: A guest

- **WHEN** the signed-in account's member state is guest
- **THEN** the starting tab shows a notice "Signed in as" the name "as a guest" over the frame

#### Scenario: Already on another account

- **WHEN** a pilot's add-character attempt approves a character that belongs to another Kaname account with other characters (only add-character has this outcome)
- **THEN** both tabs say the character is already on another Kaname account and wasn't added, and nothing changed

#### Scenario: A permission or link whose result is lost

- **WHEN** the starting tab of an add-character attempt hears that the server no longer knows it, its viewer check still reports the session that started the attempt, and no other change moved the epoch
- **THEN** it says "Kaname couldn't confirm the change. Your account has been reloaded." and reloads the account, roster and permission views without repeating the change

#### Scenario: An uncertain permission outcome

- **WHEN** a permission result is lost and the tab confirms its starting session
- **THEN** it says the change could not be confirmed, and only claims the character's details were reloaded when that read succeeds
- **AND** if the reload fails, Check again reads the details without replaying the permission request

#### Scenario: EVE returns too little access

- **WHEN** EVE approves the requested character without the requested permission
- **THEN** the callback says "EVE didn't give Kaname the Skills permission. Nothing was saved." followed by "You can close this tab."
- **AND** the starting tab names Skills as the missing permission, offers a new attempt and shows no scope identifier

#### Scenario: A wrong approval ends in the EVE tab

- **WHEN** EVE approves a different character during a web permission request, including approval after returning control to the server
- **THEN** the callback says "You approved as another character, so go back to Kaname and try again there." followed by "You can close this tab."
- **AND** it shows no character name or number, does not tell the pilot to sign in and does not change the active session

#### Scenario: A different character approved on EVE

- **WHEN** the starting tab learns that the pilot selected another character on EVE
- **THEN** only an authenticated same-account check for that original session can provide the approved character's name to the initiating app
- **AND** if the check does not confirm membership the app says “another character” without identifying it or its account
- **AND** neither the callback page nor a read using only the attempt proof reveals the approved name or character number

#### Scenario: Repeating an existing link

- **WHEN** a current client adds an already linked character without changing membership
- **THEN** the starting tab distinguishes it from a new addition, names the approved character, explains switching at EVE and offers no Undo
- **AND** the callback page says the character is already on this account, not that it was added, while a tab from before the upgrade still settles as linked

### Requirement: The cookie shares the session's fixed expiry

A new web sign-in SHALL set the session cookie for the time remaining until the server's fixed 30-day expiry, rounded down to whole seconds. A viewer check, an account change or a page reload SHALL NOT extend the session or reset the cookie lifetime.

#### Scenario: The callback finishes after session creation

- **WHEN** the server issues a session and writes the cookie later
- **THEN** the cookie's Max-Age is the whole seconds still left of the original 30 days, not 30 days from the reply

#### Scenario: Use near expiry

- **WHEN** a pilot uses Settings just before expiry and asks for the viewer at expiry
- **THEN** the earlier call issues no renewed cookie and the viewer reports sign-in required

### Requirement: A connected app explains a lost session without guessing the cause

If a viewer check confirms loss of a previously shown session, the connected app SHALL explain that the pilot has been signed out, keep the destination and offer sign-in. It SHALL NOT infer why the session ended. A fresh visit without a session SHALL omit that explanation. When another tab replaces a session while the list is open, the account page SHALL discard the old view and explain the replacement.

#### Scenario: An open page loses its viewer

- **WHEN** expiry, remote sign-out or eviction ends the shown session and a viewer check confirms its absence
- **THEN** the app offers sign-in back to the requested page and gives the same explanation in each case: "A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places."

#### Scenario: No previous viewer

- **WHEN** the pilot opens a new tab or starts the native app without a session
- **THEN** the sign-in page does not claim the pilot was just signed out

#### Scenario: The same character signs in elsewhere in the browser

- **WHEN** the session list is open and the viewer check finds a different session for the same character
- **THEN** the previous list and actions disappear, a dismissible notice identifies the tab change and focus returns to the section heading if it was in the list

### Requirement: A refusal checks the session that received it

A tab SHALL share an outstanding refusal check only among requests for the same shown session. A pending check for a replaced session SHALL NOT satisfy or clear a check for its replacement, even when both signed in through the same character.

#### Scenario: Concurrent refusals for one session

- **WHEN** two requests for the same shown session receive 401 or 409 before the first viewer check finishes
- **THEN** both wait for one viewer check and the tab adopts its confirmed result

#### Scenario: A focus check adopts another session during a refusal check

- **WHEN** a check for A is outstanding, focus adopts B, a request for B is refused, A's check finishes and a second B request is refused before B's check finishes
- **THEN** B gets its own check shared by both B refusals, A's answer changes nothing and the tab adopts B's check result

### Requirement: A settled write checks the browser even when the tab shows no session

When a tracked link or permission settles while the starting tab shows no session, the tab SHALL check the browser's viewer before counting the reload as complete. It SHALL respect pending sign-out and unlink recovery, retry an inconclusive reload on the next check and withhold the former session's notice and actions.

#### Scenario: A link finishes after another tab signs in

- **WHEN** focus signed the starting tab out, another tab established a new session and the old link settles as added
- **THEN** the starting tab checks the viewer and adopts the new session on that check without showing the old link's notice

#### Scenario: The old outcome was lost

- **WHEN** the tab shows no session and a tracked write settles as unknown while the viewer is unavailable
- **THEN** the reload remains pending and the next check adopts a confirmed new session without the former account's data or notice

#### Scenario: No cookie remains

- **WHEN** a grant settles after the starting tab lost its session and the viewer confirms no session
- **THEN** the tab stays on sign-in and shows no grant notice

#### Scenario: Recovery is not a signed-out tab

- **WHEN** an old write settles while sign-out or an ambiguous unlink still awaits confirmation
- **THEN** no viewer result can restore the old session or expose a roster before the required confirmation and fresh viewer check

### Requirement: Remote session controls use the shown cookie session

A web session list or remote sign-out SHALL require the same origin, cookie-mode marker and matching shown session as other protected cookie calls. It SHALL NOT use the exception that lets a tab end its own session by reference alone. A list entry key is neither a session reference nor a credential. It SHALL NOT authorize any action on its own. Remote actions SHALL NOT set or clear the session cookie.

#### Scenario: End a second browser

- **WHEN** a signed-in tab submits a valid request for a different session on its own account
- **THEN** the server ends that session without writing a cookie, even if another tab signs in while the request is in flight

#### Scenario: Sign out everywhere else from a browser

- **WHEN** a tab confirms signing out all other sessions under its own named cookie
- **THEN** the server retains the acting session and neither sets nor clears a cookie
- **AND** a missing cookie, cross-site request or mismatched tab reference cannot authorize the operation

#### Scenario: The cookie switched while Settings stayed open

- **WHEN** a tab names A but the cookie now names B, even on the same account
- **THEN** the server returns session changed with no list or mutation, and the tab rechecks the viewer

#### Scenario: A site or a reference tries to act alone

- **WHEN** a request relies on a session reference or a list entry alone, or uses cookie mode without the marker or the exact install origin
- **THEN** it cannot list or revoke any session

### Requirement: A signed-in pilot without access can check again

A signed-in account with member state none and no capability SHALL see, in place of the frame, a page saying they are signed in but have no access yet and should ask their Kaname admin, with Check again, Sign out and, on a desktop holding a reservation, Return. The callback page SHALL say the same when the server knows the account's standing, and otherwise only "Signed in as" the character. This page SHALL only change what is shown; every call SHALL still be authorized on its own.

#### Scenario: No access

- **WHEN** an account with member state none and no capability signs in
- **THEN** the callback page and the no-access page say to ask their Kaname admin, the app names the signing character, offers Check again and Sign out, and exposes neither Copy account ID nor an area

#### Scenario: Access is granted later

- **WHEN** the same account gains a capability through a group and the pilot reloads
- **THEN** the frame is shown at the address

#### Scenario: A desktop with a reservation has no access

- **WHEN** a desktop app holds a reservation for the signed-in character and the account has no access
- **THEN** the no-access page offers Return, and Return releases the reservation through the server's usual checks

#### Scenario: Check again on an existing session
- **WHEN** the server confirms newly gained access after a connected pilot presses Check again
- **THEN** the original destination opens subject to its own rights, or the start page opens when none was requested, without another EVE sign-in
- **AND** an ended session returns to sign-in instead

#### Scenario: The viewer still has no access
- **WHEN** a check confirms that the current viewer still lacks access
- **THEN** the app announces that result with the device-local time of the check and keeps focus on Check again
- **AND** the next press clears that result while waiting and leaves Sign out and any eligible Return action available

#### Scenario: A check fails or times out
- **WHEN** the server cannot answer within ten seconds or the check fails
- **THEN** the app keeps the previous no-access page, states that current access is unknown and permits another check without exposing any protected screen

#### Scenario: An earlier check arrives late
- **WHEN** an earlier answer arrives after a newer check, sign-out, server change or session replacement
- **THEN** it cannot open an area, erase the new session or replace the current result
