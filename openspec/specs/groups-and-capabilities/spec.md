# groups-and-capabilities Specification

## Purpose

Give compiled-in modules one server check for account permissions. Let the install grant permissions from member state and explicit groups without giving a client or a CCP credential authority over the result.

## Requirements

### Requirement: A module declares the capabilities it checks

Each capability SHALL have a stable ID declared by its owning compiled-in module and registered exactly once. Unknown IDs SHALL grant nothing. All capability-protected admissions SHALL use the same server-side check. The architecture test SHALL reject protected entry points bypassing the check, direct production access to grant storage outside its owners, and use of the former server administrator scope as an alternative grant.

#### Scenario: An undeclared capability is requested

- **WHEN** a caller or stored grant names a capability not declared by any enabled module
- **THEN** the server does not grant that capability

#### Scenario: A second module declares an existing ID

- **WHEN** the compiled-in catalogue contains two declarations for the same ID
- **THEN** the server refuses the catalogue before accepting requests

#### Scenario: A protected operation bypasses the common check

- **WHEN** production code adds a way to invoke a protected operation without the common check, reads grant storage outside its owner, or uses the former admin scope as authority
- **THEN** the architecture test fails

### Requirement: Capability admission checks the exact live account

Kaname SHALL decide access from the exact live signing session and authoritative grants in one committed server snapshot. It SHALL NOT trust a client grant, use a session claim as a capability, or reuse an earlier authorization for a new admission. A revoked, expired, blocked or detached signer SHALL NOT admit work. A database failure SHALL admit nothing and SHALL NOT report a confirmed absence of capability. Work already admitted SHALL follow its existing completion rules.

#### Scenario: A stale or forged permission is presented

- **WHEN** an anonymous, expired, revoked or detached session attempts a protected action or supplies a claimed capability
- **THEN** no protected work starts or protected data returns

#### Scenario: A capability is revoked after initial authentication

- **WHEN** the server authenticates a bearer, then the only granting group membership is removed and committed before the protected admission reads authority
- **THEN** the server denies that admission even though the same bearer can still sign in to its account

#### Scenario: The grant store is unavailable

- **WHEN** the server cannot confirm the live authority at a protected admission
- **THEN** it refuses without performing the work and reports unavailability instead of confirming denial for an otherwise live viewer

### Requirement: State and group grants combine

The server SHALL grant the union of capabilities assigned to the account's current derived state and active manual groups. `member` and `guest` SHALL NOT inherit each other's grants. `none` SHALL have no implicit grant. Each admission SHALL use current grant sources. A grant SHALL NOT change affiliation, state, ESI authority or sign-in eligibility.

#### Scenario: A linked alt changes the account's effective state

- **WHEN** the account's only qualifying member character leaves the tree, and the next affiliation refresh commits an observation that leaves the account in a state without the permission
- **THEN** a previously signed-in main or alt loses that state-granted permission on the next protected admission

#### Scenario: Redundant sources protect a grant until the last is removed

- **WHEN** the same capability is granted by the account's state and by a group and the account then leaves that group
- **THEN** the state still grants the capability, and the next admission denies it after that state grant no longer applies

#### Scenario: An outside account has no implicit permission

- **WHEN** an account signs in with state `none` and no explicit grants
- **THEN** it can sign in but has no capabilities
- **AND** an administrator can give it a capability through explicit group membership without changing its state

### Requirement: State grants are deployment policy

At startup the server SHALL read optional `KANAME_STATE_CAPABILITY_GRANTS` as comma-separated `state:capability` pairs. Unset or empty means no state grants. It SHALL accept only `member` and `guest` states and declared ordinary capability IDs. It SHALL refuse startup for invalid or duplicate pairs, reserved capabilities, or a value over 16 KiB, naming the setting without quoting its value.

#### Scenario: The operator changes state grants

- **WHEN** the operator removes a valid state grant and restarts the server
- **THEN** an existing live session uses the new policy on its next access check, without a new CCP login

#### Scenario: The policy cannot grant a capability

- **WHEN** the setting contains an unsupported state, unknown or reserved capability, duplicate pair, malformed entry or too much data
- **THEN** the server refuses to listen and does not echo the value

### Requirement: Access administrators control manual groups

