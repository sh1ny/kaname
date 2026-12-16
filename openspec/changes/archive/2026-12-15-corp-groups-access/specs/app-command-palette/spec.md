# Spec Delta

## MODIFIED Requirements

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
