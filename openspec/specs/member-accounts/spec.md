# member-accounts Specification

## Purpose

Give an install's connected members one Kaname account they can reach through any of their linked EVE characters. Keep account membership separate from CCP ownership and ESI holder authority.

## Requirements

### Requirement: Any linked character signs in to the same account

Connected sign-in SHALL resolve a linked character's account only for a verified claim matching its stored owner and if the character is not blocked. A blocked character SHALL still refuse a matching proof. A fresh verified transfer follows the first-sign-in rule for a new account. A character without an account SHALL start a new account with itself as main after successful sign-in. A character SHALL belong to at most one account. A matching owner hash alone SHALL NOT establish linkage.

#### Scenario: First sign-in makes the signing character main

- **WHEN** a previously unknown character completes connected sign-in
- **THEN** the session reaches a new account with that character as its only member and main

#### Scenario: Main and alt resolve one account

- **WHEN** a main and an alt linked to the same account complete separate connected sign-ins with proofs matching their stored owners
- **THEN** both sessions identify the same Kaname account and each identifies its own signing character

#### Scenario: Matching owner hash does not link another character

- **WHEN** a different character with the same verified owner hash signs in without a link attempt
- **THEN** it does not gain access to the existing account and receives its own account if it has none

#### Scenario: Concurrent first sign-ins converge

- **WHEN** two valid attempts complete sign-in for the same previously unknown character with the same owner hash
- **THEN** every successful result reaches the same account and there is only one membership for that character

### Requirement: An upgrade preserves M2 character identities and live sessions

The M2 upgrade SHALL seed one account per M2 identity with that character as main. It SHALL preserve valid sessions with their original signing characters. It SHALL leave the verified owner, blocked status, character-specific opt-ins and holder assignments in place. An interrupted migration SHALL NOT leave a partially migrated set of accounts.

#### Scenario: Upgrading multiple M2 characters

- **WHEN** an M2 database contains separate character identities, live sessions, grants and holder assignments, including characters with the same owner hash
- **THEN** every identity has a different account, its valid sessions retain their original signing character and expiry, and the character-specific authorization and holder data still apply to the same characters

#### Scenario: Preserving blocked and expired authority during upgrade

- **WHEN** an M2 identity is blocked or an M2 session has expired at upgrade
- **THEN** the upgrade does not let the blocked character sign in, revive an expired bearer or give either access to another account

#### Scenario: An invalid legacy bearer points to a missing identity

- **WHEN** the M2 database contains a session whose signing identity is missing
- **THEN** the upgraded database rejects that bearer and still preserves live sessions with valid identities

#### Scenario: The upgrade stops partway through

- **WHEN** the upgrade fails before committing the account backfill
- **THEN** the database retains the M2 state with no partial membership or session remapping, and a successful later upgrade creates one account per identity

### Requirement: Linking requires fresh CCP proof and a live source session

A link SHALL start only for a live connected session and complete only for that same session, with the browser's proof and fresh verified CCP authorization for the alt; a native completion also needs the app's proof, and a web link finishes on the callback. An owner hash alone SHALL NOT link. A link SHALL keep the source session and character and request no ESI scopes. Linking SHALL NOT first claim a transferred character, issue a bearer, install an ESI grant, or change holder authorization.

#### Scenario: A signed-in member links an unlinked alt

- **WHEN** a signed-in member starts a link and completes fresh CCP sign-in with an unlinked alt using the initiating session and required proofs, and the alt is not awaiting its first sign-in after a transfer
- **THEN** the new character appears on the source account, its next connected sign-in reaches that account, and the linking session keeps its original bearer, signing character and main

#### Scenario: A canceled, stale or mismatched attempt makes no link

- **WHEN** the pilot cancels on EVE's page, or the callback is spent, expired, misbound, or the original session has expired, signed out or been revoked before the write is admitted
- **THEN** the attempt cannot change membership, sign in as the alt or activate a grant

#### Scenario: A link proof expires while the membership transaction waits for the release lock

- **WHEN** the attempt or verified proof expires before the transaction acquires the shared release lock it needs to record a first exclusion
- **THEN** the transaction writes neither membership nor exclusion evidence

#### Scenario: An authorization for a link cannot be used for another purpose

- **WHEN** a sign-in or scope authorization proof is submitted as a link, a link proof is submitted for sign-in or scope authorization, or a link attempt arrives with another session or unrequested scopes
- **THEN** Kaname refuses the mismatched operation without giving the caller a session, membership change or ESI grant

#### Scenario: A link start or completion is refused for the current viewer

- **WHEN** the link route denies authorization to start or complete a link
- **THEN** the app rechecks the same connected session and clears its roster and own history only if the viewer check confirms the session ended
- **AND** a live or temporarily unavailable viewer check leaves the connected session in place

#### Scenario: Forgetting a web link attempt in the tab does not cancel it

- **WHEN** the pilot cancels the waiting note in the starting tab and then approves on EVE's page while the attempt and its session are live
- **THEN** the callback links the alt for that session, and the starting tab finds the change on its next check

### Requirement: Only an eligible standalone account can supply an already linked alt

Fresh link proof for a character already on the source account SHALL leave membership unchanged. A character on another account SHALL move only if it is the sole linked character and its account has no durable product data, including group membership, delegated management or administrator authority. Diagnostic receipts SHALL stay with their original account and SHALL NOT prevent linking. The move SHALL end the old account's sessions atomically. Refusal SHALL NOT reveal other-account details.

