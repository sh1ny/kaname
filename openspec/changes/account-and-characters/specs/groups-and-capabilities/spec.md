## ADDED Requirements

### Requirement: Show the pilot's own active group memberships

The account page SHALL show a bounded summary of the signed-in pilot's active member assignments. It SHALL NOT present delegated management as membership or expose another account's assignments. A viewer change or loss of confirmed access SHALL fence earlier results.

#### Scenario: An account belongs to and manages different groups

- **WHEN** a pilot belongs to two active groups, manages another and formerly belonged to an archived group
- **THEN** only the two active memberships can be listed, without other members' names or IDs

#### Scenario: Ten active memberships

- **WHEN** a pilot has ten active membership assignments
- **THEN** the summary sends and displays six group names in name order and the number four for the remainder, with no control to expand the list

#### Scenario: Membership changes during a refresh

- **WHEN** a newer refresh no longer includes a group and the earlier answer arrives last
- **THEN** the old group does not reappear, and any shortened summary distinguishes omitted memberships from no memberships

### Requirement: Assignment review hides the pilot's ID

Member, manager and administrator lists SHALL hide account IDs in rows, inputs, feedback and accessible names. Only the viewer's own row may identify its pilot by name. Find in this list SHALL match an exact pasted ID among loaded assignments of the authorized kind and group, never test account existence elsewhere. Adding by exact ID and permission checks SHALL remain unchanged.

#### Scenario: A match appears after another page

- **WHEN** an authorized manager pastes an ID absent from the first page, chooses Find, loads another page containing it and chooses Find again
- **THEN** the first answer refers only to the loaded list, the second moves the single matching row first and announces a match without exposing any digits
- **AND** changing the field, group, assignment kind or viewer invalidates the match and any pending selection

#### Scenario: Hidden input throughout the operation

- **WHEN** an admin types or pastes an account ID, corrects invalid input and adds the account
- **THEN** neither partial input nor a last digit appears or is spoken, the server receives the exact valid ID, and the refresh exposes no identifier

#### Scenario: Matched and unidentified removal

- **WHEN** an authorized pilot requests removal with and without a current match for that exact row
- **THEN** both confirmations focus Cancel, only the matching one asserts a match, and the other warns that correcting a mistake needs the pilot's ID before allowing explicit removal anyway
- **AND** cancellation performs no change, and reordering or a late reply cannot retarget the confirmation

#### Scenario: The exact assignment is removed or refused

- **WHEN** the administrator confirms removal of a selected assignment
- **THEN** the app submits once, on success announces removal and focuses the next row or list heading, and on last-administrator refusal keeps the row and announces the reason
- **AND** an unconfirmed outcome follows existing review rules without exposing the ID, and losing management access clears the list and input
