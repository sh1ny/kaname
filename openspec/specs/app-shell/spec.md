# app-shell Specification

## Purpose
Defines the app's adaptive frame that every module plugs into: its regions and breakpoints, mobile navigation, the docked inspector, the module-slot registry, routes and deep links, and localised shell text.

## Requirements

### Requirement: Wide windows show the full desktop frame
When the app's window is wider than 1080 logical pixels, the shell SHALL show a top bar and a status bar across the full width, and between them a labelled rail, a contextual sidebar, the main column and, while open, a docked inspector. Docked regions are separated by tone and a hairline and cast no shadow.

#### Scenario: Desktop width
- **WHEN** the app runs in a window 1440 logical pixels wide
- **THEN** the top bar, rail, sidebar, main column and status bar are all visible, and no region uses a bottom navigation bar or a drawer

#### Scenario: Window narrowed across the breakpoint
- **WHEN** a 1440-pixel window with the inspector open is narrowed to 1000 pixels
- **THEN** the rail and sidebar stay docked, the inspector is shown as an overlay sheet instead of a docked column, and the main column's content stays mounted with its state

### Requirement: Medium windows show the inspector as an overlay
When the window is wider than 760 and at most 1080 logical pixels, the shell SHALL keep the rail and sidebar docked and SHALL show the inspector, while open, as an overlay sheet from the right over a scrim.

#### Scenario: Inspector opened at medium width
- **WHEN** the window is 900 pixels wide and the user opens the inspector
- **THEN** the inspector appears as a sheet from the right over a scrim, and the main column keeps its width

#### Scenario: Scrim dismisses the sheet
- **WHEN** the inspector sheet is open at 900 pixels and the user taps the scrim
- **THEN** the sheet closes and the main column's content is unchanged

### Requirement: Narrow windows use bottom navigation and a sidebar drawer
When the window is at most 760 logical pixels wide, the shell SHALL replace the rail with a bottom navigation bar that holds the visible areas, and SHALL show the contextual sidebar only as a drawer behind a scrim. The inspector opens as an overlay sheet.

#### Scenario: Phone width
- **WHEN** the app runs at 390 pixels wide with the modules this change ships
- **THEN** a bottom navigation bar lists Settings, no rail is shown, and the sidebar is hidden until the drawer is opened

#### Scenario: Drawer closes on navigation
- **WHEN** the drawer is open at 390 pixels and the user picks a destination in the bottom bar
- **THEN** the drawer closes and the chosen destination is shown

### Requirement: The docked inspector opens and closes without replacing the subject
The shell SHALL offer an inspector that the user can open and close. Opening, closing or switching it between docked and overlay SHALL NOT unmount the main column's content. Closing it SHALL return keyboard focus to the control that opened it. In M0 the inspector holds no content beyond an empty state.

#### Scenario: Open and close with the keyboard
- **WHEN** the user opens the inspector with its toggle and then closes it with the inspector's close control
- **THEN** keyboard focus returns to the toggle, and the main column's content is the same widget state as before

#### Scenario: Opener gone when closing
- **WHEN** the inspector is closed after the control that opened it is no longer on screen (for example after a breakpoint change)
- **THEN** focus moves to the main column and no error is raised

### Requirement: Panels move with one motion and honour reduced motion
Opening and closing the inspector and its overlay sheet, and opening and closing the sidebar drawer, SHALL animate over 200ms with Ember's panel easing. When the platform asks for reduced motion, these SHALL complete within one frame. Other shell changes, such as selecting a destination, SHALL take effect on the next frame.

#### Scenario: Normal motion
- **WHEN** the user opens the docked inspector with no reduced-motion setting
- **THEN** the inspector reaches its full 352-pixel width 200ms later, not before

#### Scenario: Reduced motion
- **WHEN** the platform reports that animations should be disabled and the user opens the inspector
- **THEN** the inspector is fully open on the next frame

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

### Requirement: Shell text is localised
Every user-visible string in the shell, its areas, the character chip, the status bar's problems, the search's pages and commands, and the Settings screen SHALL come from the app's localisation resources. The app SHALL ship English only and SHALL use English when the device's locale is not supported.

#### Scenario: English device
- **WHEN** the app runs with the device locale `en-GB`
- **THEN** area labels, the chip and the problem count show their English text

#### Scenario: Unsupported locale
- **WHEN** the app runs with the device locale `ja-JP`
- **THEN** the shell shows the English text and no missing-translation placeholder or error appears

### Requirement: Shell controls are reachable by keyboard and screen reader
Every rail item, bottom-bar item (More included), breadcrumb link, the character chip and its menu items, the status bar's problem count and its entries, the drawer and inspector toggles and the inspector's close control SHALL be reachable with the keyboard, SHALL show the Ember focus ring while focused, and SHALL carry a semantic label. The current area SHALL be announced as selected.

#### Scenario: Tab through the rail
- **WHEN** the user moves keyboard focus through the rail on a wide window
- **THEN** each rail item takes focus in order and shows the focus ring, and the selected one reports a selected state to assistive technology

#### Scenario: The chip's menu by keyboard
- **WHEN** the user focuses the chip, presses Enter, moves with the arrow keys and presses Escape
- **THEN** the menu opens with its first item focused, the arrows move between items, and Escape closes it and returns focus to the chip