#### Scenario: A previously signed-in alt joins from its standalone account

- **WHEN** a member completes a fresh signed-in link for a verified character on an eligible standalone account
- **THEN** the character joins the source account as an alt, its old sessions can no longer authorize requests, and a later sign-in through the alt reaches the source account

#### Scenario: An alt cannot be taken from another multi-character account

- **WHEN** the member completes CCP proof for a character on another account with a second character attached
- **THEN** the link is refused without moving characters, changing either main or disclosing the other account

#### Scenario: A singleton account with product data cannot be absorbed

- **WHEN** the member completes fresh CCP proof for the only character on another account that still owns durable product data, including a group membership, delegation or administrator assignment
- **THEN** the link is refused, and that account retains its main, sessions and product data

#### Scenario: Competing accounts try to link the same character

- **WHEN** two accounts complete fresh link attempts for the same alt concurrently
- **THEN** at most one account gains the alt, and the losing attempt neither moves an already linked character into its account nor revokes sessions belonging to the winner

#### Scenario: An archived group no longer prevents absorption

- **GIVEN** a standalone account's only durable assignments belong to one ordinary group
- **WHEN** an administrator archives that group and the account's character completes an otherwise eligible link to another account
- **THEN** the former account can be retired and no group grant or management authority follows the character

#### Scenario: An assignment and standalone retirement race

- **WHEN** a group assignment and an eligible link that would retire its target account contend
- **THEN** if the assignment commits first, the link is refused and the target account keeps its sessions and assignment
- **AND** if retirement commits first, the old account ID cannot receive the assignment

#### Scenario: An eligible direct move keeps Skills

- **WHEN** fresh EVE proof moves the sole character of an eligible account straight onto the receiving account
- **THEN** the character retains its server permissions and opt-ins under the same owner, and the receiving account can manage them
- **AND** no former session or pending approval gains authority on the receiving account, no credential is copied to another character and no historical receipt moves

### Requirement: The member selects and can replace a main

A live connected session SHALL be able to choose a non-blocked character linked to its own account as main. An account with any linked characters SHALL have one designated main from that roster. An account SHALL have no main only when no characters remain after transfer. Changing the main SHALL NOT switch the signing character, grant admin access or alter ESI authorization or holder state.

#### Scenario: Choosing an alt as main

- **WHEN** a signed-in member makes a linked alt their main
- **THEN** both sign-in paths show the new main, and each session's signing character and existing authority stay unchanged

#### Scenario: A main change targets a character that cannot be selected

- **WHEN** a main change names an unlinked, blocked or other account's character, including a character detached by a concurrent request
- **THEN** Kaname refuses the invalid selection without leaving the account with a main outside its membership

### Requirement: Unlinking ends the removed character's account access

A live session SHALL be able to unlink its account's non-main characters. Kaname SHALL refuse to unlink the main. Where the client can erase EVE access, it SHALL offer that choice for the checked permission and control state only. The server SHALL commit unlink, revocation of that character's sessions and any chosen server permission removal together. It SHALL preserve the reading assignment. A later sign-in as that character SHALL NOT regain the old account without a fresh link.

#### Scenario: Unlinking an alt

- **WHEN** a member unlinks an alt with live sessions
- **THEN** the alt leaves the roster, its existing sessions no longer authorize requests, other sessions remain valid, and a new sign-in through the alt starts a different account

#### Scenario: The member unlinks the alt they signed in with

- **WHEN** a signed-in alt unlinks itself while a different linked character is main
- **THEN** the app signs that session out and does not restore the old account from a late reply

#### Scenario: Unlinking leaves existing ESI authorization with the character

- **WHEN** the pilot keeps permissions when unlinking a character with a server grant, an opt-in or a device assignment
- **THEN** those records stay bound to that character and owner, former sessions can no longer use the server grant, and a device assignment still blocks server ESI

#### Scenario: The member tries to unlink the main

- **WHEN** an unlink request names the current main, including when it is the last character or an earlier main change has lost the race
- **THEN** membership and sessions stay unchanged and the app explains that the member must select another main first

#### Scenario: The acting bearer expires before the locked unlink check

- **WHEN** an unlink's acting bearer passed initial authentication but reaches expiry before the protected check under its session lock
- **THEN** the unlink changes no membership or holder state, and the transaction commits deletion of the expired acting session
- **AND** other sessions remain valid, and the expired bearer cannot access the roster or own history after a backward database-clock step

#### Scenario: Unlink and remove server permissions

- **WHEN** a pilot confirms unlink with removal for an alt with server access
- **THEN** the alt leaves the account, its grant and consent are gone, and neither a pending approval nor an older refresh can restore them
- **AND** on a later sign-in the character requires fresh EVE approval before reading and cannot see the previous character list

#### Scenario: Retirement fails

- **WHEN** the server cannot commit the chosen server permission removal or the membership change
- **THEN** neither change commits, no partial success is reported and no unrelated session is revoked

#### Scenario: An old confirmation cannot erase another grant

- **WHEN** ownership, membership, saved authority or control changes between the confirmation view and the protected write
- **THEN** the stale confirmation cannot remove a replacement grant or unlink a new membership, and the pilot must review the current state before trying again

#### Scenario: Undo keeps permissions

