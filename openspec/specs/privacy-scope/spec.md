# privacy-scope Specification

## Purpose
Decides what character-derived data each viewer may receive. Every read, reply and stream delivery goes through one privacy scope for the delivering viewer, and a check in CI fails when code skips it.

## Requirements

### Requirement: Character-derived data has a data class
Every column of every server table SHALL be classed. A personal column SHALL name one data class: Characters and alts, Corporation and alliance, Member state and groups, EVE request history, Skills, Signed-in devices or Permissions. Any other column SHALL be marked an org record or internal. Data read live from EVE for a character SHALL name its class too.

#### Scenario: The current tables are classed
- **WHEN** the bypass check reads the server's table models
- **THEN** every column has exactly one of a data class, org record or internal, and the check passes

#### Scenario: A new column has no class
- **WHEN** a table model gains a column that the class catalogue does not name
- **THEN** the bypass check fails and names the table and column

#### Scenario: A catalogue entry names no column
- **WHEN** the class catalogue names a table or column that no table model has
- **THEN** the bypass check fails and names the stale entry

### Requirement: The scope is made from the live session
A privacy scope SHALL be made only for a live, signed-in session and its account, inside the read that uses it. A read with no session, an expired or revoked session, or a session whose character has left the account SHALL get no scope and SHALL return its existing denied result with no personal data.

#### Scenario: A signed-in member reads
- **WHEN** a member with a live session reads their call log, roster, devices or permissions
- **THEN** the read is answered with the member's own rows

#### Scenario: The session was revoked before the read
- **WHEN** a session is revoked and its bearer then reads any of those addresses
- **THEN** each read returns its denied result and no rows

#### Scenario: The character moved to another account
- **WHEN** the session's character has been transferred to another account and the old session reads the roster
- **THEN** the read returns its denied result and no characters of either account

### Requirement: Without a policy a viewer sees own data and org records
Until members can agree to share, the scope SHALL allow personal data only when it belongs to the viewer's own account, and org records to anyone the capability gate admits. This SHALL hold for administrators too, whatever audience a saved policy names. A reply SHALL leave out another account's personal data, with no marker, count or error that reveals it. The one exception is the link refusal after fresh EVE proof, which tells the prover only that their own character is on another account.

#### Scenario: Own call log only
- **WHEN** an administrator reads their call log while other accounts have receipts in the same period
- **THEN** only receipts of the administrator's own account are returned

#### Scenario: A cursor from another member
- **WHEN** a member who has rows of their own pages their call log or either roster read with a cursor copied from another member's reply
- **THEN** the reply holds only the member's own rows or a denied result, and none of the other member's rows

#### Scenario: Another account's characters
- **WHEN** a member reads the roster while another account holds characters in the same corporation
- **THEN** the reply holds only the member's own account's characters, and its counts include none of the other account's

#### Scenario: Skills for a character outside the account
- **WHEN** a member asks for the skills of a character that is not linked to their account
- **THEN** the read is refused with the existing `notAuthorized` result and no EVE request is made

#### Scenario: Link refusal needs fresh proof
- **WHEN** a member asks to link a character that sits on another account holding more than one character, once with fresh EVE proof of that character and once by naming it without proof
- **THEN** the proven request gets the existing "on another account" refusal, and the unproven one learns nothing about the other account

#### Scenario: Proven link of a standalone account
- **WHEN** a member links, with fresh EVE proof, a character that is the only character of an eligible standalone account
- **THEN** the link succeeds as today: the character moves, the standalone account is retired and the reply says it was absorbed

#### Scenario: Org records
- **WHEN** a member with the right capability reads the installed organisation tree or group list
- **THEN** the org records are returned as before

#### Scenario: A saved audience is not permission
- **WHEN** the saved policy makes every kind Required for administrators and every member, and an administrator reads the roster, the call log and another member's skills
- **THEN** each reply is the same as under the same levels with empty audiences, and holds nothing of another account

### Requirement: Own-only classes never reach another viewer
Signed-in devices and Permissions SHALL be own-only: no viewer other than the account's own SHALL receive them, whatever their capabilities. Server-held EVE tokens, session digests and stored proof verifiers SHALL NOT be sent to anyone. A session reference SHALL go only to its own session, never in a device list. A credential or one-use proof the server issues to its recipient, such as a new session at sign-in or an Undo proof, keeps its existing delivery rules.

