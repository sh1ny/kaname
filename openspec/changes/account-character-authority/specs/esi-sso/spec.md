## MODIFIED Requirements

### Requirement: Accept only validated CCP character identity

Both modes SHALL accept only a correctly signed CCP access JWT verified against CCP's JWKS. They SHALL check the allowed signing algorithm, issuer, EVE Online audience, exact registration client ID, expiry and character subject. The server SHALL resolve the Kaname account from the verified character and owner. Each session SHALL identify that account and remain bound to its signing character. A CCP access token SHALL NOT serve as a Kaname session credential.

#### Scenario: Valid identity signs in again

- **WHEN** separate valid authorizations identify the same character and owner in the connected flow and the character is still linked to the same account
- **THEN** they resolve to the same Kaname user account and signing character, and privileges come only from server policy

#### Scenario: Invalid signature, key or claims

- **WHEN** a token has an invalid signature, an unsupported algorithm, an unknown key after a bounded JWKS update, an invalid issuer, wrong or missing audience, expired validity, malformed subject or missing owner identity
- **THEN** neither mode establishes identity, activates a credential or sends ESI work using it

#### Scenario: Connected proof expires before committing a mutation

- **WHEN** a sign-in or scope attempt, or the CCP identity it proved, expires before admission to commit
- **THEN** the server refuses it and leaves the session, account, membership, exclusion, grant and holder assignment unchanged

#### Scenario: Fresh scoped authorization commits the grant and holder together

- **WHEN** a valid scoped attempt matches the selected linked character, its owner, the initiating live session and policy, and its proof is still fresh at commit admission
- **THEN** the encrypted grant and matching holder assignment commit together, or neither changes

#### Scenario: Owner conflict proof expires before the identity can be blocked

- **WHEN** a verified owner conflict from sign-in, linking, scope authorization or refresh expires after transfer work starts but before admission to commit
- **THEN** the owner, membership, main, connected sessions, opt-ins and holder assignment remain unchanged, and a browser proof also leaves the vault unchanged
- **AND** a definitively rejected refresh grant still follows the existing vault retirement rules; the refresh never accepts its replacement bearer

#### Scenario: CCP rotates its signing key

- **WHEN** a valid token uses a new key that CCP publishes in its JWKS
- **THEN** verification can accept the token after refreshing known keys without accepting an unverified token

#### Scenario: Known character presents another owner

- **WHEN** a fresh verified authorization for a known character proves a different owner hash and the transfer commits
- **THEN** the authorization cannot claim the previous account, reuse its grant, clear a device assignment or expose its private call history

#### Scenario: Definitive refresh verification rejection

- **WHEN** CCP returns a refreshed grant that definitively fails verification for the current authorization
- **THEN** the old authorization cannot supply a bearer or refresh again and requires re-login, even if the server cannot commit a transfer
- **AND** an unverifiable grant is not proof of another owner and cannot transfer the character

### Requirement: Configured scope policy fails closed

Authorization SHALL request only enabled modules' declared scopes allowed by current policy. Optional classes require matching recorded consent. An explicit Allow for one connected target MAY record consent on that attempt alone. Only success commits it for reads. Missing policy or consent grants nothing. Callback or refresh SHALL NOT extend the allowed grant. Changed policy or consent requires fresh approval for affected access.

#### Scenario: Enabled module and permitted classes

- **WHEN** an enabled module declares scopes for a required class and for an optional class with a recorded opt-in for the same character and policy revision
- **THEN** the request contains those scopes exactly once and excludes disabled-module and never-requested scopes

#### Scenario: Missing policy or optional opt-in

- **WHEN** policy has no rule for a declared class, or marks it optional with neither a matching recorded opt-in nor an explicit Allow on this attempt
- **THEN** neither mode requests its scope
- **AND** no read exercises an optional scope without a matching committed opt-in

#### Scenario: Unconfigured solo signs in without skills access

- **WHEN** a desktop user signs in before enabling local skills access, then explicitly enables it for their validated character and authorizes again
- **THEN** the first request contains no skills scope, and only the second request after recording the local policy and opt-in may ask for `esi-skills.read_skills.v1`

#### Scenario: Grant differs from the permitted request

- **WHEN** a signed access token contains an unrequested scope, or a granted scope becomes forbidden before use
- **THEN** the server or native runtime refuses to use that authorization and does not dispatch the scoped call

#### Scenario: Optional permission with no previous consent

