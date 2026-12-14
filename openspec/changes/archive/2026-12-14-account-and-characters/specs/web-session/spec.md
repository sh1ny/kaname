## MODIFIED Requirements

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

### Requirement: An account without access sees why

A signed-in account with member state none and no capability SHALL see, in place of the frame, a page saying they are signed in but have no access yet and should ask their Kaname admin, with Copy account ID, Sign out, and on a desktop holding a reservation, Return. The callback page SHALL say the same when the server knows the account's standing, and otherwise only "Signed in as" the character. This page SHALL only change what is shown; every call SHALL still be authorized on its own.

#### Scenario: No access

- **WHEN** an account with member state none and no capability signs in
- **THEN** the callback page and the no-access page say to ask their Kaname admin, the page offers Sign out, and no area is reachable

#### Scenario: Access is granted later

- **WHEN** the same account gains a capability through a group and the pilot reloads
- **THEN** the frame is shown at the address

#### Scenario: A desktop with a reservation has no access

- **WHEN** a desktop app holds a reservation for the signed-in character and the account has no access
- **THEN** the no-access page offers Return, and Return releases the reservation through the server's usual checks

#### Scenario: An admin needs the pilot's ID before granting access

- **WHEN** the signed-in pilot without access chooses Copy account ID
- **THEN** only the exact viewer's ID goes to the clipboard, without showing or speaking it, and no Add action, character list, devices or management view opens
- **AND** the existing desktop Return and sign-out actions remain available under their previous conditions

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
