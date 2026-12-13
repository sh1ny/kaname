## ADDED Requirements

### Requirement: Connected Settings lists this account's live sessions

Connected Settings SHALL list all live sessions on the pilot's account, across linked characters, after EVE account. This requires no admin capability. It SHALL mark this browser or app first and show its expiry day only there. Other entries SHALL follow in order of most recent use, unknown last. It SHALL show client, system, signer and approximate use when known, never credentials, end references, database IDs or another account's sessions.

#### Scenario: An alt inspects the account

- **WHEN** a pilot signs in with an alt and opens Settings with several sessions on both main and alt, including two with identical labels
- **THEN** each live session is a distinct entry, each shows its own signing character, and only the pilot's exact session is current

#### Scenario: The current session predates the longer lifetime

- **WHEN** the server lists an older session as current
- **THEN** only that row shows the end day derived from its actual deadline in the device's local time, not a new 30-day estimate or the UTC day when it differs

#### Scenario: The list omits the deadline

- **WHEN** a compatible server returns the current entry without an end time
- **THEN** the app shows the entry without a date and does not infer a deadline

#### Scenario: More sessions than one page

- **WHEN** the pilot asks to see every page of an unchanged account
- **THEN** every live session is reachable once and the current session is identifiable without searching later pages

#### Scenario: Membership or session changes

- **WHEN** an alt has been unlinked or transferred, its signer is blocked or a session has expired or been revoked before the read
- **THEN** the list excludes those sessions, and a caller whose own session is no longer live receives no list

#### Scenario: A late page arrives after a viewer change

- **WHEN** a new session or server replaces the viewer while a page or action is outstanding
- **THEN** the old entries, results and actions cannot appear under the replacement, even for the same character

#### Scenario: No connected session

- **WHEN** a desktop without a configured server opens Settings
- **THEN** it neither offers nor requests connected sessions

### Requirement: The list stays usable while it loads

Settings SHALL remain usable while loading sign-ins. Show more SHALL append entries and focus the first new action. A paging failure SHALL preserve entries and allow retry. Load failures and no-list refusals SHALL make no claim about earlier sign-outs. Unknown details SHALL remain visibly unknown. Matching descriptions SHALL use signer and last use where possible. Buttons SHALL identify their session to screen readers without relying on colour or position.

#### Scenario: Only this session

- **WHEN** the server returns this session and no others
- **THEN** the pilot sees that no other sign-ins are active and can still sign out here

#### Scenario: More results fail and then load

- **WHEN** a later page fails and the pilot retries successfully
- **THEN** the earlier rows stay visible throughout, retry keeps focus on failure, and success announces the new rows and focuses their first sign-out action

#### Scenario: Duplicate labels and missing information

- **WHEN** two entries have the same browser, system and signer, or legacy entries lack a client description or time
- **THEN** the section explains how last use can distinguish entries, includes it in matching action labels and never invents missing facts

#### Scenario: Loading fails on the first page

- **WHEN** the initial load is unavailable or busy and the pilot retries successfully
- **THEN** the section reports only the load failure and then focuses the restored heading

#### Scenario: Loading fails after an earlier sign-out

- **WHEN** a single or bulk remote sign-out succeeded or may have committed, the pilot returns to Settings with the same credential and the first page fails
- **THEN** the app reports the load failure without claiming that nothing was signed out

#### Scenario: An older server has no list

- **WHEN** a connected app asks for sessions and the route returns 404
- **THEN** Settings explains that the server needs an update and that the pilot can still sign out from the character menu, without a retry button

### Requirement: List traffic leaves room for sign-out

The server SHALL allow at most one active session list read per account across all its characters. It SHALL reserve admission capacity for remote sign-out that list reads cannot consume. It SHALL refuse excess requests as busy without queueing or partial results and release capacity when work ends.

#### Scenario: Another character requests the same list

- **WHEN** a main has an active list read and an alt on the same account requests a page
- **THEN** the second request returns busy without reading a second page, and the account can load again when the first request ends

#### Scenario: List capacity is exhausted

- **WHEN** list reads occupy all their allowed slots
- **THEN** another list request returns busy but a pilot can still end a single session or sign out everywhere else using reserved capacity

#### Scenario: All capacity is exhausted

- **WHEN** the server has admitted its full allowance including sign-outs
- **THEN** the next operation returns busy without a database lookup, and a slot becomes available when an operation finishes or fails

### Requirement: A pilot can sign out one session at a time

Settings SHALL let the pilot sign out this session through normal sign-out or revoke one other session. Remote revocation SHALL require the exact live acting session and a distinct target on its account at admission. It SHALL NOT clear a cookie, alter EVE permissions or affect any other session. The server SHALL confirm success only after commit. No response SHALL tell the caller whether a missing target belongs to another account.