- **WHEN** the original live session redeems the new link’s proof through the dedicated Undo operation
- **THEN** undo preserves existing permissions and assignments, never revives a retired account and cannot use a default that deletes permissions

### Requirement: Connected Settings shows the account and its characters

Connected Settings SHALL open Account and characters on web and native instead of embedding the roster. Show the main and signing character separately. Check the live session on every page. Never use a cross-session roster revision token. Restart after local changes, rejecting older replies. Invalidation or a server change SHALL clear the roster. Late replies SHALL NOT restore it. Do not push changes to other sessions or show the roster in solo mode.

#### Scenario: A linked alt opens Settings

- **WHEN** an alt signs in to an account with a different main and opens Account and characters from Settings
- **THEN** the app identifies the main and signing character separately and provides the available link, main and unlink actions
- **AND** a server that supports member states supplies the account state and each available affiliation, without treating observation time as a Skills read

#### Scenario: The roster spans more than one page

- **WHEN** a signed-in member has more than 50 linked characters and requests the next roster page
- **THEN** each response supplies at most 50 characters for that account, the next page resumes after the previous cursor, and the main and signing character remain identified even off the current page
- **AND** on a server that supports member states, each page shows the state of the whole account and shows the main's and signing character's affiliation even when neither has a listed row on that page
- **AND** their missing observations use the same unknown-affiliation display as listed rows

#### Scenario: A late account reply crosses sign-out or server change

- **WHEN** a roster or mutation reply arrives after sign-out, session invalidation or a change of server
- **THEN** the app does not show that reply's character roster or account state or restore its session

#### Scenario: An old page reply arrives after unlink on the same session

- **WHEN** a page-two roster response containing an alt arrives after a non-self unlink has committed and the same session has restarted at page one
- **THEN** the app discards the old page and cursor and does not restore the removed alt or the old account state

#### Scenario: An affiliation observation is absent or has no alliance
- **WHEN** the roster shows a character without a saved observation and one whose saved observation has no alliance
- **THEN** the app distinguishes affiliation not yet known from a known corporation with no alliance

#### Scenario: The account changes state between roster reads
- **WHEN** the member refreshes the roster after a change to its derived account state or to an affiliation
- **THEN** the app replaces the previously displayed state and affiliation with the current server result

### Requirement: Own account state and affiliation share a roster snapshot

The server SHALL deliver account state and observed affiliation as one own-roster data class through a single exact live-session read. Both SHALL come from the same snapshot and only from the viewer's account, even for an admin. An architecture check SHALL reject production consumers bypassing the scoped read. Account and characters SHALL show the new data when available and preserve the original roster when an older server omits it.

#### Scenario: A concurrent refresh commits during a roster read
- **GIVEN** the read has just rechecked the exact live session and is held at an event barrier before either new field is queried
- **AND** its snapshot shows the account's only qualifying character as a member with an in-tree observation
- **WHEN** a fake CCP refresh commits an outside observation that leaves the account without a member or guest contributor, and the read is released
- **THEN** the admitted reply has the old state and old observation together
- **AND** the next read has state `none` and the new observation together

#### Scenario: An older lookup finishes after the stored observation
- **GIVEN** a newer ordered lookup has saved an affiliation and observation time
- **WHEN** a lower-order lookup completes later with valid but different data
- **THEN** the next roster reply contains the stored affiliation and its original observation time, and reports the state derived from that affiliation

#### Scenario: An older server omits the member-state fields
- **WHEN** Account and characters receives a successful older-server roster reply
- **THEN** it shows the main, signer and roster rows without member-state or affiliation labels
- **AND** a new-server reply with explicit `none` and no observation instead shows no membership and unknown affiliation

#### Scenario: An outbound reader bypasses the own-account scope
- **WHEN** production code outside the owning modules reads raw affiliation storage or calls the unscoped account-state reader
- **THEN** the architecture check fails and identifies the access

### Requirement: An ambiguous unlink requires session recovery

Local changes SHALL fence old roster replies and cursors. After an ambiguous unlink, roster and own history SHALL be withheld until the old session is confirmed revoked or absent, then shown only for a session whose viewer check follows that. A native app revokes with the old bearer; a web tab ends it by its reference, whatever the cookie holds, retrying until confirmed. Either way, revocation orders with an admitted unlink. Transport, auth and database failures confirm nothing.

#### Scenario: An old page arrives during ambiguous unlink recovery

- **WHEN** unlink has an ambiguous reply and a prior page-two reply arrives before recovery, during recovery, or after fresh sign-in
- **THEN** the app discards that reply and cursor. The first view of the fresh session reflects the settled membership

#### Scenario: Revocation orders with an unsettled unlink

- **WHEN** an unlink request is still pending when the same app asks to revoke the session
- **THEN** revocation confirms only after an already-admitted unlink settles or prevents a later unlink from using that session
- **AND** an inconclusive revocation reply leaves the roster and own history uncertain

#### Scenario: Revocation commits but its acknowledgment is lost

- **WHEN** the original server deletes the acting session but its acknowledgment is lost
- **THEN** the views remain uncertain. Retrying with the same bearer confirms that the exact session is absent, and another live session stays valid
- **AND** the app resumes those views only after fresh sign-in

#### Scenario: Another tab replaces the cookie during web recovery

