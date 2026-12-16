# esi-call-log Specification

## Purpose

Provides recent ESI diagnostics without retaining credentials or delivering other members’ individual call histories.

## Requirements

### Requirement: Secret-free scheduler history

The call log SHALL record terminal scheduler outcomes with a timestamp, catalogue operation, outcome, HTTP status when known, cost, elapsed latency and catalogue bucket when applicable. It SHALL distinguish intentional not-sent refusals from errors. It SHALL NOT persist tokens, request targets, parameters, headers, bodies, raw exceptions or arbitrary upstream strings.

#### Scenario: Upstream response
- **WHEN** a scheduled ESI exchange receives a successful response with valid cost metadata
- **THEN** one row records the catalogue operation and bucket, observed cost, status and latency

#### Scenario: Refusal and failure
- **WHEN** one request is refused before dispatch and another exchange fails after dispatch
- **THEN** the refusal is recorded as not sent with zero cost and the exchange failure is recorded as an error

#### Scenario: Unknown operation
- **WHEN** the requested operation is not in the catalogue
- **THEN** the scheduler refuses it and writes no row

#### Scenario: Secret-bearing inputs
- **WHEN** credentials, request arguments, response headers or bodies, or a thrown exception contain secret markers
- **THEN** no marker appears in any persisted column

#### Scenario: Unusable success response
- **WHEN** generated decoding fails on an HTTP 2xx response for either a poll or a non-poll call
- **THEN** the log records an error with the received HTTP status

#### Scenario: Log write cannot complete
- **WHEN** storage rejects a write or the logging capacity is exhausted
- **THEN** the caller receives its original ESI outcome, the request is not replayed, and a fixed diagnostic is reported

### Requirement: Seven-day retention

Reads SHALL omit rows at least seven days old. Storage SHALL remove expired rows through routine pruning.

#### Scenario: Retention boundary
- **WHEN** the clock reaches exactly seven days after a row was recorded
- **THEN** reads omit the row and the next successful prune deletes it, while the younger row remains visible and is not deleted

#### Scenario: Pruning resumes after interruption
- **WHEN** the next successful prune runs after the server misses a scheduled prune
- **THEN** it removes rows already expired, including those that expired during the interruption

### Requirement: Privacy-scoped call-log reads

Own reads, even for admins, SHALL require a live viewer, the receipt's account, a linked, unblocked character and its current ownership generation. Only live viewers with the protected ESI route-totals capability SHALL get route and error counts, with no period or subgroup filters or refusals counted as errors. Private routes need five eligible accounts, configurable upward. Publish five full UTC days only after the seal commits and at least one minute after UTC midnight by database time.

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

Through privacy-scoped reads, the app SHALL show own history in Settings and released totals in Admin. The server SHALL derive the viewer and current ownership from validated identity. Own pages SHALL be newest-first and bounded. The protected ESI route-totals capability SHALL authorize fixed-window aggregates. The app SHALL discard replies after viewer or server changes and clear totals, but not own history, when totals authority is unconfirmed or lost.

#### Scenario: A member pages through their own calls
- **WHEN** a signed-in member opens their request history in Settings and requests an older page
- **THEN** the first page loads on entry and shows only the viewer's rows, at most 100 per response, without a filter for another member or character
- **AND** an older-page failure keeps the visible rows for the same eligible viewer and offers a read retry

#### Scenario: An admin reads both views
- **WHEN** an administrator opens Settings EVE request history and Admin EVE requests
- **THEN** Settings shows only that admin's own history with no totals option
- **AND** Admin shows only the existing released route totals and errors, with no individual receipts or period control

#### Scenario: An anonymous or forged viewer requests data
- **WHEN** a caller lacks a trusted viewer, tries to choose another viewer or requests totals without the protected capability
- **THEN** no protected data is returned, and a cursor copied from another viewer cannot expose that viewer's rows

#### Scenario: A reply arrives after sign-out or server change
- **WHEN** an earlier call-log request completes after sign-out, viewer replacement or a server change
- **THEN** the app discards that answer and does not show the old viewer's data

#### Scenario: Log reads reach the server work limit
- **WHEN** a viewer opens another log read while their first is still running, or a read cannot get a server work slot
- **THEN** it returns the existing busy result without querying capabilities, starting protected work or returning another viewer's page

#### Scenario: Totals leave a slot for own history
- **WHEN** three different accounts' totals requests hold their slots at the capability check and a fourth account requests totals
- **THEN** the fourth totals request returns `busy` without a capability query, seal read or cache access
- **AND** while the three slots remain held, another account can read its own eligible receipts

#### Scenario: Admins read the same released window
- **WHEN** two authorized readers request route totals for one released window before the next window opens
- **THEN** they receive the same counts and only one successful aggregation is needed for that window

