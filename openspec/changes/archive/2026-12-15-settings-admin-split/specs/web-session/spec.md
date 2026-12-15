# Sign-in destinations

## MODIFIED Requirements

### Requirement: Signed out, every address shows the sign-in page

An app connected to a server SHALL show only the sign-in page while no session is confirmed: on the web always, and in a desktop or phone app whenever a server address is configured. The page SHALL have no rail, search, character chip or bottom bar. No area page SHALL be built behind it, and nothing else SHALL be reachable from it. The address SHALL stay as opened, including `/`, unknown paths, queries and fragments.

#### Scenario: A deep link opened signed out
- **WHEN** the web app opens the Settings path with no session cookie
- **THEN** the sign-in page appears, the address stays the Settings path, and there is no rail, search, chip, bottom bar or area page

#### Scenario: The root address opened signed out
- **WHEN** the web app opens `/` with no session cookie
- **THEN** the address stays `/` and the page says "Sign in to Kaname"

#### Scenario: An unknown address opened signed out
- **WHEN** the web app opens a path no area owns with no session cookie
- **THEN** the address stays at that path on the sign-in page; after sign-in the app shows not-found

#### Scenario: The session ends while a page is open
- **WHEN** a signed-in pilot is on a page and the viewer check confirms the session is no longer valid
- **THEN** the sign-in page replaces the frame and the address stays where it was

#### Scenario: A desktop or phone app with no server
- **WHEN** a desktop or phone app has no configured server
- **THEN** it shows the frame; a signed-out desktop offers Sign in through EVE on this computer in Settings, and a phone shows a non-interactive Standalone label in the chip position

### Requirement: The sign-in page names where the address leads

The sign-in page SHALL have one "Sign in with EVE Online" button. It SHALL say "Sign in to open" followed by the public page name, Settings for bare `/settings`, or Admin for a protected Admin address. For `/` or an unknown address it SHALL say only "Sign in to Kaname". Native apps SHALL name the target server and offer Change; web SHALL NOT offer Change.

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