- **WHEN** the pilot asks to allow Skills for a linked target under an optional rule
- **THEN** only this attempt may request the declared Skills scope for that target, and only matching, fresh approval commits the opt-in with the grant
- **AND** cancellation, denial or a policy change cannot activate a credential by recording consent alone

#### Scenario: Approval with too little access

- **WHEN** EVE returns a correctly signed token for the selected character with fewer scopes than requested
- **THEN** the new grant is refused as a whole, the app names the missing permission in words and no scope identifier appears on screen

### Requirement: An active holder can read character skills

Read skills SHALL use the generated `GET /characters/{character_id}/skills` operation through the active reader's scheduler and credential for the chosen linked, unblocked character or the validated solo character. It requires the Skills scope. Only the original computer MAY dispatch locally under its own device grant. A connected app SHALL NOT call ESI for a server-held character, even if the server is unreachable.

#### Scenario: Scoped read in both modes

- **WHEN** a viewer asks to read skills in connected mode or desktop solo mode and that mode holds a current grant for `esi-skills.read_skills.v1`
- **THEN** the appropriate scheduler admits the generated request for that character and the app can show the typed result

#### Scenario: No authority or no scope

- **WHEN** the requester is signed out, scope is missing, the grant is stale, the other mode holds the character, or the connected server cannot be reached
- **THEN** no ESI request leaves the wrong mode and the app shows a fixed reason without secrets

#### Scenario: The scheduler refuses a skills read

- **WHEN** the connected or solo scheduler refuses to send a skills request
- **THEN** the app explains the refusal using its stable reason and shows the retry time when one is known
- **AND** if the deadline is unknown, the app does not invent one or retry automatically

#### Scenario: Read a linked alt's skills

- **WHEN** a pilot signed in through the main requests an unblocked alt's skills with a current server grant
- **THEN** the scheduler uses the alt's credential, character and budget, not the main's, and the result identifies the alt

#### Scenario: Authority changes before dispatch admission

- **WHEN** the target is unlinked, transferred, blocked or loses the grant before admission, or the acting session ends first
- **THEN** no read is admitted and the app does not substitute the signing character's data

### Requirement: Handoff parks the source before activating the destination

Kaname SHALL require explicit handoff and confirmed source parking before the destination can activate. Take SHALL require fresh CCP authorization for the same character and ownership generation. After transfer, ordinary Return of a completed reservation can record parking without proving the former owner still owns the character. To activate server ESI, the current owner SHALL separately authorize a fresh grant. Handoff SHALL NOT transfer CCP credentials or bypass a known assignment.

#### Scenario: Take a server-held character solo

- **WHEN** a pilot takes the selected character from the server to a desktop device and completes native PKCE for that character and owner
- **THEN** the server stops dispatching and parks its credential before the device can dispatch; later connected requests do not use a server bearer for that character

#### Scenario: Fresh native activation confirms the saved Take

- **WHEN** the original desktop gets fresh native CCP authorization for a completed Take
- **THEN** it activates the grant only after the originating server confirms the exact proof, assignment and current ownership generation under a live session of the account to which that unblocked character is linked
- **AND** the check does not change the assignment or send a CCP token

#### Scenario: The origin cannot confirm fresh native activation

- **WHEN** the desktop cannot get confirmation of a saved Take, including when the server is offline or does not support the check
- **THEN** it cannot activate or replace the native grant, and it keeps the saved evidence for ordinary Return
- **AND** standalone native authorization and existing native refresh do not require this check

#### Scenario: Cancel or session loss wins before native activation

- **WHEN** the user cancels or loses the captured connected session before the native vault write starts, even if the server already admitted or answered confirmation
- **THEN** a late success cannot activate or replace a native grant, and the original proof and generation remain available for ordinary Return

#### Scenario: Return a device-held character to the server

- **WHEN** the selected desktop device parks its credential and completes ordinary Return with the matching proof and generation, and the current owner completes fresh confidential scoped authorization for the same character
- **THEN** only the server can dispatch once activated and the device cannot continue as a solo holder

#### Scenario: Mismatch, replay or competing destination

- **WHEN** a stale handoff, another device, a different character or an owner outside the required context attempts activation
- **THEN** that attempt cannot activate and cannot consume another destination's authorization

#### Scenario: Interruption at handoff

