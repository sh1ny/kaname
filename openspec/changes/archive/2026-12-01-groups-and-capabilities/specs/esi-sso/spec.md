## MODIFIED Requirements

### Requirement: Connected authority follows the signing character

The server SHALL derive ESI grants, opt-ins and holder authority from the session's own verified signing character. A link or main change SHALL NOT grant ESI authority held by another character on the same account. Serverpod authentication SHALL NOT grant the former administrator scope. Module capabilities follow the live account rules in `groups-and-capabilities`.

#### Scenario: The opted-in alt keeps its own policy

- **WHEN** an alt with an applicable opt-in joins an account and signs in through that alt
- **THEN** the alt retains that opt-in and its existing holder rules, and the account's other characters do not receive the alt's opt-in

#### Scenario: An unlisted alt signs in to an account with an allowlisted main

- **WHEN** a character outside the bootstrap list signs in to an account whose main already established the first administrator
- **THEN** neither linked sign-in has a Serverpod administrator scope, and both can use the account's module capabilities while their signing sessions remain live
- **AND** the alt's ESI scope and holder checks still use the character that signed in
