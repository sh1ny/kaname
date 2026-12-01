## MODIFIED Requirements

### Requirement: Privacy-scoped call-log reads

Own reads, even for admins, SHALL require a live viewer, the receipt's account, a linked and unblocked character, and its current ownership generation. Only a live viewer with the protected ESI route-totals capability SHALL receive aggregates. Aggregates show only route and error counts, without period or subgroup filters or refusals counted as errors. Private routes need five eligible accounts, configurable upward. Five full UTC days become eligible one minute after UTC midnight by database time. The server SHALL wait for the committed seal before publishing.

#### Scenario: Own rows only
- **WHEN** a viewer reads a log containing own, other and unattributed rows
- **THEN** only the viewer's own rows are returned, even when the viewer is an admin

#### Scenario: No trusted viewer or admin grant
- **WHEN** a read lacks a trusted viewer, or a viewer without the ESI route-totals capability requests aggregates
- **THEN** access is denied without returning call-log data

#### Scenario: Sufficient and insufficient contributors
- **WHEN** an admin requests route totals and one route meets the contributor threshold while another falls below it
- **THEN** only the qualifying route is returned with its total and error count, with no per-character fields, period or subgroup filters, and no refusal counted as an error

#### Scenario: Character ownership changes
- **WHEN** a new member acquires a character for which a previous member has call-log rows
- **THEN** the previous member's rows do not appear in the new member's history

#### Scenario: An account can see its linked characters' receipts
- **WHEN** an unblocked linked character has a retained receipt for the viewer's account and that character's current ownership generation within the requested page, and the viewer signs in through a different linked character
- **THEN** the viewer's own history includes that receipt

#### Scenario: Linking and unlinking do not move earlier receipts
- **WHEN** a character with receipts for one account is linked to another account
- **THEN** the new account cannot read the old account's receipts for that character, and the old account cannot read receipts for that character while it is unlinked from it
- **AND** aggregate counts retain the account recorded on each receipt regardless of later roster changes

#### Scenario: Several alts of one member
- **WHEN** five characters from the same member account are the only contributors to a private route
- **THEN** the route is suppressed under a threshold of five members

#### Scenario: Stable closed periods
- **WHEN** a pre-midnight insert completes during the one-minute grace, and an admin reads before and after the next window's seal commits
- **THEN** the counts stay unchanged through the grace, and the new five-day UTC window first appears after sealing and includes the insert

#### Scenario: Public probe
- **WHEN** the only observation for a public route is a status probe in a closed day
- **THEN** the route counts include the observation without applying the private contributor threshold

#### Scenario: Unattributed authenticated call
- **WHEN** an authenticated call is recorded without a trusted member association
- **THEN** it is excluded from individual reads and from private route counts and threshold qualification

#### Scenario: Write misses its deadline
- **WHEN** a receipt stamped before midnight reaches the database after its ten-second deadline
- **THEN** no row is stored, a fixed diagnostic is reported, and the released counts do not change

#### Scenario: Slow commit spans release
- **WHEN** a pre-midnight append passed its deadline check but remains uncommitted when an admin reads counts after release
- **THEN** the read includes that row or fails unavailable, and later reads do not vary totals for that window

#### Scenario: Static-data administration does not grant route totals
- **WHEN** an account receives static-data administration through an ordinary group or state and requests route totals
- **THEN** no route totals are returned, and the account can still read its own eligible receipts

### Requirement: The connected app reads the viewer's ESI call log

Authenticated app reads SHALL use the privacy-scoped data-access interface. The server SHALL derive the viewer and current ownership from validated identity. Individual reads SHALL be bounded newest-first pages. The protected ESI route-totals capability SHALL authorize fixed-window aggregates. The app SHALL discard replies after viewer or server changes and SHALL clear aggregate rows and fence pending totals when authority is unconfirmed or lost, without clearing own history solely for that reason.

#### Scenario: A member pages through their own calls

- **WHEN** a signed-in member who made a scoped ESI call opens their call history and requests an older page
- **THEN** the app displays only that viewer's rows, at most 100 per response, without handing the caller a filter for another member or character

#### Scenario: An admin reads both views

- **WHEN** a signed-in admin opens the individual and aggregate views
- **THEN** the individual view contains only that admin's own rows, and the other view contains only the allowed fixed-window route totals and error counts

#### Scenario: An anonymous or forged viewer requests data

- **WHEN** a caller lacks an authenticated viewer, tries to choose another viewer, or requests aggregates without the ESI route-totals capability
- **THEN** no protected data is returned, and a cursor copied from another viewer cannot expose that viewer's rows

#### Scenario: A reply arrives after sign-out or server change

- **WHEN** an earlier call-log request completes after the connected identity or server has changed
- **THEN** the app discards that answer and does not show the old viewer's data

#### Scenario: Log reads reach the server work limit

- **WHEN** a viewer opens another log read while their first is still running, or a read cannot get a server work slot
- **THEN** it returns a fixed busy result without querying capabilities, starting protected work or returning another viewer's page

#### Scenario: Totals leave a slot for own history

- **WHEN** three different accounts' totals requests hold their slots at the capability check and a fourth account requests totals
- **THEN** the fourth totals request returns `busy` without a capability query, seal read or cache access
- **AND** while the three slots remain held, another account can read its own eligible receipts

#### Scenario: Admins read the same released window

- **WHEN** two authorized readers request route totals for one released window before the next window opens
- **THEN** they receive the same counts and only one successful aggregation is needed for that window

#### Scenario: A late aggregate reply cannot restore revoked access

- **WHEN** an allowed totals reply is delayed while the same viewer refreshes and loses authority, then the reply arrives
- **THEN** no aggregate rows reappear, and the viewer can still read their own eligible receipts

### Requirement: Account changes invalidate affected call-log access

The server SHALL check the live ESI route-totals capability before aggregate admission, including cache hits. The app SHALL clear own history and reject pending replies before sending unlink and again on any completion. An ambiguous unlink SHALL keep history unavailable until session recovery. A confirmed link SHALL also invalidate own history even if the acting session stays the same.

#### Scenario: The remaining member reads history again after unlink
- **WHEN** a member unlinks an alt and requests a new own page on the same signing session
- **THEN** the new page contains only receipts for the characters still linked and unblocked

#### Scenario: A late response cannot restore a locally removed character's history
- **WHEN** a pre-unlink own-history reply arrives after the same app has confirmed an unlink
- **THEN** the app clears its previous history view and does not display the late reply

#### Scenario: The app loses an unlink reply
- **WHEN** the same app sends unlink for an alt outside the first roster page and loses the reply while the write is still unsettled or after it commits
- **THEN** old and pending history remains hidden, and the old session cannot read a recovery page
- **AND** after confirmed old-session revocation and a fresh sign-in, the next history read starts at page one and reflects the settled membership

#### Scenario: A revoked admin cannot read cached totals
- **WHEN** an administrator's session or the account's route-totals capability is revoked before aggregate admission and the requested window is already cached
- **THEN** the response is denied and contains no route totals
