# member-states Specification

## Purpose

Let the install administrator turn a character's observed EVE affiliation into a member state. Derive the account's state from the characters currently linked to it.

## Requirements

### Requirement: Install member-state rules

The server SHALL read optional `KANAME_MEMBER_STATE_RULES` at startup. It SHALL accept comma-separated `tree=<state>`, `corporation:<id>=<state>` and `alliance:<id>=<state>` entries, with positive decimal IDs and states `member`, `guest` and `none`. Unset or empty means no rules. It SHALL refuse startup for malformed values, duplicate selectors or values over 16 KiB.

#### Scenario: Restart with different rules
- **GIVEN** a character has a saved affiliation observation
- **WHEN** the administrator changes the rules and restarts the server
- **THEN** the next state read uses the new rules and the saved observation without waiting for another ESI call

#### Scenario: Upgrade without rules
- **WHEN** an existing install starts without member-state rules
- **THEN** the server starts and accounts have no member state
- **AND** eligible affiliation refresh and existing sign-in continue to work
- **AND** the rules do not change ESI authority, and without state capability grants they do not change static-data administration

#### Scenario: Invalid rule configuration
- **WHEN** the setting contains an invalid selector, invalid ID or state, a duplicate selector, or more than 16 KiB
- **THEN** the server refuses to listen and the startup error names the setting without echoing its value

### Requirement: Character state follows affiliation rules

The server SHALL match an exact corporation rule before an exact alliance rule, then an optional in-tree rule. An unmatched character SHALL have state `none`. Only a character inside the declared tree SHALL have state `member`. An outside character SHALL have state `guest` only through an explicit match.

#### Scenario: A rule covers each kind of organisation tree
- **WHEN** the in-tree rule assigns `member`
- **THEN** the character is a member if its corporation matches a corporation tree, its alliance matches an alliance tree, or its alliance belongs to a coalition tree, respectively

#### Scenario: Exact rules override broader rules
- **GIVEN** an in-tree character matches a corporation rule for `none` and an alliance rule for `guest`, and the in-tree rule assigns `member`
- **WHEN** the server derives state
- **THEN** the character has state `none`
- **AND** after the corporation rule is removed and the server restarts, the same observation gives state `guest`

#### Scenario: An outside character signs in
- **WHEN** an outside character has a saved affiliation observation and no rule matches it
- **THEN** the character can sign in and has state `none`

#### Scenario: A rule covers an outside guest
- **WHEN** the highest-priority matching rule assigns `guest` to a character outside the tree
- **THEN** the character has state `guest`

#### Scenario: An outside member rule wins
- **GIVEN** an outside character matches a corporation rule for `member` and an alliance rule for `guest`
- **WHEN** the server derives its state
- **THEN** the character has state `none` and does not fall through to `guest`

#### Scenario: An exact guest rule applies without a configured tree
- **WHEN** a character's observed affiliation matches an exact rule for `guest` on an install with no declared tree
- **THEN** the character has state `guest`, while in-tree rules do not apply

#### Scenario: No valid affiliation observation yet
- **WHEN** a linked character has no saved affiliation observation
- **THEN** it contributes `none` even when the install has state rules

#### Scenario: The next lookup fails or omits the character
- **GIVEN** the character has a saved affiliation observation
- **WHEN** its next lookup fails or omits it
- **THEN** the next state read still uses the last valid observation

#### Scenario: A member leaves the tree
- **GIVEN** the character is a member based on an in-tree observation
- **WHEN** a later successful affiliation lookup commits an observation that puts the character outside the tree
- **THEN** the next state read no longer classifies the character as a member

### Requirement: Account state follows all its linked characters

The server SHALL use the highest state of all currently linked, unblocked characters, ordered `member`, `guest`, `none`. The result SHALL be independent of the main, the signing character and roster pagination. An account without an eligible contributor SHALL have state `none`.

#### Scenario: A qualifying alt appears on a different page
- **GIVEN** the main and signing character have state `none`, a linked alt has state `guest`, and another linked alt on a later page has state `member`
- **WHEN** the server reads the account state or the member changes main
- **THEN** the account reports `member` on every page and from every linked sign-in that can read it

#### Scenario: The last member alt is no longer eligible
- **GIVEN** the account has a linked guest and one linked member
- **WHEN** the member is unlinked, transfers to a new owner, becomes blocked, or is no longer classified as a member after a successful affiliation refresh
- **THEN** a new read of the old account reports `guest`, while the ineligible member no longer contributes to it

#### Scenario: A transferred character signs in for its new owner
- **WHEN** a transferred character with a saved public affiliation signs in to its fresh account
- **THEN** that account's state can use the saved observation without another lookup, and the character does not contribute to the old account

#### Scenario: No eligible contributors remain
- **WHEN** an account has only blocked characters or no linked characters after transfer
- **THEN** it has state `none`

### Requirement: The pilot can see why their account has access

Your access SHALL explain the current account state using a bounded summary of actual contributors across the entire account. Show each character's own state using the same membership rules. Use the organisation name when known and distinguish a coalition, no configuration and unknown data. Never claim that every right follows from a membership rank.

#### Scenario: Main and signer do not supply the account's rank

- **WHEN** only an alt off the loaded page supplies member status and other characters supply guest or none
- **THEN** the account explanation names the actual source and neither role is credited with membership just for being main or signer
- **AND** a blocked contributor cannot supply a rank even with a matching affiliation

#### Scenario: Removing the last contributor of a rank

- **WHEN** a pilot opens removal for the last member with a guest remaining, the last guest with none remaining, or one of several members
- **THEN** before the permission choice the first two show their respective loss of rank and the third has no such warning
- **AND** a later change to that consequence requires a fresh confirmation, not a claim that unrelated group rights end

#### Scenario: Bounded explanation and older removal check

- **WHEN** twelve characters in four corporations give the highest rank
- **THEN** the server names three contributors at most, main first when eligible then by name, and reports nine others and the corporation count without the other names in the summary
- **AND** a shared corporation can be named once, and an older server without the consequence check receives no invented warning

#### Scenario: Missing access explanation

- **WHEN** the server cannot provide reasons
- **THEN** retry remains available without a copy action, missing ranks do not become labels and successful retry returns focus to Your access

#### Scenario: An explicit guest without an organisation

- **WHEN** the server has no organisation tree but an explicit rule grants guest status
- **THEN** the card and explanation reflect that grant and do not claim that guests cannot exist

#### Scenario: Coalition, unavailable name or no contributor

- **WHEN** the organisation is a coalition without a display name, an organisation name cannot be looked up, or a pilot has only group access
- **THEN** the view respectively distinguishes the coalition from a corporation, avoids substituting an ID, or explains nonmembership without denying existing access
- **AND** a shortened list of contributors is not presented as exhaustive