- **WHEN** an unlink in a web tab has an ambiguous reply and another tab of the same browser signs in before that tab recovers
- **THEN** the tab ends the old session by its reference, which confirms only after an unlink admitted under it settles and leaves the new session and its cookie in place
- **AND** the tab's roster and own history resume only for the new session, after that confirmation and a viewer check that follows it, and reflect the settled membership

#### Scenario: Web recovery with no cookie

- **WHEN** a web tab recovers from an ambiguous unlink and the browser holds no session cookie
- **THEN** the tab ends the old session by its reference, and an unlink arriving after that fails its session recheck

#### Scenario: Web recovery while the cookie names the old session

- **WHEN** a web tab recovers from an ambiguous unlink and the browser's cookie still names the old session
- **THEN** the tab ends that session, the reply clears the cookie, and the views resume only after a fresh sign-in

#### Scenario: No session survives web recovery

- **WHEN** a web tab's recovery ends the old session and its following viewer check finds no session
- **THEN** the sign-in page is shown, and the roster and own history appear only after a new sign-in

#### Scenario: The tab reloads while the unlink is still pending

- **WHEN** a web tab sent an unlink, has no reply yet, and reloads
- **THEN** the reloaded tab still withholds the roster and own history and recovers the old session before showing them

#### Scenario: Web recovery reply is lost

- **WHEN** the server ends the old session but the reply does not arrive
- **THEN** the tab keeps the views withheld and retries, and the next reply confirms the session is gone

### Requirement: Roster reads do not queue

The server SHALL admit at most four roster requests before bearer database authentication, and at most one in-flight roster page per authenticated account. A request outside those bounds SHALL receive typed busy without waiting or partial data. Ingress overflow SHALL start no bearer DB authentication; account overflow SHALL start no roster page work.

#### Scenario: A remaining slot admits a roster page

- **WHEN** a live session's account has no roster read running and a server slot is free
- **THEN** it can read its next bounded page

#### Scenario: The global ingress limit refuses before bearer authentication

- **WHEN** four roster requests are admitted and their bearer database lookups are held, then a fifth roster request arrives
- **THEN** it receives busy and starts neither a bearer database lookup nor a roster page

#### Scenario: The same account cannot occupy multiple page slots

- **WHEN** an account's page is held and another live session from that account asks for a page while an ingress slot remains
- **THEN** the second session receives busy and starts no page work
- **AND** a different account can use a free slot and the first account can read again once its held page settles

### Requirement: Verified transfer ends the old account membership

Kaname SHALL detach the character and revoke all sessions that signed in through it in the same operation. It SHALL keep the old account and its data and leave other signers' sessions valid. If its main transfers, Kaname SHALL designate the remaining unblocked character with the lowest CCP ID, or the remaining blocked character with the lowest ID if none are unblocked. An empty account SHALL keep its ID and lose its main and sign-in path.

#### Scenario: A transferred alt leaves its account

- **WHEN** Kaname accepts a verified owner change for a linked alt
- **THEN** the alt leaves its old roster, none of its old sessions authorize new work, and the account keeps its main and sessions signed in through other characters

#### Scenario: A main transfers while other characters remain

- **WHEN** the main transfers and the old account still has other characters
- **THEN** the next roster read identifies the unblocked remaining character with the lowest CCP ID as main, without changing the account ID, signing characters or authority of remaining sessions
- **AND** if all remaining characters are blocked, the one with the lowest ID becomes main without becoming eligible to sign in

#### Scenario: The only character transfers

- **WHEN** the last character leaves an account through transfer
- **THEN** the account retains its ID and records with no main, and no sign-in through the transferred character can open that account

#### Scenario: Main selection overlaps transfer

- **WHEN** an account's main selection and a transfer for one of its characters overlap
- **THEN** the resulting main belongs to the account if it still has characters, and no successful selection after the transfer can set the detached character as main

### Requirement: Only ordinary connected sign-in first claims a transferred character

A transferred character SHALL have no new membership until ordinary connected sign-in completes for its verified owner. That sign-in SHALL start a fresh account with the character as main, including when it also detects the transfer. Kaname SHALL NOT reuse or redirect the old account. Normal linking SHALL be available after this sign-in.

#### Scenario: Connected sign-in detects the transfer and claims the character

- **WHEN** an ordinary connected sign-in completes with the required proofs and verifies a fresh owner change
- **THEN** it returns a session on a fresh account with the transferred character as its main, and the old account remains separate

#### Scenario: Link detects transfer but cannot claim the character

- **WHEN** a signed-in link is the first operation to verify the owner change, or a later link attempts to claim that character before it completes ordinary sign-in
- **THEN** the character has no attached account, the link does not issue a session or reveal the old account, and a subsequent ordinary sign-in can start a fresh account

#### Scenario: Refresh or scoped authorization detects transfer

- **WHEN** a connected scoped authorization or a server refresh is the first operation to verify a fresh owner change
- **THEN** no new account or grant is created until the new owner completes ordinary connected sign-in, and they need a separate scoped authorization to enable server ESI under the existing policy and holder rules

### Requirement: Connected Settings shows the viewer's account identifier

The account page and the no-access page SHALL let the signed-in pilot copy the exact Kaname account ID for assignment. Never substitute a character ID. Neither the ID nor a fragment SHALL appear visually or in spoken feedback. A viewer or origin change SHALL invalidate the action and dismiss feedback.

#### Scenario: Main and alt share one assignable identifier