#### Scenario: A late aggregate reply cannot restore revoked access
- **WHEN** permission to read route totals becomes unconfirmed or revoked while a totals request is pending
- **THEN** the app hides the Admin page or replaces its contents with the access state, and the old reply cannot restore totals
- **AND** the same viewer's eligible own history remains available in Settings

#### Scenario: Own request labels use only the viewer's available account data
- **WHEN** an own receipt has a currently loaded character name and a known operation, or either label is not available
- **THEN** Settings shows the current own-account name and readable operation when available
- **AND** a missing character label never shows an identifier or causes another-account lookup, and a missing operation label uses the known EVE operation name

#### Scenario: Totals explain privacy without diagnosing a missing row
- **WHEN** the Admin page explains the released totals or shows a confirmed empty release
- **THEN** it applies the few-accounts explanation only to private requests and does not infer a reason for an empty result

#### Scenario: No calls, no totals or a failed read
- **WHEN** the server returns a successful empty own page, an empty released totals window or a failed read
- **THEN** the relevant page distinguishes a confirmed empty answer from a read that is unavailable or busy

### Requirement: Receipt ownership and aggregate eligibility follow recorded activity

Each receipt SHALL keep the account, target character whose grant served the call, its ownership generation and the account’s exclusion status from one live admission snapshot. Link and unlink SHALL NOT reattribute receipts. For a fixed release window, the server SHALL exclude from private threshold qualification every account sharing a recorded character with another account in the window. Once a route qualifies, its totals SHALL count its attributed receipts.

#### Scenario: Independent accounts qualify the route despite other overlapping accounts
- **WHEN** five accounts with no shared recorded character and two accounts with a shared recorded character contribute attributed receipts to one private route in the release window
- **THEN** the private route qualifies and its row includes all its attributed calls

#### Scenario: One character recorded under several accounts cannot meet the threshold
- **WHEN** the only activity on a private route comes from the same character under five account IDs in one release window
- **THEN** the route is suppressed under the threshold of five

#### Scenario: Sharing observed on another route affects private qualification
- **WHEN** five apparently separate accounts contribute to a private route in one release window, and receipts on a different route show that two of the accounts shared a character in that window
- **THEN** the first route is suppressed because only three of its contributors qualify

#### Scenario: A delayed receipt keeps its admission snapshot
- **WHEN** an admitted request is held while membership changes, and another request is admitted afterward
- **THEN** the held request's receipt keeps its original account, target character and exclusion stamp
- **AND** the later receipt uses its own live admission snapshot

#### Scenario: An alt's grant serves another signer's request

- **WHEN** a pilot signed in as the main reads a linked alt's skills and then unlinks the alt before the receipt arrives
- **THEN** the receipt names the admitted account, the alt and its ownership generation and the account's exclusion at admission, never the main in place of the alt
- **AND** neither the former account while the alt is detached nor a different account the alt joins can see that individual receipt

#### Scenario: A linked target's receipt is visible

- **WHEN** the alt stays linked and unblocked under the same ownership generation and a live session on the same account reads its history
- **THEN** the history includes the alt's eligible receipt regardless of which linked character signed in

### Requirement: Known membership splits do not qualify as independent accounts

Unlinking SHALL preserve detachment for the life of the identity. Kaname SHALL record the first exclusion time for an account a detached character starts or joins. That record SHALL NOT be updated or deleted, even after retirement. New receipts SHALL stamp exclusion at admission. A window SHALL apply an exclusion only if its time precedes the fixed cutoff. A stamp SHALL NOT override the cutoff. M2 receipts SHALL keep their attribution without a detachment stamp.

#### Scenario: Alts split before any receipt for the original account
- **WHEN** five distinct alts leave one account, each starts a new account, and only those new accounts contribute to a private route
- **THEN** the route is suppressed even when the window has no receipt linking those characters to the original account

#### Scenario: A detached character joins an existing account
- **WHEN** a detached character joins another account and then leaves it again
- **THEN** that account's subsequent receipts still carry the exclusion even when a different character signs in
- **AND** an independent route that qualifies can still count those attributed receipts in its totals

#### Scenario: A join before first release excludes earlier receipts from qualification
- **WHEN** a detached character joins an existing account before the fixed release cutoff, after that account made its last call in the window
- **THEN** the account does not qualify in that window even though none of its receipts carries the exclusion
- **AND** recomputing the window after account retirement reaches the same result

#### Scenario: A pre-cutoff exclusion commits during the release read
- **WHEN** a membership transaction records an exclusion before cutoff, then commits after a release read reaches the barrier
- **THEN** a successful read excludes the account from threshold qualification

#### Scenario: A pre-cutoff exclusion rolls back during the release read
- **WHEN** a pending pre-cutoff exclusion rolls back while a release read waits at the barrier
- **THEN** the rolled-back exclusion does not change eligibility

