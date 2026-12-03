# Spec Delta

## MODIFIED Requirements

### Requirement: The top bar offers quick search
On windows wider than 760 logical pixels the top bar SHALL hold an inline search field with a result list below it. On windows 760 logical pixels wide or narrower it SHALL hold a search button that opens a full-width search with its results, closed by Escape or back. The field SHALL also list pages and commands above game-data results. Game-data results SHALL list each match's name and kind, with a type's group or a system's region, and the field and its results SHALL be reachable by keyboard and screen reader, with localised text.

#### Scenario: App update needed while holding a bundle
- **WHEN** the app holds build N's bundle and the stream announces a bundle format the app cannot read
- **THEN** the search shows that an app update is needed and still returns results from build N's bundle

#### Scenario: Keyboard search
- **WHEN** the user focuses the search field by keyboard and types `Rifter`
- **THEN** a result list shows `Rifter` with its group, and the arrow keys move through the results

#### Scenario: Arrow keys cross the groups
- **WHEN** the user types `se`, the list holds a page, a command and game-data matches, and the user presses the down arrow repeatedly
- **THEN** the highlight moves from the page to the command to the first game-data match, in the order shown

#### Scenario: Narrow window
- **WHEN** the window is 390 logical pixels wide and the user activates the search button and presses Escape
- **THEN** a full-width search opens with the field focused, and Escape closes it and returns focus to the button

#### Scenario: Empty query
- **WHEN** the search field is empty or holds only spaces
- **THEN** no result list is shown

#### Scenario: No game data yet
- **WHEN** the app holds no bundle and the user types `sett`
- **THEN** the list shows Settings under Pages and says why game data cannot be searched yet
