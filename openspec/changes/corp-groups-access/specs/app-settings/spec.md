# Spec Delta

## MODIFIED Requirements

### Requirement: Settings has Appearance, Server and About sections

Settings SHALL open Appearance and give Appearance, Keyboard, Server connection, About and the pilot's EVE request history separate pages. It SHALL open the existing Account and characters page for connected pilots. It SHALL NOT list unshipped pages or install upkeep. Settings SHALL NOT list Corp or Groups and access, even for an administrator.

#### Scenario: Open Settings
- **WHEN** a signed-in pilot opens Settings
- **THEN** Appearance opens with the three existing theme choices and navigation reaches Keyboard, Server connection, About, own EVE requests and the existing Account and characters page
- **AND** there is no duplicate account roster, no install health or server build controls, and no placeholder for Privacy and sharing, Notifications or other unshipped sections

#### Scenario: Narrow window
- **WHEN** Settings opens at 390 pixels wide
- **THEN** its pages fit without horizontal scrolling and the phone drawer can open each available destination
- **AND** selecting a page closes the drawer and exposes the new page to keyboard and screen-reader navigation

#### Scenario: The phone drawer is opened and dismissed
- **WHEN** a pilot opens the Settings pages drawer and closes it without selecting a page
- **THEN** focus moves to the current page entry when the drawer opens, then back to the control that opened it

#### Scenario: The access list cannot be checked
- **WHEN** a connected pilot opens Settings while a capability check fails or later succeeds
- **THEN** personal pages remain usable without a Corp section, group link, access-check notice or change of focus

#### Scenario: The device cannot save the theme
- **WHEN** a pilot changes theme and the device cannot store that choice
- **THEN** the chosen theme stays applied for this run, and the page reports that it was not saved
- **AND** a later successful save clears the failure

#### Scenario: No server configured
- **WHEN** an app without a configured server opens Settings
- **THEN** Appearance, Keyboard, Server connection and About remain usable, without connected account data or own EVE request history
- **AND** existing local EVE controls stay reachable when the platform supports them

#### Scenario: Keyboard help contains only working shortcuts
- **WHEN** a pilot opens Keyboard on macOS or on another platform
- **THEN** it lists search as Cmd K on macOS and Ctrl K elsewhere and describes Escape only where it closes a control
- **AND** it does not advertise an unimplemented shortcut for opening help or jumping to an area
