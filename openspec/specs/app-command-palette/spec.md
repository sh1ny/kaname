# app-command-palette Specification

## Purpose
Lets a person reach any page they may open, and run the shell's commands, by typing into the top bar's search and command field or pressing Ctrl K.

## Requirements

### Requirement: The search field offers pages

The Pages group SHALL list matching canonical pages the current viewer may open, including Admin detail pages that are not in the sidebar. Aliases SHALL NOT appear as duplicate pages. Old access, server and game-data terms SHALL still find their applicable destinations. Selecting a page SHALL open it and close search only if the offer still applies.

#### Scenario: A page by name
- **WHEN** the person types `licen`
- **THEN** Licences is listed under Settings and choosing it opens Licences and closes search

#### Scenario: A page the person may not open
- **WHEN** access is unavailable, or a confirmed viewer manages no groups and has no Admin capabilities
- **THEN** Admin pages and Groups and access are not listed

#### Scenario: A delegated group manager
- **WHEN** a delegated manager searches for `access`, `management` or the old name `access management`
- **THEN** Groups and access appears once under Corp and opens the Corp page
- **AND** delegation does not list any Admin page

#### Scenario: A moved page matches the old wording
- **WHEN** a static-data administrator searches for `game data changes`, or a pilot searches for `server`
- **THEN** the report under Admin or Server connection under Settings, respectively, is listed without an old duplicate destination
- **AND** the report is absent without the static-data administration capability

#### Scenario: Capabilities change during a phone search navigation
- **WHEN** a result is highlighted or waiting for the phone search's browser history change and the viewer no longer has capability for that page
- **THEN** the stale choice does not navigate, open protected data or select a different row

#### Scenario: No page matches
- **WHEN** a query matches no page or command
- **THEN** no Pages or Commands group appears and game-data results work as before

#### Scenario: The account page is connected only
- **WHEN** a pilot uses the frame to find Account and characters
- **THEN** a connected pilot opens the same account page as the character menu and a standalone app does not list that connected destination

#### Scenario: An admin searches for access
- **WHEN** an access administrator searches for Groups and access, Corp or the former access management terms
- **THEN** the only group management result is the Corp page, without group names, people or a second Settings link

#### Scenario: The Corp result becomes stale
- **WHEN** the person loses group access before activating the highlighted result
- **THEN** the result disappears and activation cannot open the page or start a character search

### Requirement: The search field offers commands

The Commands group SHALL retain the existing applicable theme, server check, sign-in, sign-out, Add a character and renewal actions. Choosing one SHALL invoke its usual control and close search. Sign in on a standalone desktop SHALL open EVE on this computer; a standalone phone SHALL NOT list Sign in.

#### Scenario: The highlighted command changes underneath
- **WHEN** Sign in is highlighted and a sign-in elsewhere replaces it with Sign out before Enter
- **THEN** nothing runs until the person moves the highlight

#### Scenario: The session changes under a highlighted Sign out
- **WHEN** a replacement session arrives after Sign out was highlighted
- **THEN** Enter on the old offer does nothing and the new session stays signed in

#### Scenario: Switching the theme
- **WHEN** the person chooses Use dark theme
- **THEN** the theme changes and saves as it does from Appearance, and search closes

#### Scenario: Sign-in state decides the command
- **WHEN** a standalone desktop pilot searches for `sign` with no signed-in character
- **THEN** choosing the Sign in result opens the existing local EVE controls and does not start a sign-in automatically

#### Scenario: Sign in is unavailable on a standalone phone
- **WHEN** a phone with no server configured searches for `sign`
- **THEN** the command list does not offer Sign in

#### Scenario: A command that cannot run now
- **WHEN** no server is configured or its address is invalid and the person types `server`
- **THEN** Check the server again is not listed

#### Scenario: Sign out while an account change finishes
- **WHEN** a character is signed in and an account change still blocks sign-out
- **THEN** Sign out is not listed

#### Scenario: Character commands reuse the approval prompts
- **WHEN** a connected pilot invokes Add a character or an eligible renewal
- **THEN** the usual identity-only or targeted permission prompt opens without sending approval on the search press itself

#### Scenario: An outstanding attempt or a changed session
- **WHEN** another approval is waiting, a new credential replaces the session or the highlighted character ceases to need renewal
- **THEN** the unavailable action cannot run and the same Enter press cannot select another character
- **AND** after Cancel hides a web approval, search offers Sign out for the original session but no second approval until the first settles

### Requirement: Pages and commands match by words in any order

A page or command SHALL match when every case-insensitive query word starts a word in its name, area name or a synonym. List every match. Order by the position of the earliest matched word in the page or command name, then alphabetically. Matches only through an area or synonym SHALL follow matches through the name. A blank query SHALL show no Pages or Commands group.

#### Scenario: Words in any order
- **WHEN** the person types `theme light`
- **THEN** Use light theme is listed

#### Scenario: Name matches come first
- **WHEN** an access administrator types `server` and the query matches Server connection by name and Install health only by a synonym
- **THEN** Server connection is listed before Install health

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
