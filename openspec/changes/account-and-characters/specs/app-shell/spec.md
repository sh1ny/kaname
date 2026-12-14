## MODIFIED Requirements

### Requirement: The character chip is on every screen
The top bar SHALL end with the character chip at every width, except while a narrow window's full-width search is open; the chip SHALL return when it closes. Signed in, it SHALL show the confirmed main's initials and name, and its menu SHALL offer Settings and Sign out. In a desktop or phone app with no server, signed out, it SHALL read "Sign in" and open the account section of Settings. The chip SHALL never be placed behind the bottom bar's More item.

#### Scenario: Signed in
- **WHEN** the main named Aster Vey is signed in and the person opens the chip
- **THEN** the chip shows "AV" and "Aster Vey", and its menu lists Settings and Sign out

#### Scenario: Sign out while an account change finishes
- **WHEN** an account change is still finishing and the person opens the chip
- **THEN** Sign out is shown disabled, with a line saying an account change is finishing

#### Scenario: The session changes with the menu open
- **WHEN** the chip's menu is open for one session and a new sign-in replaces that session with another, even for the same character
- **THEN** the menu closes and focus is on the chip before anything else happens, the chip shows only the new session's confirmed main or a neutral signed-in label, and a Sign out activation that was offered for the old session does nothing, so the new session stays signed in

#### Scenario: Signing out from the chip
- **WHEN** the person chooses Sign out in the chip's menu of a server-connected app
- **THEN** the session ends as the account section's sign-out does, the app checks the viewer, and the sign-in page replaces the frame unless another tab's session is now the browser's, which is then shown

#### Scenario: The phone search is open
- **WHEN** the window is 390 pixels wide and the person opens the search, then closes it with Escape
- **THEN** the chip is not shown while the search is open, and is shown again once it closes

#### Scenario: Signed out
- **WHEN** a desktop app has no server configured, no character is signed in, and the person activates the chip
- **THEN** the Settings page opens at its account section

#### Scenario: A name too long for the bar
- **WHEN** the main's name is wider than the chip's room on a 390-pixel window
- **THEN** the name is cut with an ellipsis, the chip keeps its initials, and the full name is the chip's semantic label

### Requirement: The frame shows no account, corporation or alliance ID
No part of the frame (rail, bottom bar, top bar, breadcrumbs, chip and its menu, status bar and the search's pages and commands) SHALL show a Kaname account ID, an EVE character ID, a corporation ID or an alliance ID. People SHALL appear by character name.

#### Scenario: Signed in with a known account
- **WHEN** a character is signed in whose session carries a character ID and an account ID
- **THEN** no text in the frame contains either ID

#### Scenario: A character with no name
- **WHEN** the connected main is unknown or has no usable name
- **THEN** the chip shows the words "Signed in" with no initials and no ID

## ADDED Requirements

### Requirement: The character menu follows the live account

The connected menu SHALL offer up to six characters in account order, All characters when there are more, Add a character, Account and characters, Settings and sign-out for this browser or app only. It SHALL open details for a normal row and that character's renewal for a rejected grant. Keep account, server and character IDs out of addresses and labels.

#### Scenario: An alt opens the menu

- **WHEN** a signed-in alt opens the chip on a phone or wide window with seven linked characters
- **THEN** the main comes first, six characters appear with available roles and corporation names and All characters opens the full account page
- **AND** focus begins on the first character, arrows move, Enter activates and Escape closes the menu and focuses the chip

#### Scenario: A link or permission is waiting

- **WHEN** the menu opens while the EVE approval is visible
- **THEN** Add and Sign out are disabled with reasons, and no second approval starts
- **WHEN** the pilot presses Cancel on a web link or permission request
- **THEN** Sign out is available immediately in the menu, search and This session, but Add and competing permission changes stay disabled with a warning that approval can still finish for up to five minutes
- **AND** if the pilot signs out before EVE answers, the server refuses the late write and the replacement session sees no outcome

#### Scenario: Loading or unavailable characters

- **WHEN** the menu opens before the roster arrives or after a failed read
- **THEN** it shows loading or retry in the character area without losing the rest of the menu or borrowing another session's main

#### Scenario: Two sessions load the same account together

- **WHEN** two sessions of the same account load together and the first roster read for one reports busy
- **THEN** that chip stays neutral and retries automatically, showing the main when admitted without a button press
- **AND** a viewer change cancels waiting attempts, a third busy result offers manual retry and confirming the same session on focus does not reload or discard any page

### Requirement: Account navigation keeps the current session boundary

The connected Account and characters page SHALL be reachable from the chip, search and the account section of Settings. It SHALL support a direct address, keyboard use and the same accessible reading order at every width. Settings SHALL preserve the existing account fragment and unrelated controls, with a single link instead of the roster, identifier and session list.

#### Scenario: Open a character from outside Settings

- **WHEN** the pilot chooses an ordinary character in the menu
- **THEN** the app opens its details on the account page and restores focus on close without putting identifying data in the address

#### Scenario: The old section and the devices address

- **WHEN** the pilot opens `/settings#account` and follows its link while the roster is unavailable
- **THEN** the link still opens the account page and Back returns focus to that row
- **AND** `/settings/account#devices` opens at the devices list except when the existing one-time refusal focus rule applies

#### Scenario: Opening an account address without a viewer

- **WHEN** someone opens the address signed out or the viewer is replaced during navigation
- **THEN** the session gate applies before any account display and no stale selection is opened for a later viewer

### Requirement: Renewal is visible without interrupting the pilot

The chip SHALL indicate a confirmed need to sign in again visually and in its accessible name. The menu and cards SHALL name the affected characters. At widths with a status bar, show a separate actionable character count without obscuring existing server and game-data problems. Count server rejections across the account and verified local rejections on loaded rows. Never start approval automatically.

#### Scenario: A single renewal from any page

- **WHEN** one linked character needs renewal and the pilot selects its warning in the menu or status bar
- **THEN** the approval prompt names that character and Skills without opening another character's details or ending the pilot's session

#### Scenario: More than one affected character

- **WHEN** several linked characters need renewal and the pilot chooses the count
- **THEN** the list identifies up to six affected loaded characters by name and available corporation, without invented dates, offers All characters for overflow and closes on selection
- **AND** a confirmed renewal updates the count without reopening the list, including while a separate server or game-data problem remains

#### Scenario: Known count while more pages remain

- **WHEN** there are unloaded cards and at least one known rejection, including a local one outside the six menu places
- **THEN** the chip, status bar where present and spoken count use “At least” on every device, and a loaded local rejection is eligible for the picker without moving its menu row
- **AND** loading the final page removes the qualifier, a number change is announced politely without moving focus and zero known rejections shows no reassurance or warning

#### Scenario: Phone or stale activation

- **WHEN** the status bar is absent, or a credential or grant changes while a warning is selected
- **THEN** the phone still offers current warnings through the chip, menu and cards and a stale action cannot open approval for another session or grant