#### Scenario: Icon-only control without a label
- **WHEN** the shell's widget tests check every icon-only shell control's semantics
- **THEN** each has a non-empty label, and a control without one fails the test

### Requirement: Areas show only once a module ships and the person may use them

The shell SHALL show built-in and declared areas in order, Admin and Settings at the foot, only while their visibility conditions hold. Corp needs access administration, active delegation or *Manage sharing policy*. Admin needs an authorized page. A same-viewer recheck SHALL keep confirmed Admin and Corp labels but clear protected content and actions. Missing, pending or unavailable grants confer no authority. Invalid registrations SHALL fail at startup.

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
- **WHEN** the server confirms the viewer may administer access, manage an ordinary group or manage the sharing policy
- **THEN** Corp appears in its built-in position on the rail and in the phone navigation, with the first page the viewer may open as its landing page
- **AND** neither delegation nor the sharing policy right alone does show Admin, and no area without a shipped page appears

#### Scenario: A group opens during a same-viewer recheck
- **WHEN** a viewer with confirmed Corp access opens a group and the recheck is pending
- **THEN** Corp stays selected in navigation without group content or actions, and it disappears if the check is denied or unavailable
- **AND** a different viewer or server never inherits these labels

#### Scenario: The Corp right goes away
- **WHEN** the active viewer loses administration, delegation and *Manage sharing policy*, also while editing the policy, or the server cannot confirm any of them
- **THEN** no Corp entry remains on the rail, in More or in an open drawer, and prior detail actions are unavailable

### Requirement: The rail is labelled
On windows wider than 760 logical pixels, the rail SHALL be 68 logical pixels wide and SHALL show each visible area as an icon with its short label beneath it, in rail order, with Admin and Settings at its foot. A label that does not fit SHALL be cut with an ellipsis and stay available in full to assistive technology.

#### Scenario: Labels under the icons
- **WHEN** the app runs at 1440 pixels wide
- **THEN** the rail is 68 pixels wide and the Settings item shows its icon with the text "Settings" beneath it

#### Scenario: A long label in a large text setting
- **WHEN** the platform's text scale makes a label wider than the rail item
- **THEN** the label is cut with an ellipsis, the rail stays 68 pixels wide, no overflow error is reported, and the item's semantic label is the full name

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

### Requirement: The status bar counts problems
The status bar SHALL show at its left the number of problems the app knows about, in words with a warning dot, and nothing when there are none. Activating it SHALL list each problem in one sentence; choosing one SHALL open the place where it is fixed. The problems SHALL be: the server is unreachable, its address is invalid, or it reports a degraded dependency; the game data needs an app update; or there is no usable game data because the download was refused.

#### Scenario: No problems
- **WHEN** the server answers with every dependency up and the game data is current
- **THEN** the status bar shows no problem count

#### Scenario: One problem
- **WHEN** the server cannot be reached
- **THEN** the status bar reads "1 problem", its list says the server cannot be reached, and choosing that entry opens the server section of Settings

#### Scenario: A refused update while the old game data works
- **WHEN** a downloaded replacement bundle is refused while the previous bundle stays in use
- **THEN** no game-data problem is counted

#### Scenario: Two problems
- **WHEN** the server reports a degraded dependency and the game data needs an app update
- **THEN** the status bar reads "2 problems" and lists both

#### Scenario: A problem clears while its list is open
- **WHEN** the list is open and the server answers again with every dependency up
- **THEN** that entry leaves the list; when no problem is left, the list closes, the count goes, and keyboard focus moves to the main column

### Requirement: The phone bottom bar overflows into More
On narrow windows the bottom bar SHALL show every visible area when there are five or fewer. With more, it SHALL show the first four in rail order and a More item that opens a sheet listing the rest, Settings included. The item of the current area, or More when the current area is behind it, SHALL be shown as selected.

#### Scenario: One area
- **WHEN** the app runs at 390 pixels wide with only Settings visible
- **THEN** the bottom bar shows one item, Settings, selected while a Settings page is open

#### Scenario: More areas than fit
- **WHEN** a test registers modules in seven areas and the app runs at 390 pixels wide
- **THEN** the bottom bar shows the first four areas and More, and More's sheet lists the other three

#### Scenario: More goes while its sheet is open
- **WHEN** six areas are visible, More's sheet is open, and a capability change leaves five
- **THEN** the sheet closes, the bottom bar shows the five areas without More, and keyboard focus is on a bottom-bar item

#### Scenario: Current area behind More
- **WHEN** the person opens Settings from More's sheet
- **THEN** the sheet closes, Settings is shown, and More is shown as selected

### Requirement: The frame shows no account, corporation or alliance ID
No part of the frame (rail, bottom bar, top bar, breadcrumbs, chip and its menu, status bar and the search's pages and commands) SHALL show a Kaname account ID, an EVE character ID, a corporation ID or an alliance ID. People SHALL appear by character name.

#### Scenario: Signed in with a known account
- **WHEN** a character is signed in whose session carries a character ID and an account ID
- **THEN** no text in the frame contains either ID

#### Scenario: A character with no name
- **WHEN** the connected main is unknown or has no usable name
- **THEN** the chip shows the words "Signed in" with no initials and no ID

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