- **WHEN** parking cannot be confirmed, or the app restarts or the network fails after source parking and before destination activation is confirmed
- **THEN** the destination does not dispatch without confirmed authority, the source does not reactivate on timeout, and resuming cannot create two active holders

#### Scenario: Original device cannot prove it parked

- **WHEN** the server still has a device assignment and the original device or its durable release proof is lost
- **THEN** no login or admin action can reclaim the holder before M7, and the connected app reports that the original device must park before the server can take over

#### Scenario: A standalone device joins the server

- **WHEN** a desktop holds a character solo, the server has no holder assignment for it, the device records its join intent and parks its credential, and the same character and owner complete confidential authorization
- **THEN** the server activates only after that sequence, and refuses this path for a character with any existing assignment

### Requirement: Transfer preserves a known device holder

Transfer SHALL NOT change the holder assignment, generation or proof. The server SHALL keep ESI blocked while a device assignment remains or a move to that device is unresolved. A Take SHALL authorize only the ownership generation that initiated it. A completed reservation can be returned only through ordinary Return with a live session on the eligible target's current account and the original device's proof that it parked. Kaname SHALL NOT offer verified reclaim of these assignments before M7.

#### Scenario: A transferred character signs in while the original device holds it

- **WHEN** the new owner signs in and a device assignment still exists
- **THEN** sign-in succeeds without a server grant, and scoped authorization or a different device cannot take or reset that assignment

#### Scenario: The original device completes ordinary Return after transfer

- **WHEN** the original desktop saved its completed reservation before transfer, parks its credential, and uses the saved proof and generation with a live connected session on the character's current account
- **THEN** ordinary Return can release the assignment, and only a fresh scoped authorization may enable server ESI afterward
- **AND** a blocked native grant after a verified owner mismatch does not stop the original device from parking and returning the saved assignment

#### Scenario: The hash matches a previous ownership generation

- **WHEN** a character has transferred away and back to the same CCP owner hash, and the desktop attempts fresh activation with the reservation saved before those transfers
- **THEN** the server refuses confirmation even though the owner fingerprint and saved proof match
- **AND** ordinary Return remains available with its original proof and assignment generation

#### Scenario: An old Take is retried after transfer

- **WHEN** a pre-transfer Take intent or reservation is replayed with a new owner's session
- **THEN** it cannot park a newly installed server grant or authorize a device for the new owner
- **AND** Kaname reports pending rather than non-acceptance where it cannot establish whether the old Take committed

#### Scenario: The original device cannot complete ordinary Return

- **WHEN** the original device or proof cannot complete Return for a remaining device assignment or unfinished transfer to the device
- **THEN** Kaname leaves the assignment in place and server ESI remains blocked

#### Scenario: Transfer wins before the final Take reservation write

- **WHEN** a Take has entered parking, but transfer commits before the server can record the device reservation
- **THEN** the former Take obtains no completed reservation or owner fingerprint; the holder remains unresolved, and ordinary Return cannot release it

#### Scenario: The device reserve commits first but its reply is lost

- **WHEN** the server commits the reservation but the reply is lost before the original desktop saves it, and that desktop reopens its `taking` journal after transfer
- **THEN** transfer leaves the committed assignment intact and the desktop's Take replay stays pending without a new owner fingerprint
- **AND** the desktop keeps its original proof and sends no release on Return. Server ESI stays blocked.

## REMOVED Requirements

### Requirement: Connected authority follows the signing character

**Reason**: One connected sign-in can manage the account's linked characters. The signing character and EVE target can differ.
**Migration**: Apply the exact signing session check and the target's own grant, opt-in and assignment checks below. Existing sessions keep their signer and expiry.

## ADDED Requirements

### Requirement: Connected character actions require the live actor and the eligible target

A grant, read or move SHALL require the exact live signing session and a linked, unblocked target on its account at admission. Only that target's own policy, opt-in, grant, ownership and reading assignment SHALL apply. Neither linking nor choosing a main SHALL copy authority between characters. Server authentication SHALL grant no administrator scope. Module capabilities follow `groups-and-capabilities`.

#### Scenario: The opted-in alt keeps its own policy

- **WHEN** an alt with an applicable opt-in joins an account and signs in through that alt
- **THEN** the alt retains that opt-in and its existing holder rules, and the account's other characters do not receive the alt's opt-in

#### Scenario: An unlisted alt signs in to an account with an allowlisted main