Access administrators SHALL be able to create, rename and archive manual groups, set ordinary capabilities, and assign members and managers by exact account ID. Archiving SHALL keep the group row and atomically remove its grants and assignments. The server SHALL reject unknown IDs and non-assignable capabilities without changes. Group reads SHALL be paged and SHALL NOT expose a directory of other accounts, CCP identities or affiliations.

#### Scenario: A group grants and then removes access

- **WHEN** an access administrator creates a group with the static-data administration capability, adds a target account and later removes it
- **THEN** that already-signed-in account can admit a static-data mutation after the add and cannot after the removal, absent another grant source

#### Scenario: A disabled group grants nothing

- **WHEN** an administrator archives a group with live member and manager assignments
- **THEN** its permissions, members and managers are cleared in the archive commit, and new admissions see neither grants nor management authority from that group

#### Scenario: An archive cannot complete

- **WHEN** an archive fails after starting to remove assignments but before it commits
- **THEN** the group stays active and retains all its grants and assignments

#### Scenario: An administrator submits an invalid assignment

- **WHEN** an administrator names an unknown account or asks an ordinary group to grant a protected capability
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
- **THEN** each request is denied without attempting to lock that group or resolving the supplied account ID

### Requirement: The first administrator is established once

The first eligible ordinary CCP sign-in from `KANAME_ESI_SSO_ADMIN_CHARACTERS` SHALL create the protected Administrators group and its first account membership in the sign-in commit. No other SSO path or known transferred signer SHALL bootstrap. No configured character SHALL give authority after bootstrap. The protected group SHALL NOT be renamed, archived or delegated. Only it SHALL grant access administration and ESI route totals, and it SHALL also grant static-data administration.

#### Scenario: Two listed signers race on an upgraded database

- **WHEN** the database has no recorded first administrator and two eligible signers attempt ordinary sign-in concurrently
- **THEN** after both sign-ins succeed, exactly one protected marker and one initial administrator membership are committed

#### Scenario: The first eligible sign-in rolls back

- **WHEN** an eligible sign-in rolls back after attempting the first-admin claim and another eligible signer completes ordinary sign-in
- **THEN** the failed sign-in leaves no protected group or membership, and the next signer establishes both in one commit

#### Scenario: A known transferred character tries to claim the unused bootstrap

- **WHEN** a listed character that Kaname knows changed owners completes ordinary sign-in before the first administrator is established
- **THEN** sign-in succeeds without a bootstrap grant, and another eligible signer can establish the first administrator

#### Scenario: Configuration changes after bootstrap

- **WHEN** the operator removes or changes the character list and restarts after the first administrator is established
- **THEN** the recorded account keeps its assignment and an ordinary sign-in through a different configured character grants no administrator authority

### Requirement: Administrator authority stays with its account

An access administrator SHALL be able to appoint another existing account with an unblocked linked signer. A removal SHALL leave an administrator with an unblocked linked signer. A verified transfer SHALL proceed even if no active administrator remains. It SHALL NOT move account assignments to the new account or reopen bootstrap.

