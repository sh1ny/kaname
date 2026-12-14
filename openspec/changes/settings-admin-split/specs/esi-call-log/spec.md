# EVE request pages

## MODIFIED Requirements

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