#### Scenario: An unsettled exclusion prevents release at the lock deadline
- **WHEN** the release lock deadline expires with a pre-cutoff exclusion still uncommitted
- **THEN** the read returns unavailable and returns no aggregate rows

#### Scenario: A join at cutoff does not alter the previous window
- **WHEN** the first exclusion of an account takes effect exactly at the fixed cutoff for a window
- **THEN** that exclusion does not affect that window, even if the first aggregate read runs after the join

#### Scenario: A join after cutoff leaves a released window unchanged
- **WHEN** the first exclusion of an account takes effect after the fixed cutoff for a window and the account later retires
- **THEN** an empty-cache recomputation leaves the previous window unchanged while its receipts remain retained

#### Scenario: A stamped receipt lands in an older window after a clock step
- **WHEN** an account is first excluded at or after cutoff before the window seals, and a backward clock step puts a later stamped receipt inside that window
- **THEN** the first release does not disqualify the account for that exclusion, and later windows whose cutoff is after the recorded exclusion time still apply it

#### Scenario: Recorded eligibility does not depend on live accounts
- **WHEN** an account becomes excluded after it contributed eligible receipts, including M2 receipts, and the receipts in a previously released window do not record that exclusion
- **THEN** recalculating that window gives the same qualification and counts as before, even if the account no longer exists

### Requirement: Released aggregate windows cannot go backward

Until first seal, use database time. No append or exclusion SHALL alter a sealed window. The server SHALL recheck the durable seal before any aggregate response, including cache hits, and SHALL NOT return superseded or partial rows. A prune touching the latest sealed inputs SHALL advance the seal under the exclusive release lock in the same transaction, with one database UTC sample for eligibility and retention. If it cannot advance the seal, the batch SHALL roll back.

#### Scenario: Recomputing after a backward database-clock step
- **WHEN** a window has been released and the database clock steps backward, a new exclusion and receipt for the sealed range are attempted, and the server restarts
- **THEN** the receipt is refused, the exclusion cannot affect the sealed window, and a new read returns the same counts for that retained window

#### Scenario: The clock steps backward before the window is ever sealed
- **WHEN** the database clock passes a cutoff without sealing that window, moves back, and records an exclusion before the cutoff
- **THEN** the first seal uses the recorded database time and applies that exclusion

#### Scenario: A newer seal supersedes a pending aggregate response
- **WHEN** an aggregate calculation or cache hit selects a window and a newer seal commits before response admission
- **THEN** the request returns unavailable and contains no aggregate rows from the older window

#### Scenario: A seal cannot be confirmed
- **WHEN** the server cannot confirm a new seal before computing or returning its result
- **THEN** it returns unavailable without publishing a partial window
- **AND** a later read can use any seal that has committed but cannot move it backward

#### Scenario: Pruning advances beyond the previously sealed input
- **WHEN** a prune would remove receipts from the latest sealed window but its seal advance fails before commit
- **THEN** both the previous seal and its inputs remain intact
- **AND** when a later prune commits its seal advance and deletions, neither a backward clock step nor restart can make the server publish the superseded window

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

### Requirement: A transfer keeps past owners' individual receipts private

Kaname SHALL advance ownership generation on transfer and stamp every attributed receipt at ESI admission. Own reads SHALL also match the character's current generation. Existing identities and receipts SHALL start at zero. Transfer SHALL NOT rewrite, reattribute or prune receipts or change aggregate qualification or sealed windows. The existing first-exclusion rule SHALL apply to accounts the detached character starts or joins.

#### Scenario: New ownership records a readable receipt without carrying history over
- **WHEN** the transferred character completes ordinary sign-in, gets a new scoped grant and makes an ESI call
- **THEN** its new account can read the new receipt, and it cannot read individual receipts from the previous owner

#### Scenario: A transferred character rejoins a former account
- **WHEN** the character is eligible to link after transfer and rejoins a Kaname account that previously recorded receipts for it
- **THEN** the next own-history read returns only eligible receipts of the current ownership generation
- **AND** changing the hash back in a later verified transfer does not make an older generation visible again

#### Scenario: A call admitted before transfer records its receipt late
- **WHEN** a call admitted for the previous owner settles and records its receipt after transfer
- **THEN** the receipt keeps the old account, target character, exclusion stamp and ownership generation from admission, and no new owner can read it

#### Scenario: Transfer retains the existing aggregate exclusion rule
- **WHEN** a transferred character starts or joins an account before a release cutoff
- **THEN** the first exclusion follows the same rule as other detachment, and the earlier receipts keep their original attribution and retention
- **AND** a sealed window retains the same count after restart

#### Scenario: An upgrade keeps own receipts of unchanged characters visible
- **WHEN** an existing live account reads its own eligible receipts after the upgrade with no transfer for those characters
- **THEN** the page still includes those receipts