#### Scenario: Devices of another account
- **WHEN** an access administrator lists signed-in devices or tries to revoke a session of another account
- **THEN** the list holds only the administrator's own sessions, and the revoke returns the result of a missing session

#### Scenario: Permissions of a group member
- **WHEN** a group manager reads the people of a group they manage
- **THEN** no member's permissions, holder state or token state is in the reply

#### Scenario: Stored secrets in any reply
- **WHEN** a member reads their viewer, devices, roster, skills or call log
- **THEN** no reply holds an EVE access or refresh token, a session digest or a stored proof digest, and the device list holds no session reference

#### Scenario: Session reference to its own session
- **WHEN** a pilot signs in on the web and then reads the viewer from that session
- **THEN** the web sign-in outcome and the viewer reply both carry that session's reference, and neither carries the bearer's digest

#### Scenario: Native sign-in keeps its reply
- **WHEN** a pilot signs in from the native app and then reads the viewer
- **THEN** the sign-in reply keeps its existing shape without a session reference, and the viewer reply carries it

### Requirement: Assignment reads keep their narrow exception
Assignment replies SHALL be the scope's only exception to own data: the group index, people list, search, Add and Check results, and the group receipt returned after another group edit. Each SHALL return exactly what the groups-and-capabilities requirements allow the caller's role for the selected group, as ADR 0025 limits it, and nothing more. No assignment reply SHALL carry affiliation, an account number or a total for a whole query.

#### Scenario: Administrator search
- **WHEN** an access administrator searches three letters of a registered character's name
- **THEN** up to five matches return with name, portrait, main and member state, and none carries corporation, alliance or an account number

#### Scenario: Manager search of another group
- **WHEN** a delegated manager searches for an exact name in a group they don't manage
- **THEN** the search is denied and returns no match

#### Scenario: Member without an assignment role
- **WHEN** a member with no assignment role reads a group's people list
- **THEN** the read is denied and returns no person

#### Scenario: Add result for a manager
- **WHEN** a delegated manager adds an exact-name match to a group they manage
- **THEN** the result's person holds only the name, portrait and the controls the manager may use, with no main, member state or affiliation

#### Scenario: Receipt after an administrator renames a group
- **WHEN** an access administrator renames an ordinary group
- **THEN** the returned group holds the new name, the member count and the manager count, and no active-administrator count

#### Scenario: Administrators group in the index
- **WHEN** an access administrator reads the group index
- **THEN** the protected Administrators group holds its member count and active-administrator count, and no manager count

#### Scenario: Receipt after a delegated manager adds a member
- **WHEN** a delegated manager adds a member to a group they manage
- **THEN** the returned group holds the member count, and no manager or admin count

#### Scenario: Check after the pilot changes permissions
- **WHEN** a manager holds a selection from search, and the selected pilot then grants or removes Skills or changes a reading assignment, with nothing else changed
- **THEN** Check gives the same result as when nothing changed

#### Scenario: Check after the character leaves and rejoins
- **WHEN** a manager holds a selection from search for a character with no assignment, and the character is detached and then linked to the same account again
- **THEN** Check reports the selection as moved, and Add refuses it

#### Scenario: Selection from before the upgrade
- **WHEN** a manager submits a selection issued before the membership revision existed
- **THEN** Add refuses it as moved, and Check returns the assignment only if one already exists, otherwise moved

#### Scenario: Delegated rename
- **WHEN** a delegated manager tries to rename a group they manage
- **THEN** the rename is denied as before and no group is returned

#### Scenario: Member counts of a managed group
- **WHEN** a delegated manager reads the index of a group with three members
- **THEN** the group's member count is returned, because the manager may list those members; the 5-member rule does not apply to it

### Requirement: Aggregates need five distinct accounts
An aggregate is a count or sum over personal data the viewer may not see row by row. It SHALL be released only when at least the threshold of eligible distinct accounts contribute; alts count once. Eligibility and the released values follow the call log's existing rules. A group below the threshold SHALL be left out of the reply with no marker, count or reason.

