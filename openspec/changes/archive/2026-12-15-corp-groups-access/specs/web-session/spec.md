# Spec Delta

## MODIFIED Requirements

### Requirement: The sign-in page names where the address leads

The sign-in page SHALL have one "Sign in with EVE Online" button. It SHALL say "Sign in to open" followed by the public page name, Settings for bare `/settings`, Admin for a protected Admin address or Corp for a protected Corp address. For `/` or an unknown address it SHALL say only "Sign in to Kaname". Native apps SHALL name the target server and offer Change; web SHALL NOT offer Change.

#### Scenario: A known page
- **WHEN** the signed-out address is `/settings`
- **THEN** the page says "Sign in to open Settings"

#### Scenario: An unknown address
- **WHEN** the address is a path no area owns
- **THEN** the page says "Sign in to Kaname" and names no path

#### Scenario: A connected desktop app
- **WHEN** a desktop app configured for a server shows the sign-in page
- **THEN** the page names that server's address next to the button, with Change

#### Scenario: An old Settings link names the public destination
- **WHEN** the signed-out address is `/settings#server`
- **THEN** the page says "Sign in to open Server connection" and leaves the address untouched until sign-in finishes

#### Scenario: A protected Admin bookmark does not name its page during sign-in
- **WHEN** the signed-out address is a known Admin address or `/settings/static-data/report`
- **THEN** the page says "Sign in to open Admin" and keeps the original address through sign-in
- **AND** neither address builds the Admin page until the current viewer confirms the required capability

#### Scenario: An old or new Corp link
- **WHEN** a signed-out pilot follows `/settings/access`, `/corp/access` or a group detail link
- **THEN** the page says "Sign in to open Corp" without naming a page or group and retains the original address through sign-in
- **AND** signing in does not bypass the Corp access check

## REMOVED Requirements

### Requirement: An account without access sees why

**Reason**: A pilot without access no longer has to copy an identifier to get an assignment.
**Migration**: Give the signing character's name to an admin and check the existing session for newly granted access.

## ADDED Requirements

### Requirement: A signed-in pilot without access can check again

A signed-in account with member state none and no capability SHALL see, in place of the frame, a page saying they are signed in but have no access yet and should ask their Kaname admin, with Check again, Sign out and, on a desktop holding a reservation, Return. The callback page SHALL say the same when the server knows the account's standing, and otherwise only "Signed in as" the character. This page SHALL only change what is shown; every call SHALL still be authorized on its own.

#### Scenario: No access

- **WHEN** an account with member state none and no capability signs in
- **THEN** the callback page and the no-access page say to ask their Kaname admin, the app names the signing character, offers Check again and Sign out, and exposes neither Copy account ID nor an area

#### Scenario: Access is granted later

- **WHEN** the same account gains a capability through a group and the pilot reloads
- **THEN** the frame is shown at the address

#### Scenario: A desktop with a reservation has no access

- **WHEN** a desktop app holds a reservation for the signed-in character and the account has no access
- **THEN** the no-access page offers Return, and Return releases the reservation through the server's usual checks

#### Scenario: Check again on an existing session
- **WHEN** the server confirms newly gained access after a connected pilot presses Check again
- **THEN** the original destination opens subject to its own rights, or the start page opens when none was requested, without another EVE sign-in
- **AND** an ended session returns to sign-in instead

#### Scenario: The viewer still has no access
- **WHEN** a check confirms that the current viewer still lacks access
- **THEN** the app announces that result with the device-local time of the check and keeps focus on Check again
- **AND** the next press clears that result while waiting and leaves Sign out and any eligible Return action available

#### Scenario: A check fails or times out
- **WHEN** the server cannot answer within ten seconds or the check fails
- **THEN** the app keeps the previous no-access page, states that current access is unknown and permits another check without exposing any protected screen

#### Scenario: An earlier check arrives late
- **WHEN** an earlier answer arrives after a newer check, sign-out, server change or session replacement
- **THEN** it cannot open an area, erase the new session or replace the current result
