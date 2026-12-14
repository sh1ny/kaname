# app-command-palette Specification

## Purpose
Lets a person reach any page they may open, and run the shell's commands, by typing into the top bar's search and command field or pressing Ctrl K.

## Requirements

### Requirement: The search field offers pages
The top bar's search field SHALL offer, as a Pages group above game-data results, every page of every visible area that matches the query: today the Settings page, the connected Account and characters page, the licences page, the game-data change report and, when the person's confirmed access says they manage groups (as the Settings link to it requires), access management. Choosing a page SHALL open it and close the search.

#### Scenario: A page by name
- **WHEN** the person types `licen`
- **THEN** the Pages group lists Licences with its area, Settings, and choosing it opens the licences page and closes the search

#### Scenario: A page the person may not open
- **WHEN** the person's access is not confirmed, or is confirmed and says they manage no groups, and they type `access`
- **THEN** no access management page is listed

#### Scenario: A delegated group manager
- **WHEN** the person's confirmed access says they manage a group they were delegated, and they type `access`
- **THEN** access management is listed, as the Settings link to it is shown

#### Scenario: No page matches
- **WHEN** the query matches no page and no command
- **THEN** no Pages or Commands group is shown, and game-data results show as before

#### Scenario: The account page is connected only

- **WHEN** a signed-in pilot with the frame searches for Account and characters
- **THEN** the destination opens the same page as the character menu and closes search
- **AND** a desktop without a server has no connected account destination

### Requirement: The search field offers commands

Between Pages and game-data results the Commands group SHALL offer only applicable actions: dark, light and system theme, server check for a valid address, Sign in when signed out, Sign out when signed in and idle (including after Cancel hides a pending web approval), Add a character for a connected account and renewal for eligible rejected grants. Choosing one SHALL close search and start the same action as its normal control. Sign in opens the account section.

#### Scenario: The highlighted command changes underneath
- **WHEN** Sign in is highlighted and a sign-in finishes elsewhere, so Sign out takes its place in the list, and the person presses Enter
- **THEN** nothing runs and nothing is highlighted until the person moves the highlight

#### Scenario: The session changes under a highlighted Sign out
- **WHEN** Sign out is highlighted for one signed-in character and a new sign-in replaces that session with another character's, and the person presses Enter
- **THEN** nothing runs, the new character stays signed in, and nothing is highlighted until the person moves the highlight

#### Scenario: Switching the theme
- **WHEN** the person types `dark` and chooses Use dark theme
- **THEN** the app switches to the dark theme, the choice is saved as the Appearance section's choice is, and the search closes

#### Scenario: Sign-in state decides the command
- **WHEN** no character is signed in and the person types `sign`
- **THEN** Sign in is listed and Sign out is not; choosing Sign in opens the account section of Settings

#### Scenario: A command that cannot run now
- **WHEN** no server address is configured, or the address is invalid, and the person types `server`
- **THEN** Check the server again is not listed

#### Scenario: Sign out while an account change finishes
- **WHEN** a character is signed in, an account change is still finishing, and the person types `sign`
- **THEN** Sign out is not listed

#### Scenario: Character commands reuse the approval prompts

- **WHEN** a connected pilot invokes Add a character or chooses to sign a character in again from search
- **THEN** the app opens the same identity-only link prompt or the targeted permission prompt as the menu and does not send an approval on the search press

#### Scenario: An outstanding attempt or a changed session

- **WHEN** another approval is waiting, a new credential replaces the session or the highlighted character ceases to need renewal
- **THEN** the unavailable action cannot run and the same Enter press cannot select another character
- **AND** after Cancel hides a web approval, search offers Sign out for the original session but no second approval until the first settles

### Requirement: Pages and commands match by words in any order
A page or command SHALL match when every word of the query, compared without regard to case, starts a word of its name, its area's name or one of its listed synonyms. Every match SHALL be listed. Matches SHALL be ordered by the position, in their own name, of the earliest word that a query word starts (a match only through its area or a synonym comes after every match through its name), then alphabetically. A blank query SHALL show no Pages or Commands group.

#### Scenario: Words in any order
- **WHEN** the person types `theme light`
- **THEN** Use light theme is listed

#### Scenario: Name matches come first
- **WHEN** the person types `set` and both the Settings page and a page under Settings whose own name has no word starting with `set` match
- **THEN** the Settings page is listed before the page that matched only through its area

#### Scenario: A word that starts no word
- **WHEN** the person types `heme`
- **THEN** no theme command is listed

### Requirement: Ctrl K opens the search field
Ctrl K, or Cmd K on macOS, SHALL focus the search field from anywhere in the frame on windows wider than 760 logical pixels, and SHALL open the full-width search on windows 760 logical pixels wide or narrower. While a dialog or menu above the frame is open, the shortcut SHALL do nothing.

#### Scenario: Wide window
- **WHEN** focus is on a Settings control on a 1440-pixel window and the person presses Ctrl K
- **THEN** the search field takes focus

#### Scenario: Narrow window
- **WHEN** the window is 390 pixels wide and the person presses Ctrl K on a hardware keyboard
- **THEN** the full-width search opens with its field focused, as the search button does

#### Scenario: A dialog is open
- **WHEN** a dialog is open over the frame and the person presses Ctrl K
- **THEN** focus stays in the dialog and the search does not open

#### Scenario: A menu is open
- **WHEN** the character chip's menu is open and the person presses Ctrl K
- **THEN** focus stays in the menu and the search does not open