Delegated managers have [membership authority only](#requirement-delegation-is-specific-to-a-group-and-to-membership).

#### Scenario: Another administrator takes over

- **WHEN** the sole active administrator tries to remove their assignment, then appoints a second eligible account and removes their assignment
- **THEN** the first removal is refused, the second is accepted, and the designated account can administer access on its existing live session

#### Scenario: The last signing character transfers

- **WHEN** the only administrator's last linked character transfers and the new CCP owner signs in
- **THEN** the old account keeps its administrator assignment but has no live signer, and the new account does not receive it and cannot bootstrap again

#### Scenario: Two administrators try to remove themselves

- **WHEN** two active administrators attempt concurrent self-removals, and the first removal commits while the second waits to check its removal
- **THEN** the second removal is refused and its account remains an administrator

#### Scenario: A replacement administrator loses its last signer before removal

- **WHEN** one administrator's transfer commits and leaves their account with no eligible signer before the other administrator's self-removal checks for a replacement
- **THEN** the removal is refused and the only remaining active administrator retains access

### Requirement: Connected Settings can show and change current access

The frame SHALL keep a live summary for the exact session. It SHALL refresh on protected-page entry, return to visibility, request or access change. Refresh, refusal or viewer change SHALL fence pending protected results. Only server confirmation SHALL enable privileged actions or show protected data. The app SHALL NOT use the former admin boolean or persist grants. Server admission, group operations and their retry rules SHALL stay unchanged.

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

#### Scenario: A delegated manager uses the interim Settings page
- **WHEN** a delegated manager opens Groups and access from Settings, the palette or `/settings/access`
- **THEN** only their delegated groups and existing membership actions are available
- **AND** the app does not open Admin, change the ID assignment flow, or give the manager any additional operation

#### Scenario: An access check hits the server work limit
- **WHEN** the summary read returns busy for the current viewer and server
- **THEN** the app retries that read once after a delay without a pilot press
- **AND** another busy answer offers Check again, a changed viewer or server discards the queued retry, and no mutation is retried

#### Scenario: An authority check does not belong to one page
- **WHEN** an eligible pilot leaves Settings for another open page
- **THEN** the frame still has the current viewer's capability summary and permission to show Admin is not abandoned just because Settings unmounted
- **AND** a query or fragment change on the same protected page does not itself start an extra access check

### Requirement: Access RPC admission is bounded

The server SHALL bound HTTP access RPCs before database authentication. It SHALL refuse excess requests as busy without queueing or contacting Postgres. It SHALL reject streamed access RPC authentication.

#### Scenario: All access request slots are held

- **WHEN** four access RPCs hold admission slots and a fifth HTTP access request arrives
- **THEN** the fifth gets an explicit busy response, performs no bearer or capability query, and starts no work
- **AND** a later request can proceed after a slot is released

#### Scenario: An access endpoint is named in a streaming request

- **WHEN** a streaming session names the HTTP-only access endpoint
- **THEN** it cannot reach database bearer authentication or an access operation

### Requirement: Show the pilot's own active group memberships

The account page SHALL show a bounded summary of the signed-in pilot's active member assignments. It SHALL NOT present delegated management as membership or expose another account's assignments. A viewer change or loss of confirmed access SHALL fence earlier results.

#### Scenario: An account belongs to and manages different groups

- **WHEN** a pilot belongs to two active groups, manages another and formerly belonged to an archived group
- **THEN** only the two active memberships can be listed, without other members' names or IDs

#### Scenario: Ten active memberships

- **WHEN** a pilot has ten active membership assignments
- **THEN** the summary sends and displays six group names in name order and the number four for the remainder, with no control to expand the list

#### Scenario: Membership changes during a refresh

- **WHEN** a newer refresh no longer includes a group and the earlier answer arrives last
- **THEN** the old group does not reappear, and any shortened summary distinguishes omitted memberships from no memberships

### Requirement: Assignment review hides the pilot's ID

Member, manager and administrator lists SHALL hide account IDs in rows, inputs, feedback and accessible names. Only the viewer's own row may identify its pilot by name. Find in this list SHALL match an exact pasted ID among loaded assignments of the authorized kind and group, never test account existence elsewhere. Adding by exact ID and permission checks SHALL remain unchanged.

#### Scenario: A match appears after another page

- **WHEN** an authorized manager pastes an ID absent from the first page, chooses Find, loads another page containing it and chooses Find again
- **THEN** the first answer refers only to the loaded list, the second moves the single matching row first and announces a match without exposing any digits
- **AND** changing the field, group, assignment kind or viewer invalidates the match and any pending selection

#### Scenario: Hidden input throughout the operation

- **WHEN** an admin types or pastes an account ID, corrects invalid input and adds the account
- **THEN** neither partial input nor a last digit appears or is spoken, the server receives the exact valid ID, and the refresh exposes no identifier

#### Scenario: Matched and unidentified removal

- **WHEN** an authorized pilot requests removal with and without a current match for that exact row
- **THEN** both confirmations focus Cancel, only the matching one asserts a match, and the other warns that correcting a mistake needs the pilot's ID before allowing explicit removal anyway
- **AND** cancellation performs no change, and reordering or a late reply cannot retarget the confirmation

#### Scenario: The exact assignment is removed or refused

- **WHEN** the administrator confirms removal of a selected assignment
- **THEN** the app submits once, on success announces removal and focuses the next row or list heading, and on last-administrator refusal keeps the row and announces the reason
- **AND** an unconfirmed outcome follows existing review rules without exposing the ID, and losing management access clears the list and input
