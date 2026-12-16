## MODIFIED Requirements

### Requirement: Signed out, every address shows the sign-in page

An app connected to a server SHALL show only the sign-in page while no session is confirmed: on the web always, and in a desktop or phone app whenever a server address is configured. On desktop and phone, checking a saved sign-in and recovering from an inconclusive check SHALL be states of that page. The page SHALL have no rail, search, character chip or bottom bar. No area page SHALL be built behind it, and nothing else SHALL be reachable from it. The address SHALL stay as opened, including `/`, unknown paths, queries and fragments.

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

#### Scenario: A native app cannot confirm the saved sign-in
- **WHEN** a connected desktop or phone app opens a protected address and its initial viewer check or a retry is inconclusive
- **THEN** the check and retry states keep that address and expose neither the signed-in frame nor an area page