#### Scenario: End a browser from an app

- **WHEN** the pilot presses Sign out for a browser signed in as another linked character from a connected app
- **THEN** only that row waits and the request starts without a confirmation question
- **AND** after commit the browser cannot admit new work, its next viewer check requires sign-in, and the app and other sessions remain live
- **AND** work already admitted follows its existing completion rules

#### Scenario: Sign out this session

- **WHEN** the pilot selects the current entry
- **THEN** the app drops its authority and follows the same sign-out and recovery rules as the character menu

#### Scenario: The target vanishes or belongs elsewhere

- **WHEN** a pilot submits an entry for a session that already ended, was replaced or belongs to a different account
- **THEN** the result is the same as for an absent entry, with no change to any remaining session

#### Scenario: The acting session ends before admission

- **WHEN** another device ends the caller's session before its remote revocation passes the live check
- **THEN** the requested target stays live and the caller must check its viewer

#### Scenario: An uncertain result

- **WHEN** the reply is lost or the server cannot confirm whether the operation committed
- **THEN** the pilot sees no claim of success or failure and Check again reads the list without resending the action

#### Scenario: The server declined before acting

- **WHEN** the server confirms it refused the action before changing anything
- **THEN** the row explains the failure and offers a retry for the same entry without claiming that the session is still live

#### Scenario: Confirmed removal

- **WHEN** a remote session ends or the server confirms it was already gone
- **THEN** its row leaves the list with the corresponding announcement, and focus moves to the next row, previous row or section heading in that order

#### Scenario: A permission or character change is finishing

- **WHEN** an approval keeps the pilot from signing out here
- **THEN** this session's action explains why it is disabled and the other rows remain usable outside membership read suspension

#### Scenario: Controls during unlink recovery

- **WHEN** the result of removing a character is unknown
- **THEN** session management neither bypasses recovery nor reveals any signing character until recovery allows a fresh read
- **AND** this read suspension applies in Settings and follows the controls when they move to the account page

### Requirement: A pilot can sign out everywhere else

Settings SHALL offer Sign out everywhere else below the other sessions or beside Try again on a busy or unavailable first page, except during result recovery below. It SHALL ask for confirmation. One operation SHALL keep the exact live actor and end all other sessions on its account together, including other characters and unloaded pages. It SHALL affect no other account or EVE grant. The client SHALL NOT send a series of per-entry revocations.

#### Scenario: Confirm with several characters and pages

- **WHEN** the pilot confirms while sessions for two linked characters extend beyond the loaded page
- **THEN** one operation ends every other session on the account, including unseen entries, leaving this exact session, unrelated accounts and EVE permissions intact
- **AND** after commit the ended sessions cannot admit new work

#### Scenario: Nothing else to end

- **WHEN** no returning refusal is pending and the list contains only this sign-in, is unsupported or is still loading its first page
- **THEN** the bulk action is absent

#### Scenario: The list cannot load

- **WHEN** the first page is busy, unavailable or unusable and the pilot confirms Sign out everywhere else
- **THEN** the app sends one bulk request without needing a loaded list or waiting for a retry and reports its result separately from the list failure
- **AND** neither the control nor the question claims that other sign-ins exist, and a refusal makes no claim about the result of an earlier sign-out

#### Scenario: Cancel

- **WHEN** the pilot opens the question and cancels with the button or Escape
- **THEN** the app sends no request and returns focus to the control that opened it

#### Scenario: A single sign-out is still pending

- **WHEN** the pilot confirms while a row action is in flight
- **THEN** the app rechecks the acting session and sends once immediately without waiting for the row action
- **AND** the server serializes both deletions under the account lock, and the bulk action covers the target in either order
- **AND** the app suppresses overlapping row feedback and shows only the bulk outcome unless the bulk action was definitely refused

#### Scenario: The viewer changes

- **WHEN** the acting session ends or the cookie and named session differ before admission
- **THEN** the server ends no other session, the app checks its viewer and no confirmation or result carries over to another session

#### Scenario: Another sign-in finishes before acceptance

- **WHEN** another session is issued after the pilot confirms but before the server accepts the operation
- **THEN** the operation signs that session out too, even though it was not visible at confirmation

#### Scenario: Another sign-in finishes after acceptance

- **WHEN** the server accepts the operation while another sign-in is in progress and the sign-in completes afterward
- **THEN** that new session stays live even if the pilot opened EVE before the operation
- **AND** if the refreshed list includes one or more new sessions the app explains why they remain and offers their sign-out actions

