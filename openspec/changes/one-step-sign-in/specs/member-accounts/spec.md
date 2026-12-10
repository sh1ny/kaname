## MODIFIED Requirements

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