- **WHEN** a character outside the bootstrap list signs in to an account whose main already established the first administrator
- **THEN** neither linked sign-in has a Serverpod administrator scope, and both can use the account's module capabilities while their signing sessions remain live
- **AND** the alt's ESI scope and holder checks still use the alt rather than the main

#### Scenario: A client supplies a different account's character

- **WHEN** a client targets a missing, blocked or foreign character for approval, reading or movement
- **THEN** the server refuses without disclosing foreign membership, contacting EVE on its behalf or changing the character, session or assignment

### Requirement: Fresh approval names one linked character

A grant or renewal SHALL require fresh EVE approval for the selected character and owner under the original live session. It SHALL NOT change the signing character or main. The approved permissions SHALL exactly match the request and current policy. A stale approval SHALL NOT restore access after removal, detachment, transfer or replacement of that grant.

#### Scenario: A native server approval returns the wrong character or too little access

- **WHEN** a pilot approves server access from a native app, and EVE returns another character or omits the requested permission
- **THEN** the browser page gives that outcome without naming the approved character and issues a completion code, and the server keeps no CCP credential from that approval
- **AND** entering the code in the initiating app reports the specific outcome under the original session and offers a fresh attempt, with no change to a grant, consent, assignment or membership
- **AND** a refusal code cannot authorize a write, be replayed or reveal a name to a different session

#### Scenario: The native refusal page tells the pilot to enter the code

- **WHEN** the server returns a refusal code after verifying an approval for another character, even if Skills is also missing
- **THEN** above the code the page says "You approved as another character. Enter this code in Kaname, then try again there."
- **AND** for the selected character with missing Skills it says "EVE didn't give Kaname the Skills permission. Enter this code in Kaname, then try again there." instead

#### Scenario: The main approves an alt's permission

- **WHEN** a pilot signed in as the main explicitly allows the alt's Skills request, completes EVE approval as the alt with its verified owner and still has authority
- **THEN** only the alt receives the requested grant, and the existing session and main stay the same

#### Scenario: EVE approves the wrong character

- **WHEN** EVE returns a valid proof for a different character, even one on the same account
- **THEN** the server installs nothing, changes no membership and reports a mismatch rather than replacing either character

#### Scenario: Target eligibility changes while EVE is open

- **WHEN** the target becomes blocked, transfers, is unlinked or is unlinked and linked back before approval is admitted
- **THEN** the old attempt cannot install a grant, restore a link or change a later owner's authority

#### Scenario: The target's own fresh proof reveals a transfer

- **WHEN** a current target approval verifies a different EVE owner for that same character under a still-authorized attempt
- **THEN** the normal verified transfer removes prior authority and records the ownership change, without installing a grant, attaching the new owner or changing the unrelated signer's membership

#### Scenario: The signer is revoked while EVE is open

- **WHEN** the original session expires or is revoked before its web callback or native completion gains admission, even if a replacement signs in through the same character
- **THEN** the attempt changes no grant, assignment or membership and cannot act as the replacement

#### Scenario: The connected app approved the wrong alt

- **WHEN** the verified approval identifies a different character and the original session still has that character on its account
- **THEN** the app names the approved character and the intended one and offers a fresh attempt as the intended character

#### Scenario: The approved character is outside this account

- **WHEN** the verified character is not linked to the account, leaves before disclosure or the app cannot confirm the same membership
- **THEN** the app says “another character” without exposing that character's ID or name, and a replacement session sees no notice

### Requirement: Remove one character permission in Kaname

A live account session SHALL be able to remove each server permission or leftover consent separately without a new EVE approval, even under a required rule. A successful removal SHALL erase that grant and opt-in, stop new reads and require fresh approval. Kaname SHALL NOT request revocation from EVE or remove unrelated authority. Only the original computer SHALL control a device-only grant.

#### Scenario: Remove required Skills

- **WHEN** the pilot removes the linked alt's required Skills permission while signed in through the main
- **THEN** a subsequent read cannot use its former credential, the server retains no usable grant or opt-in for that permission, and the main and alt stay linked with their other access unchanged

#### Scenario: Remove optional Skills and approve again

- **WHEN** the pilot removes optional Skills and later opts in again
- **THEN** no read is allowed until fresh matching EVE approval succeeds for that target under the current policy

#### Scenario: A late exchange races removal

- **WHEN** a permission callback, native completion or refresh started before removal and returns afterward
- **THEN** it cannot restore the removed grant or overwrite a later fresh one

#### Scenario: Removal fails before commit

