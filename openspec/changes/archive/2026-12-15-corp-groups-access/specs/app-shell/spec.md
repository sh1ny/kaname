# Spec Delta

## MODIFIED Requirements

### Requirement: Areas show only once a module ships and the person may use them

The shell SHALL show built-in and declared areas in order, Admin and Settings at the foot, only while their visibility conditions hold. Corp needs access administration or active delegation. Admin needs an authorized page. A same-viewer recheck SHALL keep confirmed Admin and Corp navigation labels visible but clear protected content and actions. Missing, pending or unavailable grants confer no authority. Invalid registrations SHALL fail at startup.

#### Scenario: Only Settings has a module
- **WHEN** the registry contains only Settings and a standalone app or ordinary pilot opens the frame
- **THEN** the rail and bottom bar show Settings only

#### Scenario: An area without a module
- **WHEN** the shell is built with every built-in area and a module registered into Settings only
- **THEN** no other area appears in the rail, bottom bar, breadcrumbs or palette and opening its address shows not-found

#### Scenario: A gated area while capabilities are unconfirmed
- **WHEN** an area needs a confirmed capability and the first check is pending, or the latest check ended unavailable
- **THEN** the area is absent and a direct address keeps its path without exposing a page or actions

#### Scenario: A gated area with its capability
- **WHEN** the current summary confirms the needed capability
- **THEN** the area appears in rail order and an open address shows the allowed page in place
- **AND** when the capability is lost the area leaves the frame without changing the address

#### Scenario: A module declares its own area
- **WHEN** a test registers Logistics and a module in the built-in Market area
- **THEN** the rail lists Market, Logistics, then Settings at the foot

#### Scenario: Two modules claim one address
- **WHEN** module, area, page or command IDs collide, routes collide, a route is not canonical, or a module claims `/` or `/not-found` or one of its subpaths
- **THEN** the app refuses the registration before showing any screen

#### Scenario: An area with no page
- **WHEN** all modules in an area bring commands and no page
- **THEN** the app refuses the registration and names the area

#### Scenario: A module with commands only
- **WHEN** one module contributes only commands and another contributes a page to the same area, in either registration order
- **THEN** the area opens on the contributed page

#### Scenario: A module registers into an area nobody declared
- **WHEN** a module names an unknown area
- **THEN** the app names the module and unknown area and refuses the registration

#### Scenario: Corp ships with its first page
- **WHEN** the server confirms the viewer may administer access or manage an ordinary group
- **THEN** Corp appears in its built-in position on the rail and in the phone navigation, with Groups and access as its landing page
- **AND** delegation alone does not show Admin and no area without a shipped page appears

#### Scenario: A group opens during a same-viewer recheck
- **WHEN** a viewer with confirmed Corp access opens a group and the recheck is pending
- **THEN** Corp stays selected in navigation without group content or actions, and it disappears if the check is denied or unavailable
- **AND** a different viewer or server never inherits these labels

#### Scenario: The Corp right goes away
- **WHEN** the active viewer loses both administration and delegation or the server cannot confirm either
- **THEN** no Corp entry remains on the rail, in More or in an open drawer, and prior detail actions are unavailable

### Requirement: The top bar names where the person is

Above 760 logical pixels the top bar SHALL show the current area and, when distinct, the page. The area link SHALL open its available landing page. At narrower widths it SHALL show the page name, with the inspector toggle between search and the chip. The app name SHALL NOT replace the breadcrumbs or page name. An unavailable Admin or Corp page SHALL NOT have a live breadcrumb.

#### Scenario: A page under Settings
- **WHEN** the person opens Licences at desktop width
- **THEN** the breadcrumbs identify Settings and Licences and the Settings link opens Appearance

#### Scenario: The not-found state
- **WHEN** the person opens an unknown address
- **THEN** the breadcrumbs identify not-found and no area is selected

#### Scenario: Phone width
- **WHEN** the app runs at 390 pixels wide on Licences
- **THEN** the top bar shows Licences, search, inspector and the chip, with no breadcrumbs

#### Scenario: A page that is not listed in the search
- **WHEN** the person opens `/settings/access` directly without confirmed group access
- **THEN** the Corp gate applies without a live breadcrumb, page title or group name

#### Scenario: A confirmed Corp page
- **WHEN** an authorized viewer opens Groups and access
- **THEN** the desktop breadcrumbs show Corp and Groups and access, and the phone names the page once

## REMOVED Requirements

### Requirement: Settings sections have their own addresses

**Reason**: The old address contract keeps Groups and access in Settings.
**Migration**: Retain all personal destinations and resolve previous access and report links through the corresponding Corp and Admin gates.

## ADDED Requirements

### Requirement: Settings addresses preserve personal pages and moved destinations

Settings SHALL use separate paths for its pages. `/settings` and unknown fragments on it open Appearance; `#server` opens Server connection; `#game-data` opens the device bundle there; `#account` opens Account and characters when connected and the local EVE Settings page when standalone. The old report path opens the gated Admin report. `/settings/access` opens the gated Corp page. Licences and Devices retain their addresses.

#### Scenario: A link to a section
- **WHEN** a viewer opens `/settings#server` or `/settings#game-data`
- **THEN** Server connection opens at its heading or at the bundle heading respectively, independent of Admin access

#### Scenario: The same fix chosen again
- **WHEN** a viewer activates the same Server connection or bundle problem from the status bar twice
- **THEN** each activation moves focus to the relevant heading without adding adjacent duplicate history entries

#### Scenario: An unknown section
- **WHEN** a viewer opens `/settings#nothing`
- **THEN** Appearance opens, without an error

#### Scenario: Back from a section
- **WHEN** a viewer follows a status problem from Licences to Server connection and presses browser Back, then Forward
- **THEN** Back returns to Licences and Forward opens the same fix destination

#### Scenario: The old report address goes through the Admin gate
- **WHEN** a viewer follows `/settings/static-data/report`
- **THEN** it opens the same report destination and applies the same admission as `/admin/static-data/report`
- **AND** an unauthorized viewer sees no report or report actions

#### Scenario: The old access address goes through the Corp gate
- **WHEN** an administrator or delegated manager follows `/settings/access` with a query or fragment
- **THEN** it opens the same destination as `/corp/access` with the query and fragment intact, without a second Settings page or a Back loop
