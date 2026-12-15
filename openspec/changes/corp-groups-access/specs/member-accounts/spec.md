# Spec Delta

## MODIFIED Requirements

### Requirement: Own account state and affiliation share a roster snapshot

The server SHALL deliver state and observed affiliation together in one exact live-session roster read. Both SHALL come from the same snapshot and, in the roster, only from the viewer's account, even for an admin. Only the access admin assignment view in groups-and-capabilities may show another account's state, never its affiliation. An architecture check SHALL reject bypasses. Older servers omitting these fields SHALL leave the original roster usable.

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
- **WHEN** Account and characters receives a successful older-server roster reply
- **THEN** it shows the main, signer and roster rows without member-state or affiliation labels
- **AND** a new-server reply with explicit `none` and no observation instead shows no membership and unknown affiliation

#### Scenario: An outbound reader bypasses the own-account scope
- **WHEN** production code outside the owning modules reads raw affiliation storage or calls the unscoped account-state reader
- **THEN** the architecture check fails and identifies the access

#### Scenario: An administrator reads another person's assignment
- **WHEN** an access admin inspects another account in a group or searches to assign it
- **THEN** the assignment view can show that account's state but no affiliation, and the account roster still contains only the viewer's data

## REMOVED Requirements

### Requirement: Connected Settings shows the viewer's account identifier

**Reason**: Assignment no longer depends on sending an account number to another person.
**Migration**: Give an administrator or group manager a character name instead. The old ID is not a search key.

## ADDED Requirements

### Requirement: The account page needs no ID exchange

The account page SHALL keep the pilot's access explanation and own groups without a control to copy, display or share an account number. It SHALL NOT substitute a character, corporation or alliance ID.

#### Scenario: Signed in through an alt
- **WHEN** a connected pilot opens the account page after signing in through an alt
- **THEN** the pilot sees their own account access and memberships with no identifier or copy control in text, semantics or keyboard navigation

#### Scenario: An explanation fails to load
- **WHEN** a viewer cannot load the current account's access explanation
- **THEN** the page does not fall back to an identifier, clipboard action or prior viewer's data