- **WHEN** a member uses two independent sign-ins with different linked characters of one account
- **THEN** Copy account ID writes the same value to the clipboard in both sign-ins, distinct from the signing character's ID

#### Scenario: The viewer changes while opening Settings

- **WHEN** a connected account reply arrives after sign-out or a server change
- **THEN** no action copies the old ID

#### Scenario: The clipboard accepts or refuses the write

- **WHEN** the current pilot presses Copy account ID
- **THEN** success changes the button for 2.6 seconds and allows copying again, while failure offers retry without an ID or a manual copy fallback
- **AND** if the session changed during the write its result is not announced to the new pilot

### Requirement: Connected Settings lists this account's live sessions

Account and characters SHALL list all live sessions on the pilot's account, across linked characters, after Your access. This requires no admin capability. It SHALL mark this browser or app first and show its expiry day only there. Other entries SHALL follow in order of most recent use, unknown last. It SHALL show client, system, signer and approximate use when known, never credentials, end references, database IDs or another account's sessions.

#### Scenario: An alt inspects the account

- **WHEN** a pilot signs in with an alt and opens Account and characters with several sessions on both main and alt, including two with identical labels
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

Account and characters SHALL remain usable while loading sign-ins. Show more SHALL append entries and focus the first new action. A paging failure SHALL preserve entries and allow retry. Load failures and no-list refusals SHALL make no claim about earlier sign-outs. Unknown details SHALL remain visibly unknown. Matching descriptions SHALL use signer and last use where possible. Buttons SHALL identify their session to screen readers without relying on colour or position.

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

- **WHEN** a single or bulk remote sign-out succeeded or may have committed, the pilot returns to Account and characters with the same credential and the first page fails
- **THEN** the app reports the load failure without claiming that nothing was signed out

#### Scenario: An older server has no list

- **WHEN** a connected app asks for sessions and the route returns 404
- **THEN** Account and characters explains that the server needs an update and that the pilot can still sign out from the character menu, without a retry button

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

Account and characters SHALL let the pilot sign out this session through normal sign-out or revoke one other session. Remote revocation SHALL require the exact live acting session and a distinct target on its account at admission. It SHALL NOT clear a cookie, alter EVE permissions or affect any other session. The server SHALL confirm success only after commit. No response SHALL tell the caller whether a missing target belongs to another account.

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
- **AND** this read suspension applies on the account page

### Requirement: A pilot can sign out everywhere else

Account and characters SHALL offer Sign out everywhere else below the other sessions or beside Try again on a busy or unavailable first page, except during result recovery below. It SHALL ask for confirmation. One operation SHALL keep the exact live actor and end all other sessions on its account together, including other characters and unloaded pages. It SHALL affect no other account or EVE grant. The client SHALL NOT send a series of per-entry revocations.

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

- **WHEN** the pilot presses Escape after dispatch, then leaves Account and characters by Back or another route
- **THEN** Escape does nothing, navigation closes the question and the app tracks the original request without cancelling or repeating it

#### Scenario: Refusal after leaving the dialog

- **WHEN** the server refuses a dispatched request after the pilot leaves the question
- **THEN** on return or as soon as the refusal arrives in Account and characters the app reports it above the list without waiting for the read, in place of any earlier uncertainty message
- **AND** if no fresh list or confirmed success has resolved an earlier uncertain result, dismissing the refusal shows that uncertainty again with Check again
- **AND** only the message offers Sign out everywhere else, a failed list below offers only Try again, and the refusal persists across visits and cancellation until dismissal or a new confirmation for that credential
- **AND** the first return to a waiting refusal focuses its action after ordinary navigation, even over an addressed section, without taking focus again on later visits or when a refusal arrives on screen

#### Scenario: Return to Settings before the result arrives

- **WHEN** the pilot leaves Account and characters after sending the bulk request and returns with the same credential before it settles
- **THEN** the app shows that sign-out is in progress without reading a list, offering a second bulk action or claiming that nothing was signed out
- **AND** once the request settles it reads a fresh list and reports the result once
- **AND** if the operation finished while Account and characters was closed, the app reports the result once on return, keeping a refusal visible until the pilot acts

#### Scenario: Return to Settings with an uncertain result

- **WHEN** the pilot leaves Account and characters and returns with the same credential before a fresh list or later confirmed success resolves the uncertainty
- **THEN** a failed reload shows both messages and offers Check again and Sign out everywhere else, never claims that nothing was signed out and never replays the operation
- **AND** no entries from the earlier visit remain, and a later successful explicit check clears both messages
- **AND** if the returning read succeeds, the app explains the lost reply once above fresh rows when others are present and shows no message when only this session remains

### Requirement: Settings opens the selected character's EVE details

Every connected card SHALL open details from More, including the main and blocked characters. Show only that character's permission, actual controller and available actions in words. The pilot SHALL be able to use the controls with a keyboard and screen reader on wide and narrow layouts. This change adds no automatic Skills read.

#### Scenario: Open and close details

- **WHEN** a pilot opens More on a linked character or taps its card on a phone
- **THEN** the app focuses that character's name, shows loading before the current data arrives, and presents details alongside the roster when wide or over it when narrow
- **AND** closing returns focus to the initiating control or the page heading if it has gone

#### Scenario: Details unavailable

- **WHEN** the details request fails or returns unusable data
- **THEN** no stale permission or enabled action appears, and Try again requests only that character's current details
- **AND** an unsupported server instead gets an update message without a retry or a signer-only fallback

