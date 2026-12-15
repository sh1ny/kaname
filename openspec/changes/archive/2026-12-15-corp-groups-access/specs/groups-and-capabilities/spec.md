# Spec Delta

## MODIFIED Requirements

### Requirement: Access administrators control manual groups

Access administrators SHALL be able to create, rename and archive manual groups, change individual ordinary capabilities, and assign members and managers by character search. Archiving SHALL keep the group row and atomically remove its grants and assignments. The server SHALL reject unknown IDs and non-assignable capabilities without changes. Group reads SHALL be paged and limited to the authorized projection for this operation.

#### Scenario: A group grants and then removes access

- **WHEN** an access administrator creates a group, grants it static-data administration, adds a target account and later removes it
- **THEN** that already-signed-in account can admit a static-data mutation after the add and cannot after the removal, absent another grant source

#### Scenario: A disabled group grants nothing

- **WHEN** an administrator archives a group with live member and manager assignments
- **THEN** its permissions, members and managers are cleared in the archive commit, and new admissions see neither grants nor management authority from that group

#### Scenario: An archive cannot complete

- **WHEN** an archive fails after starting to remove assignments but before it commits
- **THEN** the group stays active and retains all its grants and assignments

#### Scenario: An administrator submits an invalid assignment

- **WHEN** an administrator submits an invalid selection or asks an ordinary group to grant a protected capability
- **THEN** the server refuses the command and leaves the group's assignments unchanged

### Requirement: Delegation is specific to a group and to membership

A delegated manager SHALL be able to read and change the member assignments only for an active ordinary group they manage. Delegation SHALL NOT make the manager a member, allow them to change grants or manager assignments, or authorize actions on another group or the protected Administrators group. The server SHALL authorize group writes and apply the changes in an ordered transaction so a revocation committed before the write's access decision takes effect.

#### Scenario: A manager adds a member only in their assigned group

- **WHEN** an account delegated to group A adds a valid member to A and attempts the same command against group B
- **THEN** the server updates A and denies B without exposing its contents
- **AND** delegation alone does not give the manager any of A's module grants

#### Scenario: A manager tries to broaden their authority

- **WHEN** a delegate attempts to change a grant, delegate management, archive the group or edit the Administrators group
- **THEN** the server denies each operation without changing authority

#### Scenario: Delegation is withdrawn before admission

- **WHEN** an access administrator removes a manager and the removal commits before that manager's waiting membership edit checks access
- **THEN** the server refuses the membership edit

#### Scenario: An unrelated target does not reveal whether it exists

- **WHEN** a delegate for group A submits the same membership edit for an unrelated existing group, a missing group, or an unrelated group whose row is locked
- **THEN** each request is denied without attempting to lock that group or resolving the target person

## REMOVED Requirements

### Requirement: Connected Settings can show and change current access

**Reason**: The frame owns current access across all pages. Settings no longer hosts group management.
**Migration**: Use the frame's live summary and the Corp page, including for old Settings links.

### Requirement: Assignment review hides the pilot's ID

**Reason**: Masked rows and pasted identifiers cannot tell the viewer who they are assigning.
**Migration**: Update the app and server together. Use character search and the role-limited lists. Keep existing account assignments without inventing a character.

## ADDED Requirements

### Requirement: The frame reflects current access

The frame SHALL keep a live summary for the exact session. It SHALL refresh on protected-page entry, return to visibility, request or access change. Refresh, refusal or viewer change SHALL fence pending protected results. Only server confirmation SHALL enable privileged actions or show protected data. The app SHALL NOT use the former admin boolean or persist grants. Only the current server decision authorizes an operation.

#### Scenario: A user refreshes access with the same bearer
- **WHEN** an administrator adds or removes a grant while the recipient is signed in, and the recipient next opens the relevant page or requests a refresh
- **THEN** the permitted actions and destinations reflect the new server result without another EVE sign-in

#### Scenario: A delayed access reply follows a server or session change
- **WHEN** a previous viewer's allowed result arrives after sign-out, server change or a replacement session for the same account
- **THEN** it cannot restore the old viewer's permissions, management data or controls

#### Scenario: The access summary is unavailable
- **WHEN** the current server cannot confirm access or does not implement the summary read
- **THEN** protected pages and actions remain unavailable, without signing the pilot out or breaking personal bundle status or public reads

#### Scenario: A late group reply cannot restore revoked access
- **WHEN** a group data reply is delayed while the same bearer learns it no longer has access
- **THEN** the older reply cannot restore the group list, selected assignments or controls

#### Scenario: A delegated manager opens Corp
- **WHEN** a delegated manager opens Groups and access from Corp, the palette or `/settings/access`
- **THEN** only their delegated groups and existing membership actions are available
- **AND** delegation by itself neither opens Admin nor permits lookup by account ID

#### Scenario: An access check hits the server work limit
- **WHEN** the summary read returns busy for the current viewer and server
- **THEN** the app retries that read once after a delay without a pilot press
- **AND** another busy answer offers Check again, a changed viewer or server discards the queued retry, and no mutation is retried

