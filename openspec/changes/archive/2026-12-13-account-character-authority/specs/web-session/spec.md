## MODIFIED Requirements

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

### Requirement: Each sign-in outcome has its own words

The callback page and the starting tab SHALL show each web attempt outcome in fixed words: signed in, as a guest, no access, cancelled, failed after approval, EVE down, ended, not confirmed, already on another account, added, granted, not added, not granted, missing permission, wrong character. No page SHALL show a code, token or internal detail. "Nothing changed" SHALL appear only where the server committed nothing.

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
