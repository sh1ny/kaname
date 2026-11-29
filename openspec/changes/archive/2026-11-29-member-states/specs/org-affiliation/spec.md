## MODIFIED Requirements

### Requirement: Last valid affiliation observation

The server-only model and migration SHALL enforce one public ESI affiliation observation per identity in PostgreSQL with a unique, cascading foreign key. Store corporation ID, optional alliance ID, observation time, and lookup order. No row means unknown; a null alliance means none. The greater order allocated before submission wins among valid results. Delivery SHALL use the viewer's privacy scope under ADR 0006 and SHALL be limited to the existing authenticated roster for the viewer's own account.

#### Scenario: Character moves and leaves its alliance
- **GIVEN** a stored observation has a corporation and an alliance
- **WHEN** ESI reports a different corporation and no alliance for the character
- **THEN** a server reader gets the new corporation, a null alliance, and the new observation time

#### Scenario: Reply omits a character
- **WHEN** a valid response covers only some IDs in the request
- **THEN** the job saves the returned observations, leaves omitted characters unchanged, and logs the omission count without character IDs

#### Scenario: Invalid or failed response
- **WHEN** a response cannot be decoded, has duplicate or unrequested IDs or an invalid ID, or the request fails
- **THEN** the job writes no observations for the batch and does not immediately retry it

#### Scenario: Lookup results finish out of order
- **WHEN** two lookups have allocated different orders and the valid result with the smaller order finishes after the valid result with the greater order
- **THEN** server readers get the observation from the lookup with the greater order

#### Scenario: The later lookup fails
- **WHEN** a later-started lookup fails and the earlier lookup returns a valid result
- **THEN** the failed attempt does not prevent the earlier result from being saved

#### Scenario: No observation yet
- **WHEN** a registered character has never had a valid affiliation result
- **THEN** the server reports unknown, not a known character with no alliance

#### Scenario: An identity is removed
- **WHEN** an identity that has an affiliation observation is deleted
- **THEN** the database removes its observation and a server reader reports unknown

#### Scenario: Only a live viewer can read their own account's affiliations
- **WHEN** a connected member, including an install admin, requests a roster page with a live session and a cursor obtained from another account
- **THEN** the page contains observations only for characters linked to that session's account, including its main and signing character, and only that account's derived state
- **AND** a revoked session receives no affiliation or account state on a subsequent request