#### Scenario: An authority check does not belong to one page
- **WHEN** an eligible pilot leaves Settings for another open page
- **THEN** the frame still has the current viewer's capability summary and permission to show Admin is not abandoned just because Settings unmounted
- **AND** a query or fragment change that does not select a different protected target does not itself start an extra access check

#### Scenario: Management protocol support is known separately from authority
- **WHEN** the server answers the current viewer's summary successfully
- **THEN** the client can distinguish support for character-based group management from the older summary without it
- **AND** a failed or missing summary proves neither authority nor an older protocol

### Requirement: Active group names are reserved separately from rights

The server SHALL trim group names, require 1 to 80 Unicode scalar values and reserve active names case-insensitively, including Administrators. Older duplicates SHALL keep their names and assignments. A new group SHALL have no rights or assignments. Rename SHALL NOT change rights. Setting one ordinary right SHALL NOT replace the name or other grants. The protected group SHALL reject ordinary edits.

#### Scenario: An archive releases a name
- **WHEN** an admin archives a group and creates another with the same name
- **THEN** the new group has a different identity, no assignments and no grants

#### Scenario: Competing creates or renames
- **WHEN** two requests try to take the same free name with different case or surrounding spaces
- **THEN** at most one takes the name and the loser sees a conflict or a definite busy refusal without a partial edit

#### Scenario: Protected and older duplicate names
- **WHEN** two groups already share a name or an ordinary group already shares the protected label
- **THEN** neither changes on upgrade, the protected group is identified independently of the name and nobody can claim either taken name
- **AND** a case-only rename succeeds only when no other active group holds that name and it is not reserved

#### Scenario: Rename races a grant
- **WHEN** an admin renames a group while another changes its static-data right and both requests succeed
- **THEN** both changes survive regardless of commit order

#### Scenario: Invalid edit
- **WHEN** a caller supplies only spaces, 81 scalar values, a reserved name, a protected or unknown right, or an ordinary edit to Administrators
- **THEN** the server refuses without changing the prior group or its authority

### Requirement: Assignment reads disclose only the selected role's data

The server SHALL check the live session, current role and selected active group before every detail, people page, search, check and change. Admins may inspect active groups, counts, rights, managers and members. Delegates may inspect only their groups and those groups' members. The server SHALL NOT send another account number, an affiliation, permission, session or ownership record, or any result outside that role. A cursor or prior answer SHALL confer no authority.

#### Scenario: Groups and people have a stable order
- **WHEN** an admin reads successive pages without intervening changes
- **THEN** Administrators comes first, then ordinary groups by name with older duplicates first, at most 50 groups per page with member counts
- **AND** people sort by the name shown, then assignment order, with unnamed rows last in assignment order, at most 50 per page

#### Scenario: An admin inspects the selected role
- **WHEN** an admin lists members, managers or administrators
- **THEN** the reply identifies each available main and portrait and current account member state, marks the viewer's own assignment, and distinguishes accounts without a character
- **AND** the protected view counts accounts with an unblocked linked signer, once per account regardless of open sessions

#### Scenario: A manager inspects a group
- **WHEN** a delegate reads groups or members
- **THEN** the group list contains only managed groups with names and member counts and no grants, manager data or counts for other groups
- **AND** a selected group's reply also omits all manager names and the manager count, including when the viewer is the only manager
- **AND** member data contains only the permitted name and portrait when available, own-row information where applicable and scoped controls, with no main, alt relationship, other characters, state, eligibility or missing-name reason

#### Scenario: Equal names across pages in one list
- **WHEN** the same main appears by name on different admin rows or the same displayed character name occurs on multiple delegated member rows
- **THEN** the server numbers each duplicate in assignment order over the entire authorized group and role, including rows beyond the current page, and supplies the count of that name in that list
- **AND** another role, another group, characters not displayed to this reader and unnamed rows contribute nothing, and unique or unnamed rows have no number

#### Scenario: An unauthorized request or stale page cursor
- **WHEN** the viewer changes group, role or session, loses a delegation or a group is archived before the next request
- **THEN** an earlier selection or cursor cannot open other data or authorize a write, and a manager cannot distinguish a missing group from an unrelated or archived one
- **AND** failing to confirm authority reveals no results and does not assert an empty list

### Requirement: Character search is a narrow assignment exception

Until the common privacy scope takes over, only an authorized assignment search SHALL look up other accounts by character name. It SHALL use registered linked characters on this install without querying EVE. It SHALL require at least three trimmed characters, treat input literally and ignore case. It SHALL NOT return a query total, continuation, general directory or data for other purposes. No query, result or selection SHALL be saved to a device or recorded in logs.

#### Scenario: An admin searches from any word start
- **WHEN** an admin searches a selected role with a prefix matching more than five registered characters
- **THEN** the server returns up to five matching characters with exact matches first, then in name order, with a more-results indication and no query total
- **AND** each result gives its name, portrait, main or alt relationship, main name, account member state and assignment status for this role