#### Scenario: A blocked character still has saved server access

- **WHEN** the pilot opens a server-blocked character that the server controls
- **THEN** the app explains the earlier owner conflict without claiming to know the current owner, offers Remove only for saved access and offers no grant, renewal, move or read

#### Scenario: Approval and removal are separate actions

- **WHEN** the pilot approves Skills for the target
- **THEN** the permission row offers Remove and the pilot can press Read skills without any request for skills data on approval alone
- **AND** when access needs renewal the app offers Allow again and Remove instead of a working read

#### Scenario: Confirm removing required Skills

- **WHEN** the pilot chooses Remove for a required permission
- **THEN** the dialog starts on Cancel, explains that Skills will stop working and that reading again needs fresh approval, and still allows removal
- **AND** a confirmed removal changes that row without changing the character list or unrelated access

#### Scenario: A removal does not receive a definite answer

- **WHEN** a removal is refused before commit or the reply is lost
- **THEN** neither case claims that access remains usable, the definite refusal offers a new attempt and the uncertain case offers a read-only check

#### Scenario: Desktop not ready

- **WHEN** the desktop has no local EVE registration or cannot open its credential store
- **THEN** the app offers the registration field or explains the storage problem instead of starting a move

### Requirement: Unlink explains which permissions can be removed

Remove from account in character details SHALL require confirmation for the selected character and offer removal of permissions the pilot can erase there, selected initially. Another computer's permission SHALL NOT be removed or represented as removable. Cancel SHALL leave both permission and membership unchanged.

#### Scenario: Check before unlink

- **WHEN** a pilot presses Unlink
- **THEN** the app checks current control and saved access before confirmation, with Cancel available, and a failed check leaves the character untouched with a retry
- **AND** if nothing is saved the confirmation has no permission choice

#### Scenario: Self-unlink

- **WHEN** the target is the signing character
- **THEN** the confirmation explains that this signs the pilot out here and on all sessions using that character, and the final button says “Remove and sign out”

#### Scenario: Blocked target

- **WHEN** the target is blocked on the server
- **THEN** the confirmation explains that it cannot sign in or be added while blocked, and still offers to erase any saved permission controlled here

#### Scenario: The pilot changes the default

- **WHEN** the pilot clears the initial removal choice and confirms unlink
- **THEN** the request keeps permissions even after the character leaves the roster

#### Scenario: Another computer controls the grant

- **WHEN** the pilot confirms unlink away from the original computer
- **THEN** the confirmation explains that it cannot remove that computer’s permission, offers no deletion choice after confirmed handover and neither deletes device access nor releases the assignment

#### Scenario: The original computer controls the grant

- **WHEN** the pilot chooses removal while unlinking on the computer that controls the target
- **THEN** that computer stops and erases its local permission without surrendering the assignment or proof
- **AND** a failure to confirm local retirement cannot be presented as a completed removal

#### Scenario: Keep control on the original computer

- **WHEN** the original computer controls the character being removed
- **THEN** the confirmation explains that it stays in control and the pilot can cancel and give reading back first if the target is eligible
- **AND** the app never releases the assignment or deletes the recovery proof as part of unlink

#### Scenario: Unlink during an unresolved local move

- **WHEN** the original computer cannot confirm a move, a local stop or a release and the server supplies a current unlink snapshot
- **THEN** the pilot can unlink without a permission choice after a warning that access may stay, and no move, release or cleanup runs as part of the unlink
- **AND** a later change of control before the protected write refuses the stale request

#### Scenario: Server access remains while parking

- **WHEN** the server has recorded a move but still holds a permission or opt-in and this app has no uncertain local move
- **THEN** unlink offers to remove only that server access, preserving the original computer's move and proof
- **AND** if only consent remains, the choice describes clearing it without claiming to know past approvals

#### Scenario: The local stop or release is unconfirmed

- **WHEN** the original computer cannot prove it stopped, or it proved parking but cannot confirm the release
- **THEN** the first case warns that local permission may remain and the second warns that the server might hold access, and neither offers a deletion choice
- **AND** cancelling permits recovery of that same move before unlinking

#### Scenario: Local retirement is uncertain

- **WHEN** the pilot selects local deletion and the original computer cannot confirm it
- **THEN** the app reports that it did not send unlink, without claiming that membership is unchanged, and lets the pilot check again or explicitly choose to keep access

#### Scenario: A refusal after local retirement

- **WHEN** the local deletion succeeded and the server refuses the unlink
- **THEN** the app says the local permission was removed, does not claim that nothing changed and checks current details instead of assuming the previous controller or offering a stale confirmation

#### Scenario: A lost unlink response

- **WHEN** an unlink involving permissions has an uncertain response
- **THEN** existing unlink recovery also withholds private character details and Skills results, and it never repeats the unlink or applies the choice to a replacement session
- **AND** the app explains any confirmed local deletion or the conditional effect of the server request, never infers its success from a later roster and accepts a replacement browser session only after the existing recovery checks
- **AND** a replacement session shows only its own account with no prior removal message or announcement

#### Scenario: The pilot confirms removal on a server that predates permission choices

- **WHEN** the app confirms that a server supports only the earlier unlink operation
- **THEN** it explains that all permissions remain, offers no deletion choice and sends only that earlier operation on explicit confirmation
- **AND** no failed or uncertain permission-aware unlink ever falls back to this operation