- **WHEN** the store cannot commit removal
- **THEN** no partial removal takes effect and the pilot sees no success claim

#### Scenario: Local removal

- **WHEN** the pilot removes local Skills on the original computer
- **THEN** that computer stops new reads until fresh approval without releasing the assignment to the server

#### Scenario: Remove access for a blocked target

- **WHEN** an unblocked signer removes saved server Skills access for a blocked character still linked to the account
- **THEN** the permission and consent are gone without unblocking the target, enabling a new read or changing the assignment

#### Scenario: Removal overtakes an admitted read

- **WHEN** removal commits while a previously admitted call is still waiting for EVE
- **THEN** the committed removal prevents every later admission and a delayed response cannot republish the authorization
- **AND** the outstanding call retains its original receipt attribution

#### Scenario: The server removal reply is lost during parking

- **WHEN** the request to remove remaining server access during parking has no confirmed outcome
- **THEN** the app says access may still be saved, offers a new check and never repeats the removal or cancels the move

#### Scenario: Remove while a move is still parking

- **WHEN** a pilot removes saved server Skills after the server records a move to a computer but before it confirms parking
- **THEN** the server credential and consent are gone, no server read can start and the app describes only the server access it erased
- **AND** the original computer can finish or recover the same move using the saved proof, including after a server restart

#### Scenario: The move finishes before removal

- **WHEN** the server confirms the device assignment after the pilot opens a server removal confirmation but before removal is admitted
- **THEN** the stale removal is refused, no device access changes and a fresh check reports the current controller

### Requirement: Removing access does not require the server to allow new grants

A pilot with removal authority SHALL be able to remove a saved server Skills permission even when its policy is missing, invalid, disabled or forbids that class. Kaname SHALL NOT grant or read under an unusable rule or delete a device credential in response to that server request.

#### Scenario: An existing grant outlives the policy

- **WHEN** a signed-in pilot opens the linked character with an existing server permission while the install's policy cannot authorize Skills
- **THEN** the app shows that a permission was saved and offers Remove, but neither Allow nor Read skills
- **AND** after confirmed removal, restoring the old policy cannot restore access without fresh EVE approval

#### Scenario: Rules missing on a server with no saved permission

- **WHEN** no previous server access is saved and no policy permits Skills
- **THEN** the app explains why Skills is unavailable without offering a nonexistent permission to remove

#### Scenario: A valid policy disables Skills

- **WHEN** the server has a valid policy that disables the module or never requests Skills
- **THEN** the app does not claim that the server has no rules, offers no new approval or read, and still allows an authorized pilot to remove an existing server permission

#### Scenario: A computer controls the character instead

- **WHEN** the server has no scope policy and a computer holds the assignment
- **THEN** that server policy neither erases the computer's grant nor lets another session revoke it

#### Scenario: A new owner opens a transferred character

- **WHEN** the new owner opens a character whose previous owner had granted Skills and no new permission or consent exists
- **THEN** the app shows no saved permission and offers no Remove, even if the previous assignment metadata remains

#### Scenario: Consent exists without a grant

- **WHEN** the server has a recorded Skills opt-in but no matching saved grant for this owner
- **THEN** the pilot can clear that consent, the app reports no current approval for reading without asserting whether EVE ever approved it, and consent alone enables neither reading nor moving
- **AND** an earlier pending approval cannot restore the cleared consent

#### Scenario: Control returned without a new approval

- **WHEN** a computer gives control back and only parked credentials or historical assignment fields remain
- **THEN** the app offers fresh approval where permitted and does not show Remove for a nonexistent grant

### Requirement: The selected character cannot fall back to the signer

An account operation SHALL address exactly one linked character of the authenticated account. A mistaken reference, a malformed reply, a server without target support or an intervening change of session SHALL NOT redirect an action to the signing character, main or another local character. The app SHALL discard late private results when their server, session or target is no longer current.

#### Scenario: An older server understands only signer operations

- **WHEN** an app tries to use another character's permissions, read or move on a server that does not support a target
- **THEN** no existing signer-only operation runs as a substitute and the app claims no successful change

#### Scenario: A changed character list does not revive an attempt

- **WHEN** a character leaves and rejoins the same account, even under the same EVE owner, before an earlier approval finishes
- **THEN** that approval cannot install a grant, record consent, transfer the character or start a move for the new membership

#### Scenario: Two approvals or a replay arrive out of order