#### Scenario: Five accounts contribute
- **WHEN** five eligible accounts, none sharing a character and none excluded, each make calls to one authenticated route in a released window
- **THEN** that route's total and error count are returned

#### Scenario: Four accounts with many alts
- **WHEN** four accounts with five characters each are the only contributors to a route
- **THEN** that route is absent from the reply, and the reply has the same fields as a reply in which it never had calls

#### Scenario: Shared character
- **WHEN** a fifth account counts only through a character that another contributing account also used in the window
- **THEN** neither of those accounts counts toward the threshold and the route stays absent

### Requirement: Aggregates allow no drill-down
An aggregate reply SHALL carry no per-account, per-character or per-session field, and its read SHALL accept no filter, period, subgroup or member argument. Every aggregate SHALL be computed over a fixed window that the caller doesn't choose.

#### Scenario: An aggregate read with a filter
- **WHEN** a caller adds a period, member, character or route field to a route-totals request
- **THEN** the reply is the same released totals as without the field, and no entry is narrowed by it

#### Scenario: A released aggregate
- **WHEN** an administrator reads released route totals
- **THEN** each entry holds only the route, its total and its error count

### Requirement: One setting raises the threshold
The aggregate threshold SHALL default to 5 and SHALL be raised only through the server setting `KANAME_PRIVACY_MINIMUM_MEMBERS`. Every aggregate, the route totals included, SHALL use it. An unset or empty setting SHALL mean 5. A value that is not a whole number or is below 5 SHALL stop the server at start with a message naming the setting. The self-host Compose setup SHALL pass the setting to the server.

#### Scenario: Raised threshold
- **WHEN** the server starts with the setting at 8 and seven eligible accounts contribute to a route
- **THEN** the route is absent from released totals

#### Scenario: Raised threshold met
- **WHEN** the server starts with the setting at 8 and exactly eight eligible accounts contribute to a route
- **THEN** the route's total and error count are released

#### Scenario: Raised through the self-host setup
- **WHEN** an operator sets the value to 8 in the self-host environment file and recreates the server
- **THEN** the running server's threshold is 8

#### Scenario: Empty value
- **WHEN** the self-host setup passes the setting empty because the operator didn't set it
- **THEN** the server starts with the threshold at 5

#### Scenario: Value below five
- **WHEN** the server starts with the setting at 3
- **THEN** start fails with a message naming `KANAME_PRIVACY_MINIMUM_MEMBERS` and the server serves nothing

#### Scenario: Not a number
- **WHEN** the server starts with the setting at `five`
- **THEN** start fails with a message naming the setting

### Requirement: Data read without a scope stays sealed
Every reply, route response, stream send and public bus delivery SHALL take its value from the privacy module's delivery call. Data read without a scope SHALL come back sealed, and only the privacy module SHALL open it, for seven named cases: making a scope, an admission about the caller's own standing, an issued credential, an aggregate past the threshold, the outcome of the caller's own mutation, a background job's end state, and a read of the caller's own account for its own request.

#### Scenario: Sign-in result goes to its own request
- **WHEN** a pilot completes sign-in while another session of a different account is open
- **THEN** only the request that started the sign-in receives the new session and its character, and the other session receives nothing about it

#### Scenario: Outcome of a remote sign-out
- **WHEN** a member signs out one of their own other devices, and then asks to sign out a session number that isn't theirs
- **THEN** the first reply says the device was signed out, and the second gets the same reply as a session that doesn't exist

#### Scenario: Gate decision without the grants
- **WHEN** a member who neither holds the access-admin right nor manages a group asks for the group index
- **THEN** the reply is a denial and names no group, grant or other account

#### Scenario: A token refresh outside an admitted vault operation
- **WHEN** code asks for a vault refresh outside a vault operation that a read of that character opened, or a request's own read tries to refresh
- **THEN** the request fails, no refresh step runs, and only the vault's own result ever leaves an admitted operation

### Requirement: A check fails on any bypass
`mise run check` and CI SHALL run a bypass check over the server's `lib` and `bin` code. It SHALL fail on any exit that skips the delivery call, any read of a personal table outside the scope's filtered tables or an internal run, any internal run whose data escapes other than sealed, and any bus subscription outside the privacy module. The thirty-three parts design D2 defers to the next change are checked from then on.