#### Scenario: Another call ends the session during local deletion

- **WHEN** deletion on the controlling computer succeeds but the original session ended before the app could send the unlink
- **THEN** the app sends no unlink and displays and speaks the alert “Your sign-in ended. This computer had already deleted its EVE permission for one character. Sign in again to check your characters.” only for that original loss, without a name, retry or claim about membership
- **AND** no replacement sign-in, different server, failed local deletion or lost unlink response receives that warning

#### Scenario: Removal feedback depends on what could be erased

- **WHEN** a pilot confirms removal while a computer may still have its own permission, including independent reading or a server still stopping
- **THEN** success reports account removal without saying all permissions were removed, even when the server also deleted its own grant
- **AND** only a confirmed deletion covering all known permissions gets the longer notice

#### Scenario: The signer is removed

- **WHEN** the pilot confirms removing the signing alt and the server confirms the change
- **THEN** the dialog has warned about sign-out, the old account disappears and the sign-in page explains the removal without carrying it into another session

### Requirement: Unlink leaves independent reading alone

Removing a character SHALL NOT erase a separate local grant. The confirmation and outcome MUST distinguish what the server can delete from what stays on a computer.

#### Scenario: Removing a character leaves independent access intact

- **WHEN** a character has independent permission on this computer or a journal for another server
- **THEN** the confirmation explains that local access can continue and the deletion choice affects only saved server access
- **AND** the server-only deletion and removal while parking use the short success notice without claiming that all permissions were removed

#### Scenario: A stopped join has no assignment or permission choice

- **WHEN** the original computer stopped to join a server but never received a confirmed reply
- **THEN** the confirmation warns that the server may have taken over without describing a Return
- **AND** unlink offers no permission choice and retains the journal

### Requirement: Character pages agree across loads

Each ordered read SHALL supply up to 50 distinct linked characters, the total, main, signer and count of EVE rejections known to the server for one live session. List the main once, then those needing server renewal, then the rest. Sort each band by name with a stable tie break. Show more SHALL extend only the same view. A change across the boundary SHALL restart paging, not leave a gap or duplicate. Apply the same admission limits as for prior roster reads.

#### Scenario: Three pages with tied names and a signing alt

- **WHEN** the pilot loads 101 characters with a main needing approval, equal names across the boundary and the signer on the last page
- **THEN** the responses contain 50, 50 and one character in the defined order, the totals include the main once and all 101 distinct cards appear by the end
- **AND** each ordinary successful continuation focuses the first new card and announces the addition, with loaded and total counts until the last page reports all loaded

#### Scenario: An unseen character moves forward or a visible one moves back

- **WHEN** a renewal starts or ends, a name changes, a main changes, a character joins or leaves, or a transfer changes the roster between loads
- **THEN** the app keeps the original cards while rebuilding in pages of 50 from the top to the old count plus the requested 50 or the new end, even if the total did not change
- **AND** it swaps the prefix in one step and focuses the explanation above the first card, never splicing in late pages or restoring stale actions

#### Scenario: An affiliation sweep refreshes unchanged facts

- **WHEN** an affiliation sweep saves the same corporation and alliance between two page loads, changing only the observation time and lookup order
- **THEN** the next page appends normally without restarting, moving earlier cards or announcing a change

#### Scenario: An ordinary rebuild fails or the list changes again

- **WHEN** another change interrupts the rebuild
- **THEN** the app discards staging and starts over just once more, then on a further conflict or failed load labels the old cards, omits the count and focuses Try again for a new read from the top
- **AND** each old card action rechecks its exact target, and a credential change, known detachment or uncertain unlink immediately clears both runs instead of showing the older cards

#### Scenario: Busy, malformed or foreign continuation

- **WHEN** another session supplies a cursor, the cursor is invalid, or the account already has an active roster read
- **THEN** the server returns no page, never mixes sessions and admits no second simultaneous read for the same account, even across old and new interfaces

#### Scenario: Load failure and retry

- **WHEN** the first read is pending, fails, or a later page fails without invalidating earlier pages
- **THEN** the heading stays visible, Add waits on the initial page, loading longer than one second is announced once and retry is available on failure
- **AND** a later failure keeps valid cards and focus at retry, and session controls load independently, without a claim that nothing changed after an uncertain operation

#### Scenario: Mixed versions

- **WHEN** an earlier app asks a current server for its roster or completes a link
- **THEN** it receives the prior character-ID order, cursor and completion vocabulary
- **AND** a current app with a confirmed older server shows the available roles, names and actions, explains missing support and retains Add without Undo, without guessing order, totals, access or grants

#### Scenario: Earlier server reports link success

- **WHEN** an earlier server confirms a link with no distinction between new and existing membership
- **THEN** the app shows and speaks “The character you chose is on your account.” for 2.6 seconds with no name or Undo, never deduced from differences between pages

#### Scenario: No automatic downgrade

- **WHEN** an ordered request times out, is refused or returns an unusable payload, or a mutation fails
- **THEN** the app does not infer a legacy server, downgrade a write or replay it

### Requirement: Cards distinguish identity, access and reading

Account and characters SHALL show characters, Your access and Where you're signed in in that order. Cards SHALL show names, roles, membership, Skills permission, who reads and known activity without exposing IDs. Details SHALL retain the existing permission, handover, local recovery and removal checks. Pictures SHALL load directly from EVE, with public organisation names and tickers resolved through the server's ESI scheduler.

