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
- **THEN** the former account can be retired and no grant or management authority follows the character

#### Scenario: An assignment and standalone retirement race

- **WHEN** a group assignment and an eligible link that would retire its target account contend
- **THEN** if the assignment commits first, the link is refused and the target account keeps its sessions and assignment
- **AND** if retirement commits first, the old account ID cannot receive the assignment

### Requirement: The member selects and can replace a main

A live connected session SHALL be able to choose a non-blocked character linked to its own account as main. An account with any linked characters SHALL have one designated main from that roster. An account SHALL have no main only when no characters remain after transfer. Changing the main SHALL NOT switch the signing character, grant admin access or alter ESI authorization or holder state.

#### Scenario: Choosing an alt as main

- **WHEN** a signed-in member makes a linked alt their main
- **THEN** both sign-in paths show the new main, and each session's signing character and existing authority stay unchanged

#### Scenario: A main change targets a character that cannot be selected

- **WHEN** a main change names an unlinked, blocked or other account's character, including a character detached by a concurrent request
- **THEN** Kaname refuses the invalid selection without leaving the account with a main outside its membership

### Requirement: Unlinking ends the removed character's account access

A live connected session SHALL be able to unlink a non-main character from its own account. The server SHALL revoke sessions that signed in through that character in the same committed operation. Kaname SHALL refuse to unlink the main until another main is selected. A later sign-in through the detached character SHALL NOT regain access to the old account without a fresh link. Unlinking SHALL NOT change its holder assignment, grant or opt-ins.

#### Scenario: Unlinking an alt

- **WHEN** a member unlinks an alt with live sessions
- **THEN** the alt leaves the roster, its existing sessions no longer authorize requests, other sessions remain valid, and a new sign-in through the alt starts a different account

#### Scenario: The member unlinks the alt they signed in with

- **WHEN** a signed-in alt unlinks itself while a different linked character is main
- **THEN** the app signs that session out and does not restore the old account from a late reply

#### Scenario: Unlinking leaves existing ESI authorization with the character

- **WHEN** the account unlinks a character with a server grant, an opt-in or a device holder assignment
- **THEN** those records stay bound to that character and owner, former sessions can no longer use the server grant, and a device assignment still blocks server ESI

#### Scenario: The member tries to unlink the main

- **WHEN** an unlink request names the current main, including when it is the last character or an earlier main change has lost the race
- **THEN** membership and sessions stay unchanged and the app explains that the member must select another main first

#### Scenario: The acting bearer expires before the locked unlink check

- **WHEN** an unlink's acting bearer passed initial authentication but reaches expiry before the protected check under its session lock
- **THEN** the unlink changes no membership or holder state, and the transaction commits deletion of the expired acting session
- **AND** other sessions remain valid, and the expired bearer cannot access the roster or own history after a backward database-clock step

### Requirement: Connected Settings shows the account and its characters

Connected ESI settings on web and native SHALL show the main, signing character and up to 50 linked characters per page. The server SHALL recheck the live session on every page request. Paging SHALL NOT use a cross-session roster revision token. Restarting paging after a local change SHALL fence older replies. Invalidation or server change SHALL clear the roster, and late replies SHALL NOT restore it. Kaname SHALL NOT push roster changes to other sessions or show this roster in solo mode.

#### Scenario: A linked alt opens Settings

- **WHEN** an alt signs in to an account with a different main and opens connected ESI account settings
- **THEN** the app identifies the main and signing character separately and provides the available link, main and unlink actions
- **AND** a server that supports member states supplies the account state and each available affiliation, and the app labels the stored time “Affiliation observed”

#### Scenario: The roster spans more than one page

- **WHEN** a signed-in member has more than 50 linked characters and requests the next roster page
- **THEN** each page shows at most 50 characters for that account, the next page resumes after the previous cursor, and the main and signing character remain identified even if neither is on that page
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

The server SHALL deliver account state and observed affiliation as one own-roster data class through a single exact live-session read. Both SHALL come from the same snapshot and only from the viewer's account, even for an admin. An architecture check SHALL reject production consumers bypassing the scoped read. Connected ESI Settings SHALL show the new data when available and preserve the original roster when an older server omits it.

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
- **WHEN** Settings receives a successful older-server roster reply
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

Connected Settings SHALL let a signed-in viewer copy their exact Kaname account ID for explicit group assignment. It SHALL NOT use a CCP character ID in its place or show the account ID after sign-out, session invalidation or a server change.

#### Scenario: Main and alt share one assignable identifier

- **WHEN** a member uses two independent sign-ins with different linked characters of one account
- **THEN** Settings shows the same copyable account ID in both sign-ins, distinct from the signing character's ID

#### Scenario: The viewer changes while opening Settings

- **WHEN** a connected account reply arrives after sign-out or a server change
- **THEN** Settings does not show the old account ID
