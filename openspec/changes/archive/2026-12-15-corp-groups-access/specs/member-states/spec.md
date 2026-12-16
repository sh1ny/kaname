# Spec Delta

## MODIFIED Requirements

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