- **WHEN** an approval commits and another pending completion still refers to the previous authority
- **THEN** only the committed grant is available, and no completion can change the actor's sign-in or another character's permission

#### Scenario: A different session replaces the actor

- **WHEN** another session signs in through the same character while a detail, removal, move or read response for the former session is outstanding
- **THEN** the app never presents that response as the new session's data or repeats its operation under the new credential

### Requirement: A connected desktop can move reading for a linked character

A connected desktop MAY move reading for a linked, unblocked character other than the signer. Each move SHALL name one target. The original computer SHALL keep the move proof for that server and target. Apply parking, recovery and replay independently per character. Only fresh approval for the correct destination, target, owner and assignment SHALL start reading. A move SHALL NOT sign in another character or send a refresh token between readers.

#### Scenario: Take an alt to this computer

- **WHEN** a pilot signed in through the main confirms a move of an alt with server access to the connected desktop and the server confirms the reservation
- **THEN** the server has stopped reading the alt, and the desktop requests one scoped approval using its own registration, PKCE and local browser return without a typed code or a separate identity sign-in
- **AND** the desktop verifies the approved character, the owner's fingerprint and the original assignment with the server before activation; it does not change the main's authority

#### Scenario: The wrong approval returns to the computer

- **WHEN** a desktop receives a callback for another character, an owner that does not match the reservation, incomplete scopes or an expired request
- **THEN** it cannot install the credential or release the reservation, and it cannot use that callback to change the server's account membership

#### Scenario: Reservation confirmation loses authority

- **WHEN** the session ends or the target loses eligibility before the desktop confirms a reservation after EVE approval
- **THEN** that attempt cannot start reading on the computer and the original computer keeps its recovery proof

#### Scenario: Move back under a different signer

- **WHEN** the original computer parks an alt's local authority, and a pilot signed in as another character on the alt's current account returns the completed reservation with its original proof
- **THEN** the server accepts only the matching target, proof and generation and still cannot read until fresh server authorization as the alt
- **AND** the connected native app uses the server's typed completion code for that approval

#### Scenario: Wrong computer or server

- **WHEN** a browser, phone or another computer can see a device assignment, or the original computer connects to a different server
- **THEN** the app offers no way to use that device grant, remove it remotely or take over its assignment
- **AND** neither an account session nor a proof issued for a different target grants the server authority to read

#### Scenario: Lost move response and restart

- **WHEN** a press to move a linked character loses the response and another character is selected before recovery
- **THEN** the app does not infer a reader from the timeout, retry the move for the new selection or delete the original proof
- **AND** after restart the saved journal reconciles only its own server, character, proof and epoch under a currently eligible session

#### Scenario: A desktop removes a local permission

- **WHEN** the original computer removes Skills while holding an alt's grant
- **THEN** it stops admitting reads for that grant and discards the local opt-in and credential, without releasing the assignment to the server
- **AND** neither an older approval nor a late refresh can restore it

#### Scenario: An older client records consent while a computer controls the character

- **WHEN** any client asks the server to record Skills consent for a character with a confirmed device assignment
- **THEN** the server refuses, saves no opt-in and leaves the assignment, proof and authority revision unchanged

#### Scenario: Confirmed handover ends server consent

- **WHEN** the server has parked the credential and confirms the handover to the original computer
- **THEN** the assignment and deletion of that character’s server Skills consent commit together, preserving the proof, generation and ability to recover a lost confirmation
- **AND** neither the original computer nor another client shows a second server permission, and giving control back requires fresh EVE approval before server reading resumes

#### Scenario: A handover fails to commit

- **WHEN** the assignment compare fails or deletion of saved consent fails during confirmation
- **THEN** neither change commits, the server cannot dispatch, and the original computer can retry with the same proof

#### Scenario: Existing assignments on upgrade

- **WHEN** an upgrade encounters saved server consent for a confirmed device handover, a move still parking, a server-controlled character, a returned character and one with no assignment
- **THEN** it deletes only consent for the confirmed device handover and advances only that affected revision
- **AND** every proof, generation and interrupted journal remains usable, and a second cleanup changes nothing

#### Scenario: Return wins before an old confirmation arrives

- **WHEN** a delayed handover retry arrives after the original computer has returned control and a fresh server approval has committed
- **THEN** the retry cannot remove the new server consent or change control

#### Scenario: Registration change while another character is controlled here