#### Scenario: The current tree passes
- **WHEN** the check runs on the change's server code
- **THEN** it passes and lists no finding

#### Scenario: Parts deferred to the next change
- **WHEN** the check runs on this change's code
- **THEN** it does not yet check stream sends inside an endpoint's callbacks, reads inside the privacy module outside `fragments.dart` and the entry-point callbacks, the no-copy and no-throw rules in `OwnRead` callbacks, an `OwnKey` or `OwnRead.open` result as a holder, an `AssignmentScope` argument to `CapabilityGate.reading`, admission outside its named functions in its two trusted files, a public stream that drops only its scope check, a vault call on a receiver not named `vault`, rows copied out with `insertAll` or through a local alias, SQL constants a parameter shadows, a `Response` built through an import prefix, a serializable exception thrown from a local, explicit `const` test-only constructors, a subscription on an aliased `session.messages` or a bound `subscribe` reference, a table named only in a later conditional SQL branch, generated ORM reads through an import prefix, a nested declaration shadowing an outer collection, a request helper that takes a plain `Session`, a fragment condition left only in an SQL comment, an endpoint that extends an intermediate endpoint base, a table name split across an interpolated SQL constant, a serializable throw inside a delivering helper, a cascaded stream send, a personal row written into a caller's output object, a send through an inferred sink local, SQL through a stored database method, a scope lookup's facts read from rows other than the caller's own, a destructuring assignment to an outer variable, a fragment condition no longer joined by `AND`, an attempt-slot subclass in a part file, or a send on an inferred broadcast controller, and manual review covers them

#### Scenario: A read without a scope
- **WHEN** a fixture adds a function that selects from a personal table through SQL text, including text built from constants, outside an internal run and without the scope's tables
- **THEN** the check fails and names the file, line and table

#### Scenario: A scoped read that drops the owner filter
- **WHEN** a fixture copies a scoped read and names the personal table directly instead of the scope's filtered table
- **THEN** the check fails and names the table

#### Scenario: A filtered table without one of its conditions
- **WHEN** a fixture removes one condition from a scope's filtered table, such as the owner account or, for call-log receipts, the link, blocked or generation condition
- **THEN** the check fails and names the table and the missing condition

#### Scenario: A personal flag from an internal run reaches a route
- **WHEN** a fixture's route sends whether a caller-chosen character exists, read inside an internal run
- **THEN** the check fails and names the route's exit

#### Scenario: A reply that skips the delivery call
- **WHEN** a fixture's endpoint returns a model, or a route builds a response, without the delivery call
- **THEN** the check fails and names the exit

#### Scenario: An internal run copies data out
- **WHEN** a fixture's internal run adds a row it read to a list declared outside the run
- **THEN** the check fails and names the run

#### Scenario: Required work still passes
- **WHEN** fixtures shaped like the live-session lookup, the affiliation sweep, route totals, sign-in and the assignment search run through the check
- **THEN** none of them is a finding

#### Scenario: A vault call outside an admitted operation
- **WHEN** a fixture takes, inspects or parks a vault token outside a read's vault operation, or makes a refresh read outside the vault store and the grant check
- **THEN** the check fails and names the call

#### Scenario: A direct subscription
- **WHEN** a fixture subscribes to a public or scoped topic outside the privacy module
- **THEN** the check fails and names the topic

#### Scenario: SQL text the check cannot read
- **WHEN** a function outside an internal run passes SQL text that isn't built from constants, the scope's tables or a checked identifier to the database
- **THEN** the check fails and asks for one

### Requirement: Workers deliver nothing to people
Worker isolates SHALL hold no scope, bus or session and SHALL send no reply to an app. A worker's result SHALL reach people only through main-isolate reads and bus deliveries, which pass the scope.

#### Scenario: Worker code reaching for delivery
- **WHEN** a fixture under the worker code imports the realtime bus or builds an endpoint reply
- **THEN** the bypass check fails and names the import or reply

#### Scenario: Affiliation update reaches a member
- **WHEN** the affiliation job records a new corporation for a member's character
- **THEN** the member sees it on their next roster read, through the scope, and no other account sees it