#### Scenario: Another session ends first

- **WHEN** the last other session ends before the server admits the confirmed action
- **THEN** the operation succeeds without changing this session and the app refreshes the list

### Requirement: Signing out everywhere else has one outcome

Bulk sign-out SHALL commit all changes or none. The app SHALL distinguish success, refusal, uncertainty and refresh failure. Each write requires confirmation. Checking SHALL NOT sign anything out. The app SHALL remember uncertainty in memory without rows or account data and clear it on a fresh list, a later confirmed success or a change of origin or credential.

#### Scenario: An alt joins during sign-out

- **WHEN** a link changes membership after the pilot sends the bulk action but the same credential remains on the same server
- **THEN** the app refreshes the entries for that membership and reports the bulk result once, whether the refresh or result arrives first
- **AND** an unconfirmed outcome still offers a read-only check, never an automatic second sign-out

#### Scenario: A bulk refusal restores a row outcome

- **WHEN** the bulk request is definitely refused while a single sign-out overlaps it
- **THEN** the current row reflects its own result whether it arrived first or last, including Check again for a lost reply
- **AND** the app never restores an old row after a membership change, refresh or replacement

#### Scenario: A different credential takes over

- **WHEN** a new session replaces the actor while the bulk result is outstanding, even for the same signing character
- **THEN** the app discards the old result and never presents its rows or notices under the new credential

#### Scenario: Only the refresh fails

- **WHEN** the server confirms the operation and the following list read fails
- **THEN** the app reports success and the separate load failure without claiming that no sessions ended

#### Scenario: A server error interrupts deletion

- **WHEN** the server fails after beginning deletion but before the transaction can commit
- **THEN** no subset of the target sessions is revoked by that request and no success is reported

#### Scenario: Definite refusal before any change

- **WHEN** the server explicitly rejects the operation before writing while the original question is open
- **THEN** the question stays open, announces the refusal without claiming other sessions are still live and offers Cancel or Try again, with retry counting as a new confirmation

#### Scenario: The result is unknown

- **WHEN** the reply is lost, times out or does not establish a result while the original question is open
- **THEN** the question closes, any loaded rows keep their individual actions and Check again replaces the bulk action
- **AND** without a list the app shows both the load failure and uncertainty without claiming other sessions exist, and offers only Check again
- **AND** checking reads a fresh list without replaying the write or claiming an outcome, even if a new session has appeared

#### Scenario: Checking fails after an uncertain sign-out

- **WHEN** a pilot checks an unconfirmed result from either a loaded or unavailable list and the check fails
- **THEN** the app keeps focus on Check again, shows both messages and offers Sign out everywhere else beside it
- **AND** only a fresh press and confirmation may send another sign-out, without waiting for a running check, and cancelling leaves the earlier uncertainty in place

#### Scenario: Leave during sign-out

- **WHEN** the pilot presses Escape after dispatch, then leaves Settings by Back or another route
- **THEN** Escape does nothing, navigation closes the question and the app tracks the original request without cancelling or repeating it

#### Scenario: Refusal after leaving the dialog

- **WHEN** the server refuses a dispatched request after the pilot leaves the question
- **THEN** on return or as soon as the refusal arrives in Settings the app reports it above the list without waiting for the read, in place of any earlier uncertainty message
- **AND** if no fresh list or confirmed success has resolved an earlier uncertain result, dismissing the refusal shows that uncertainty again with Check again
- **AND** only the message offers Sign out everywhere else, a failed list below offers only Try again, and the refusal persists across visits and cancellation until dismissal or a new confirmation for that credential
- **AND** the first return to a waiting refusal focuses its action after ordinary navigation, even over an addressed section, without taking focus again on later visits or when a refusal arrives on screen

#### Scenario: Return to Settings before the result arrives

- **WHEN** the pilot leaves Settings after sending the bulk request and returns with the same credential before it settles
- **THEN** the app shows that sign-out is in progress without reading a list, offering a second bulk action or claiming that nothing was signed out
- **AND** once the request settles it reads a fresh list and reports the result once
- **AND** if the operation finished while Settings was closed, the app reports the result once on return, keeping a refusal visible until the pilot acts

#### Scenario: Return to Settings with an uncertain result

- **WHEN** the pilot leaves Settings and returns with the same credential before a fresh list or later confirmed success resolves the uncertainty
- **THEN** a failed reload shows both messages and offers Check again and Sign out everywhere else, never claims that nothing was signed out and never replays the operation
- **AND** no entries from the earlier visit remain, and a later successful explicit check clears both messages
- **AND** if the returning read succeeds, the app explains the lost reply once above fresh rows when others are present and shows no message when only this session remains