- **WHEN** the pilot saves a different registration while this computer controls or is moving a character that is not selected
- **THEN** the app refuses the change and keeps that character's existing registration, grant, journal and proof usable for recovery

### Requirement: Reading status distinguishes control from current activity

The app SHALL show only the reading state it can establish for the selected character. A confirmed reservation SHALL identify who controls the assignment, not whether a remote credential works. Kaname SHALL NOT gather a computer name or a new activation report.

#### Scenario: Another computer controls reading

- **WHEN** a desktop has a confirmed assignment and the pilot opens the character on another device, before or after local approval or local removal
- **THEN** the other device shows “Another computer” in all three cases, with no machine name, claim of current activity, permission status or remote grant controls

#### Scenario: An unfinished move is known

- **WHEN** the server knows that parking is still in progress, or the original computer has an unfinished move in its own journal
- **THEN** the app can describe that move as unfinished, and only the original computer can continue it

#### Scenario: The computer parked but missed the reply

- **WHEN** the original computer parks, the server accepts Return, another session completes fresh server approval and the original computer misses the release response
- **THEN** the original computer says it could not confirm Return, never that nobody is reading, and a check of the same release does not disturb the new grant

### Requirement: Skills results belong to the current session and character

The app SHALL keep a successful Skills count, total SP and time in memory only, bound to the current character and session. An unsuccessful retry SHALL NOT advance the last successful read time. After removal or loss of authority the app SHALL clear that result and refuse late replies for the former authority. Existing call metadata SHALL keep its own retention and visibility rules.

#### Scenario: A temporary failure after a successful read

- **WHEN** a pilot reads an alt's skills successfully, then a later retry is temporarily refused under the same authority
- **THEN** the app can show the earlier numbers and the time of that success separately from any supplied retry deadline
- **AND** a later success replaces both the numbers and their timestamp

#### Scenario: No success in the current context

- **WHEN** a first read fails, the app restarts or another session opens the same character
- **THEN** no previous numbers or last good read time appear, even if a call receipt exists

#### Scenario: Access ends while a read is outstanding

- **WHEN** removal is confirmed or the app learns of lost authority while an earlier Skills response is still in flight
- **THEN** it discards the previous result and the delayed response cannot restore it
- **AND** the app does not delete or change call metadata when it clears the result

### Requirement: Stopping local access is not a release

Only the original computer SHALL be able to stop and erase its local grant for a server-blocked character. It SHALL retain the assignment and original proof. The server SHALL NOT release a blocked target through a different signer. When the target becomes eligible again, ordinary Return SHALL remain possible from the original computer for a completed reservation with its matching proof and generation, even if the local grant is blocked.

#### Scenario: Blocked target controlled by a computer

- **WHEN** the server blocks the character and the original computer removes its local permission
- **THEN** the local credential and consent are gone, neither side starts a new read, and the original proof and reservation remain
- **AND** no other sign-in can release that blocked target or remotely erase a device grant

#### Scenario: Local grant blocked but connected target eligible

- **WHEN** an eligible character has a completed reservation and only the local grant is blocked after an owner mismatch
- **THEN** the original computer can park and return it through the ordinary proof checks, without installing a replacement grant
- **AND** the server still needs fresh authorization before reading

#### Scenario: Eligibility returns after local removal

- **WHEN** a server-blocked target becomes eligible again after the original computer stopped locally
- **THEN** the original computer can return the completed assignment using its saved proof and generation, without recovering the erased grant

#### Scenario: Remove a saved permission that is blocked only on the computer

- **WHEN** a local owner mismatch blocks an existing grant but the server target is eligible and the original computer still has a credential or consent
- **THEN** the pilot can remove what remains without clearing the block, changing control or losing the proof for Return
- **AND** with nothing left to remove, the computer offers only Return, never a new approval in place

### Requirement: Approval outcomes reflect confirmed changes

The app SHALL distinguish failure before a write, an unconfirmed outcome and a confirmed change followed by a failed second step. It SHALL NOT say that an account or target was reloaded before the corresponding read succeeds. An outcome check SHALL NOT repeat an approval or a move.

#### Scenario: An approval fails after the computer gives control back

- **WHEN** the server has confirmed the release and the subsequent approval is cancelled, refused, incomplete, for another character or expired
- **THEN** the app explains that the approval failed but the computer already gave control back
- **AND** trying again requests only the missing approval after checking current eligibility, and closing shows the current reading state

#### Scenario: An approval result and the following reload are both missing

