## MODIFIED Requirements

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

### Requirement: Unlinking ends the removed character's account access

A live session SHALL be able to unlink its account's non-main character. Where this client can remove saved EVE access, let the pilot choose whether to remove it. Bind the choice to the checked permission and control state. The server SHALL commit detachment, revocation of that character's sessions and any chosen server permission removal together. It SHALL preserve the reading assignment. A later sign-in through the detached character cannot regain the old account without a fresh link. Kaname SHALL refuse to unlink the main.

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

- **WHEN** a caller undoes an added character using the unlink operation
- **THEN** undo preserves existing permissions and assignments, never revives a retired account and cannot use a default that deletes permissions

## ADDED Requirements

### Requirement: Settings opens the selected character's EVE details

Every connected roster row SHALL offer Details, including the main and blocked characters. Show only that character's permission, actual controller and available actions in words. The pilot SHALL be able to use the controls with a keyboard and screen reader on wide and narrow layouts. This change adds no automatic Skills read.

#### Scenario: Open and close details

- **WHEN** a pilot opens Details on a linked character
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

Unlink in Settings SHALL require confirmation for the selected character and offer removal of permissions the pilot can erase there, selected initially. Another computer's permission SHALL NOT be removed or represented as removable. Cancel SHALL leave both permission and membership unchanged.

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
