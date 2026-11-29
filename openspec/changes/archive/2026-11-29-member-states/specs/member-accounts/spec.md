## MODIFIED Requirements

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

## ADDED Requirements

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