- **WHEN** the app cannot confirm an approval or reload the character's details
- **THEN** the app says both are unknown and offers Check again without showing earlier access as current
- **AND** Check again reads the details without replaying the approval, and Close leaves the failed details read visible

#### Scenario: The later check succeeds

- **WHEN** the same session and target receive a fresh details reply after an unconfirmed approval
- **THEN** the app reports the successful reload and shows the returned permissions without attributing them to the earlier attempt

### Requirement: Return distinguishes an uncertain stop from an uncertain release

Only the original computer SHALL attempt to park its credential. It SHALL prove that it stopped before requesting release. A durable Return intent alone SHALL NOT count as proof of parking. Closing and reopening the details SHALL preserve the distinction between an unconfirmed local stop and an unconfirmed server release. A retry SHALL use the same move, never a new proof.

#### Scenario: The local park fails or cannot be verified

- **WHEN** a vault write fails, the original key is unavailable or the app restarts after recording Return intent and cannot verify parking
- **THEN** it sends no release and makes no claim that either side has stopped or taken control
- **AND** the app shows the unconfirmed stop again on reopening the character, and Try again first verifies or completes local parking

#### Scenario: The computer proves parking but loses the server reply

- **WHEN** the original computer has proved parking and cannot confirm the release
- **THEN** it says that the computer stopped but the server may already have taken over
- **AND** it preserves the same proof and generation, and retrying cannot invalidate a new server grant

#### Scenario: A blocked character's assignment is viewed on another computer

- **WHEN** the server blocks the target and another device opens its details while the original computer controls the assignment
- **THEN** the app explains the server block without claiming to know the current EVE owner or the remote permission's state, and offers no remote action

### Requirement: A standalone device joins the server safely

A connected desktop SHALL preserve standalone reading unless the pilot confirms a join to a server that has never assigned that character. The computer MUST check eligibility before stopping. The server MUST check again when it accepts the parked proof. The first check reserves nothing.

#### Scenario: A standalone computer joins before approving on the server

- **WHEN** an unassigned character has a solo permission on this computer and both sides permit a join
- **THEN** details say that Settings manages Skills on this computer and offer Let your Kaname server read it instead of Allow
- **AND** confirmation explains that this computer can read again only after another move, cancellation changes nothing and the server needs fresh EVE approval after the handover

#### Scenario: No join when the destination or local owner is blocked

- **WHEN** Skills is disabled, the policy is unavailable or the server or this computer has blocked the character
- **THEN** the app offers no join and explains the specific restriction without claiming the server policy stops solo reads
- **AND** a local owner mismatch remains visible even without a server assignment

#### Scenario: A solo preflight checks the current approval rules

- **WHEN** the desktop saw a usable policy but the server no longer allows approval
- **THEN** the server refuses the read-only eligibility check before the computer stops
- **AND** a later join must still prove the owner and absence of an assignment

#### Scenario: A failed check leaves solo reading alone

- **WHEN** the original computer checks the owner, active session, authority revision and absence of an assignment before stopping
- **THEN** refusal leaves solo access intact, explains that this server cannot take over and reloads the assignment
- **AND** a busy or unreachable server leaves the same local access intact and offers a retry of the check

#### Scenario: A stopped join and a failed approval never describe a Return

- **WHEN** a computer stops for a join with no prior assignment and the server reply is lost
- **THEN** the computer says it stopped, warns that the server might have taken over and that there is no reset yet, and retries with the original proof
- **AND** after a confirmed join but unsuccessful approval the app says the server now controls reading without claiming the server previously held it

#### Scenario: A local conflict preserves server access without another approval

- **WHEN** a solo character has an assignment on the server or the local permission belongs to another server
- **THEN** the app explains the conflict without offering a new grant or move, and leaves valid server reads and removal available
- **AND** removing the server permission describes only server access before and after the operation and does not change the local grant

#### Scenario: Solo control elsewhere points only to the selected pilot

- **WHEN** the server assigned reading to another computer and this one has separate solo access
- **THEN** the details distinguish the remote assignment from the independent local setup
- **AND** the instruction to disable solo reading appears only when the Settings control applies to this character

#### Scenario: Another origin with no server access has no reader line

- **WHEN** the computer has a journal for a different server and no grant or assignment here
- **THEN** details omit the reader and tell the pilot to sign in to the other server first
- **AND** the app neither names that server nor promises an available action there
