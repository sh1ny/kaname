## MODIFIED Requirements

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