#### Scenario: Linked characters have different roles

- **WHEN** a pilot signs in as an alt and opens Account and characters
- **THEN** the page heading receives focus, Main and Signed in identify the right cards and each card reflects its own access, not the account's highest rank
- **AND** the one-character version explains adding alts and neither layout reads Skills automatically

#### Scenario: Partial public data or picture failure

- **WHEN** a portrait or logo is pending or unavailable, or a corporation or alliance lookup fails
- **THEN** the card keeps its space, uses initials for the portrait and a ticker or empty space for the logo, and distinguishes unknown names from no alliance
- **AND** it never substitutes a number, changes access on a failed name lookup or sends a Kaname credential to the image host

#### Scenario: Blocked or externally controlled character

- **WHEN** the account includes a blocked character or one assigned to another computer
- **THEN** details remain available, the blocked character has neither Make main nor Allow, and no card promises another computer is reading or discloses an unknown permission

#### Scenario: Limited and interrupted reading

- **WHEN** a card describes a character with no assignment, no current permission, changed rules or an interrupted handoff
- **THEN** it distinguishes nobody yet from an established controller that cannot read, never counts policy drift as rejection and offers continuation only on the computer with the matching journal
- **AND** unavailable rules or disabled Skills are explained once without implying a local grant is disabled, and an uncertain move makes no claim that the destination took over

#### Scenario: Some or all reading facts are unavailable

- **WHEN** one character's reading check fails
- **THEN** the card omits both uncertain facts, preserves its available roles and affiliation and offers retry for just that character, focusing More on success
- **AND** if all remote reading facts are missing one message replaces the repeated failures without disabling independent actions or bypassing the pre-removal check

#### Scenario: Choosing a main from details

- **WHEN** the pilot chooses Make main on an eligible alt
- **THEN** it submits once without confirmation and waits for success before promoting the card and changing the chip, keeping the signing character unchanged
- **AND** a refusal or lost reply never guesses the main, and removal on the only character or the current main stays disabled with the applicable reason

#### Scenario: A reload after Make main

- **WHEN** Make main is refused or loses its reply
- **THEN** the app reloads before naming a main, distinguishes the original, requested and a different current main, and never names a main after a failed reload
- **AND** Check again after a failed reload only reads, as it does after an uncertain Add

### Requirement: Adding a character distinguishes a new link from a repeated approval

Add a character SHALL start the same identity-only flow from the menu, page and palette. Explain switching characters at EVE before opening it. Report a new link, repeated approval, refused cross-account link, transfer or uncertainty distinctly for the initiating session. A successful move from an eligible single-character account SHALL explain its irreversible retirement and that permissions stay unchanged without implying control of a device.

#### Scenario: Link a new alt

- **WHEN** the pilot approves an unlinked character for the waiting account
- **THEN** the account refreshes, the pilot sees the added character's name and Undo, and no new permission was requested

#### Scenario: Existing, ineligible or transferred character

- **WHEN** EVE returns the main or another existing alt, a character on an ineligible account, or a character whose EVE owner changed
- **THEN** respectively the app explains switching at EVE, says in one sentence that the character belongs elsewhere and nothing changed, or requires that character to sign in separately first
- **AND** it offers no Undo, reveals no other account details and does not change the main

#### Scenario: An eligible standalone account closes

- **WHEN** the alt's sole previous account has no durable product data and fresh proof permits the link
- **THEN** the notice explains that Undo cannot restore the retired account and makes no claim to manage a permission held on another computer

#### Scenario: Add outcome unconfirmed

- **WHEN** the app cannot confirm the link
- **THEN** it requests current account data without replaying the write or inferring an Undo right and claims a reload only if one succeeded

### Requirement: Undo removes only the exact addition

For each confirmed new link the app SHALL offer Undo for eight active seconds, pausing when backgrounded, hovered or focused. The server SHALL require the original live session and exact link proof less than five minutes old, and reject after any intervening main change, detachment or relink. Undo SHALL apply unlink privacy and session recovery without deleting permissions or recreating a retired account.

#### Scenario: Undo before the notice expires

- **WHEN** the pilot focuses or hovers over the notice, then presses Undo within eight active seconds and the server admits it before the absolute deadline
- **THEN** focus was not stolen, Undo was next in tab order, and the notice remains pending through the single request
- **AND** the character leaves the account, its sessions end, its permissions remain and any retired account stays closed

#### Scenario: Expired or superseded proof

- **WHEN** the request reaches admission at five minutes or later, from another session, after a main change even if reversed, after unlink and relink, or after a prior successful Undo
- **THEN** it cannot detach a character or change permissions, and the app does not assume the character is still removable
- **AND** without a press the notice disappears at eight active seconds even if the server window remains open

#### Scenario: Refused or late Undo against a changed roster

- **WHEN** Undo expires or the server refuses before changing membership
- **THEN** the app refreshes, makes no claim that the alt is still here or removable and offers the account page only when outside it

#### Scenario: Unconfirmed Undo

- **WHEN** an Undo request may have committed but no trustworthy answer arrives
- **THEN** the app withholds earlier characters, sessions, results and history, runs the same exact-session recovery as unlink and never retries the mutation or transfers a notice to another viewer