#### Scenario: A web result includes a public portrait
- **WHEN** a browser displays a portrait in assignment search or a group list
- **THEN** the app requests the picture without reading or writing the browser's HTTP cache, persists neither the picture nor the identifier-bearing URL and removes it from the view on invalidation
- **AND** neither browser nor native views read from or populate the app-wide image cache, even when a portrait finishes decoding after the viewer changes

#### Scenario: A manager searches a full name
- **WHEN** a manager searches for a member in a group they manage
- **THEN** only an exact match ignoring case can return one name and portrait, an indication of existing membership and a scoped selection if addable
- **AND** a partial name gives no suggestions or indication of longer names

#### Scenario: Same name on different accounts
- **WHEN** two registered characters on different accounts share the same name ignoring case
- **THEN** an admin can distinguish and select the intended result by main and portrait, but a manager receives only an ambiguity refusal, with no count, membership, selection, name or portrait in the reply

#### Scenario: Admin duplicate labels are independent of the suggestion limit
- **WHEN** two or more registered characters share a shown result's exact name ignoring case, including a match outside the five suggestions
- **THEN** each shown duplicate has a stable position among all characters with that name and their exact count, independent of the search prefix
- **AND** this is the only search count, unique names have no number, and an exact search brings both of two duplicates into view

#### Scenario: Too short, literal symbols or unregistered name
- **WHEN** the caller supplies fewer than three trimmed characters, wildcards, a substring inside a word or a name unknown on this install
- **THEN** short input is refused and neither wildcard expansion, interior matching nor a wider lookup supplies results

#### Scenario: A different character already holds this role
- **WHEN** the exact role has been assigned through a different character of the matching account
- **THEN** the result indicates existing assignment without naming the other character to a delegate or disclosing assignment to other groups or roles

### Requirement: Search limits follow the searching account

The server SHALL admit at most 30 searches per searching account in any rolling 60 seconds, across sessions, devices, groups and roles. Both exact searches and suggestions SHALL count, including empty and ambiguous results. It SHALL refuse excess searches before looking up names, never queue them or automatically run them later. Failure to establish the limit SHALL return no matches.

#### Scenario: Multiple sessions reach the limit
- **WHEN** a viewer has used 29 searches and two devices concurrently search different groups
- **THEN** at most one more search is admitted in the window and another account's allowance is unchanged

#### Scenario: Switching roles or restarting does not reset the allowance
- **WHEN** a manager reaches the limit, becomes an admin, signs in again or the server restarts in the same window
- **THEN** a further search is limited until the oldest counted search reaches 60 seconds, when its slot is available again

#### Scenario: The limit cannot be checked
- **WHEN** the server cannot read or record this account's allowance
- **THEN** it returns no personal data and does not report a successful search with no results

### Requirement: A selection binds one character to one account and role

Add SHALL accept only a result for the current session, group and role. It SHALL recheck authority and the selected character's original account before committing. Assignments SHALL apply to the whole account. An insertion SHALL record the character used. A removal or Undo SHALL target one assignment, not a row position, name or later replacement. Check SHALL read only the intended assignment and SHALL NOT repeat a change.

#### Scenario: An alt is selected
- **WHEN** a member is added through an alt and the main changes
- **THEN** all characters on the account share the assignment and the delegate still sees the selected alt without a relationship label

#### Scenario: An assignment predates the migration or its character leaves
- **WHEN** an assignment has no recorded character or the recorded character no longer belongs to the assigned account
- **THEN** the original account keeps its assignment and the manager gets the same unnamed row in either case, even if a different main is available
- **AND** neither the assignment nor its displayed name follows the character to a new owner

#### Scenario: A transfer or unlink wins before Add
- **WHEN** the selected character changes accounts or leaves before the assignment commits, including while Add waits for a lock
- **THEN** the server refuses the stale choice, adds neither account and requires a new search

#### Scenario: Manager match becomes ambiguous
- **WHEN** a second registered character acquires the same matching name before a manager's Add is admitted
- **THEN** no assignment is made and the response is the same restricted ambiguity refusal as for Find, even if one of the accounts is already assigned

#### Scenario: Competing additions and a replacement
- **WHEN** two additions target the same account and role through different characters
- **THEN** only the inserting request reports a new assignment, the original character remains recorded and the other reports existing membership
- **AND** removing that assignment and adding another prevents either original request from removing the replacement

#### Scenario: A lost response
- **WHEN** a caller checks a member, manager or administrator after a lost Add or Remove response
- **THEN** the caller learns the current status for that account, group and role even beyond the displayed page, without receiving an account number or a second write

#### Scenario: Check reaches the server first
- **WHEN** Check completes before a delayed command from the same submission reaches the server
- **THEN** the command changes nothing and the answer remains correct until another change

#### Scenario: Two tabs edit through one session
- **WHEN** two tabs share a session and one changes a group after the other loaded it
- **THEN** the other tab's next change is refused without effect and it reloads current data before another submission

#### Scenario: Raw IDs and invalid selections
- **WHEN** an older client supplies a raw account number or a caller tampers with a selection or reuses it across sessions, roles or groups
- **THEN** no assignment changes and no account details are returned
- **AND** the retired list and combined edit calls cannot disclose account numbers or overwrite current rights
