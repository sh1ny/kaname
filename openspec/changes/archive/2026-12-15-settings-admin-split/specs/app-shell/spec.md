# Shell navigation

## MODIFIED Requirements

### Requirement: Every destination has a route and deep links work

Each visible area and page SHALL have its own path. The web address SHALL show the current page; Back and Forward SHALL follow browser history. The signed-out gate SHALL retain the requested address through sign-in. `/` SHALL open Appearance when Settings is available. Unknown paths show not-found; hidden areas and unauthorized Admin pages show no protected content and keep the requested address.

#### Scenario: Deep link on the web
- **WHEN** a signed-in pilot opens the Settings address
- **THEN** Appearance opens with Settings selected

#### Scenario: Deep link signed out
- **WHEN** a signed-out pilot opens a legacy or canonical Settings or Admin address and signs in
- **THEN** the gate leaves the original address intact until sign-in, and then the original address is resolved using the ordinary routing and access rules

#### Scenario: The root address
- **WHEN** a signed-in pilot with Admin access opens `/`
- **THEN** Appearance opens even though Admin precedes Settings in rail order

#### Scenario: Unknown path
- **WHEN** the person opens an unknown path such as `/home`
- **THEN** the frame shows not-found with a way to an available landing page, without internal detail or an exception

### Requirement: Areas show only once a module ships and the person may use them

The shell SHALL build areas from built-in and declared module areas, in the existing order with Admin and Settings at the foot. A registered area SHALL appear while its visibility condition is met. Admin needs at least one authorized page. A same-viewer recheck may keep Admin navigation labels visible, but SHALL clear protected content and actions while access is pending. An absent, loading or unavailable grant is not authority. Invalid registrations SHALL fail at startup.

#### Scenario: Only Settings has a module
- **WHEN** a standalone app or ordinary pilot has no access to Admin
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

### Requirement: The top bar names where the person is

Above 760 logical pixels the top bar SHALL show the current area and, when distinct, the page. The area link SHALL open its available landing page. At narrower widths it SHALL show the page name, with the inspector toggle between search and the chip. The app name SHALL NOT replace the breadcrumbs or page name. An unavailable Admin page SHALL NOT have a live breadcrumb.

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
- **THEN** its existing access refusal still applies and breadcrumbs read Settings, then Groups and access

### Requirement: Settings sections have their own addresses

Settings SHALL use separate paths for its pages. `/settings` and unknown fragments on it open Appearance; `#server` opens Server connection; `#game-data` opens the device bundle there; `#account` opens Account and characters when connected and the local EVE Settings page when standalone. The old report path opens the gated Admin report. Licences and Devices retain their addresses.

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

#### Scenario: Groups and access stays in Settings
- **WHEN** an administrator or delegated manager follows `/settings/access` or the corresponding Settings link
- **THEN** it opens the existing access management page under Settings with its existing groups, actions and masked assignment controls

### Requirement: Account navigation keeps the current session boundary

The existing Account and characters page SHALL be reachable from the chip, palette and Settings navigation. The old account fragment SHALL open that page for a connected pilot. The app SHALL preserve the existing Devices anchor, recheck viewer identity before acting on a selected character and keep identifying data out of addresses.

#### Scenario: Open a character from outside Settings
- **WHEN** the pilot chooses an ordinary character in the menu
- **THEN** the app opens its details on the account page and restores focus on close without putting identifying data in the address

#### Scenario: The old section and the devices address
- **WHEN** a connected pilot opens `/settings#account` while the roster is unavailable
- **THEN** the same account page opens without needing a successful roster read
- **AND** `/settings/account#devices` opens at the devices list except when the existing one-time refusal focus rule applies

#### Scenario: Opening an account address without a viewer
- **WHEN** someone opens the address signed out or the viewer is replaced during navigation
- **THEN** the session gate applies before any account display and no stale selection is opened for a later viewer

### Requirement: The character chip is on every screen

The top bar SHALL end with the character chip at every width except during full-width search. The chip SHALL return when search closes and SHALL NOT move into More. Signed in, it SHALL show the confirmed main's initials and name, with Settings and Sign out in its menu. Without a server, Sign in on a signed-out desktop SHALL open EVE on this computer; a phone SHALL show a non-interactive Standalone label.

#### Scenario: Signed in
- **WHEN** the main named Aster Vey is signed in and the person opens the chip
- **THEN** the chip shows "AV" and "Aster Vey", and its menu lists Settings and Sign out

#### Scenario: Sign out while an account change finishes
- **WHEN** an account change is still finishing and the person opens the chip
- **THEN** Sign out is shown disabled, with a line saying an account change is finishing

#### Scenario: The session changes with the menu open
- **WHEN** a new sign-in replaces the session for which the chip menu is open, even for the same character
- **THEN** the menu closes and focus returns to the chip before anything else happens
- **AND** the chip shows only the new session's confirmed main or a neutral signed-in label, and activating the old Sign out offer does nothing

#### Scenario: Signing out from the chip
- **WHEN** the person chooses Sign out in the chip's menu of a server-connected app
- **THEN** the app ends the session and checks the viewer, and the sign-in page replaces the frame unless another tab's session is now the browser's, which is then shown

#### Scenario: The phone search is open
- **WHEN** the window is 390 pixels wide and the person opens search, then closes it with Escape
- **THEN** the chip is absent while search is open and returns once it closes

#### Scenario: Signed out
- **WHEN** a desktop app has no configured server or signed-in character and the person activates the Sign in chip
- **THEN** EVE on this computer opens without starting sign-in automatically

#### Scenario: A name too long for the bar
- **WHEN** the main's name is wider than the chip's room on a 390-pixel window
- **THEN** the name is cut with an ellipsis, initials remain, and the full name is the semantic label

#### Scenario: A phone has no server
- **WHEN** a phone app runs without a server
- **THEN** its chip position contains a Standalone label, not a Sign in action

## ADDED Requirements

### Requirement: The contextual sidebar and phone drawer list usable pages

The current area's sidebar and phone drawer SHALL list its available main pages and mark the active page or its parent. Detail destinations need not be sidebar entries. A hidden page SHALL NOT be reachable by following stale navigation. Activating a page in the phone drawer SHALL close it and move focus to the destination.

#### Scenario: Install health and its details
- **WHEN** an administrator opens the static-data report
- **THEN** the Admin sidebar marks Static data as current and does not add a separate report row

#### Scenario: Access becomes unavailable with the drawer open
- **WHEN** authorization changes while an Admin destination is offered in the phone drawer or search
- **THEN** the destination leaves navigation and activating the obsolete offer cannot open protected content

#### Scenario: Going between Admin pages rechecks access
- **WHEN** the same viewer selects another Admin page from the desktop sidebar or phone drawer
- **THEN** the drawer closes on phone, Admin and its previously confirmed navigation labels stay during the check, and focus moves to the checking message
- **AND** the top bar says Admin; no earlier protected rows, page controls or search offers remain
- **AND** a later navigation choice supersedes the first, and only the last confirmed destination opens and takes focus

#### Scenario: Losing access during an Admin recheck
- **WHEN** the same-viewer check fails or the viewer is replaced before it succeeds
- **THEN** the old labels also disappear, and their data and actions do not return on a late reply
