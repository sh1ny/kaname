# app-settings Specification

## Purpose
Defines the app's Settings screen: the user's theme choice and how it is kept across restarts, the server section's place in it, and the About section with the app's licence page.

## Requirements

### Requirement: Settings has Appearance, Server and About sections

Settings SHALL open Appearance and give Appearance, Keyboard, Server connection, About and the pilot's EVE request history separate pages. It SHALL open the existing Account and characters page for connected pilots. It SHALL NOT list unshipped pages or install upkeep. Existing access management stays available under Settings until it moves to Corp.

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
- **WHEN** a connected Settings access check fails after the initial loading state
- **THEN** Settings does not list Groups and access and offers Check again without hiding personal pages
- **AND** a later confirmation removes the note and restores focus to the current page entry without sending the pilot elsewhere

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

### Requirement: The user chooses System, Dark or Light
The Appearance section SHALL offer exactly three theme choices: System, Dark and Light. System SHALL follow the operating system's light or dark setting. Dark and Light SHALL show the Ember dark or light theme whatever the operating system's setting. A change SHALL take effect on the next frame, with no animated blend of surfaces.

#### Scenario: Choose Light on a dark system
- **WHEN** the operating system is set to dark and the user chooses Light
- **THEN** the app shows the Ember light canvas on the next frame

#### Scenario: System follows a later OS change
- **WHEN** the choice is System and the operating system switches from dark to light while the app runs
- **THEN** the app shows the Ember light canvas on the next frame

### Requirement: The theme choice survives a restart
The app SHALL keep the user's theme choice on the device and SHALL apply it from the first frame of the next start. With no stored choice, or with a stored value it does not recognise, the app SHALL use System and SHALL NOT fail to start.

#### Scenario: Restart after choosing Dark
- **WHEN** the user chooses Dark, closes the app and starts it again on a light system
- **THEN** the first frame shows the Ember dark canvas and Settings shows Dark selected

#### Scenario: Unreadable stored value
- **WHEN** the device's stored theme value is missing, empty or not one of the three choices
- **THEN** the app starts with System selected and shows no error

#### Scenario: Storage fails to save
- **WHEN** saving the choice fails
- **THEN** the chosen theme still applies for the running session, and the app shows a non-blocking message that the choice was not saved

### Requirement: About shows the version and the licence page

About SHALL show the app version, a one-line summary of the game-data bundle used by this device, and a link to the app's licence page, which lists the app's packages and bundled fonts with their licence text.

#### Scenario: Open licences
- **WHEN** the user opens licences from About
- **THEN** the page lists Geist and Literata with their licence text

#### Scenario: Back from licences
- **WHEN** the user opened Licences from About and presses the browser's Back button or its in-app back control
- **THEN** About is shown, and the theme choice is unchanged

#### Scenario: No bundle yet
- **WHEN** the device has no bundle in use, even if the server advertises a build
- **THEN** About does not claim that the advertised build is in use

### Requirement: Local EVE controls have one desktop page

The desktop app SHALL give its local EVE controls one personal Settings page, connected or standalone. The connected character details registration action SHALL open that page and focus the registration field. Web and phone SHALL omit it from navigation and search and explain that it needs the desktop app on a direct visit.

#### Scenario: A connected desktop pilot needs local registration
- **WHEN** a pilot uses the registration action from their connected character details
- **THEN** the app opens the local EVE page and focuses registration there, without reopening the roster or acting on a different character

#### Scenario: A standalone desktop pilot opens their old account bookmark
- **WHEN** the pilot opens `/settings#account` on a desktop without a server
- **THEN** the same local EVE page opens with the existing standalone controls

#### Scenario: A phone or web pilot opens the desktop address
- **WHEN** a pilot on phone or web opens the desktop-only Settings address after any sign-in gate
- **THEN** the page explains that the controls need the desktop app and renders no local EVE controls
- **AND** no sidebar, drawer or palette entry offers the desktop page

#### Scenario: An approval or a solo skills read is pending
- **WHEN** a desktop pilot has an open EVE approval or an in-progress solo skills read
- **THEN** the page disables competing actions and offers Cancel only for the browser approval

### Requirement: Desktop registration reports why a save did not settle

The desktop app SHALL distinguish invalid client ID text, an existing local character preventing replacement, and an unconfirmed storage failure. It SHALL retain the typed text on refusal and not show a new saved value without storage evidence. A registration handoff from character details SHALL return to the account page only on the pilot's request.

#### Scenario: An invalid or in-use client ID
- **WHEN** a desktop pilot enters an invalid value or tries to replace a registration still in use
- **THEN** the app gives the relevant reason, keeps the typed value selected and starts neither a save nor an EVE request

#### Scenario: Storage cannot confirm the save
- **WHEN** the local write fails or cannot confirm its result
- **THEN** the app reports that the save could not be confirmed, retains the typed value, and does not claim either value is saved until a fresh read confirms it

#### Scenario: The registration handoff succeeds
- **WHEN** the pilot arrives from character details and saves the registration successfully
- **THEN** the app confirms storage and offers a return to Account and characters without opening a character or starting a move

### Requirement: Settings presents times in device-local time

Settings SHALL convert displayed absolute times to the device's time zone. Admin SHALL use the same local-time presentation for displayed checks, build actions and EVE reports. The request contract and the EVE release window SHALL NOT change with the viewer's time zone.

#### Scenario: A server time crosses a local date boundary
- **WHEN** the device's time zone puts a displayed request or download time on another calendar day than the server's UTC timestamp
- **THEN** the page shows the time and date in the device's zone without changing which record or released window it represents

#### Scenario: No confirmed time
- **WHEN** no check or download time is known
- **THEN** the app shows no invented time
