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
Each visible area and page SHALL have its own URL path. On the web the address SHALL show the current page's path, opening a valid path SHALL show that page, and Back SHALL return to the previous page. Signed out, any path SHALL show the sign-in page and keep the path. Signed in, `/` SHALL open the first visible area, and an unknown path or one of a hidden area SHALL show a not-found state in the shell with a way to the first visible area; a hidden area's path SHALL stay in the address.

#### Scenario: Deep link on the web
- **WHEN** the web app is opened directly at the Settings path while signed in
- **THEN** the shell shows the Settings screen with the Settings area selected

#### Scenario: Deep link signed out
- **WHEN** the web app is opened directly at the Settings path while signed out, and the pilot then signs in
- **THEN** the sign-in page is shown at that path first, and after sign-in the shell shows the Settings screen at the same path

#### Scenario: The root address
- **WHEN** the web app is opened at `/` while signed in with only Settings visible
- **THEN** the address becomes the Settings path and the Settings screen is shown

#### Scenario: Unknown path
- **WHEN** the web app is opened while signed in at a path no visible area owns, such as the removed `/home`
- **THEN** the shell shows a not-found state that names no internal detail, with a control that leads to the first visible area, and no exception is reported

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
The shell SHALL build its areas from built-in areas (Today, Pilot, Market, Fittings, Fleet, Space, Industry, Corp; Admin and Settings at the foot) and from areas that modules declare, each with a label, an icon and an optional capability. Module areas SHALL follow the built-in ones, before the foot. An area SHALL be shown in the frame only when a module is registered into it and, if it names a capability, the person's confirmed capabilities include it.

#### Scenario: Only Settings has a module
- **WHEN** the app starts with the modules this change ships and shows the frame (signed in, or a desktop app with no server)
- **THEN** the rail and the bottom bar list Settings and no other area

#### Scenario: An area without a module
- **WHEN** the shell is built with every built-in area and a module registered into Settings only
- **THEN** no other area appears in the rail, the bottom bar, the breadcrumbs or the search's pages, and opening a built-in area's address shows the not-found state; the test that checks this stays in the suite

#### Scenario: A gated area while capabilities are unconfirmed
- **WHEN** an area needs a capability, a module is registered into it, and the frame is shown while the person's capabilities are not confirmed (signed in and still loading or unavailable, or a desktop app with no server)
- **THEN** the area is not shown anywhere in the frame, and its address stays as typed and shows the not-found state in place

#### Scenario: A gated area with its capability
- **WHEN** the same area's capability is in the person's confirmed capabilities
- **THEN** the area is shown in rail order, and an open address of that area shows the area without moving; when a later answer no longer includes the capability, the area leaves the frame and a page of it that is open turns into the not-found state, with the address unchanged

#### Scenario: A module declares its own area
- **WHEN** a test registers a module that declares an area Logistics with its own label and icon, and a module into the built-in Market area
- **THEN** the rail lists Market, then Logistics, then Settings at the foot, each with its own label and icon

#### Scenario: Two modules claim one address
- **WHEN** two registered modules share an id, two pages share an id or a route path, a page path is not in canonical form (a literal path, written as the router parses it, with a leading `/`, no trailing `/`, no empty segment, no query, fragment or route parameter), a module page claims a shell-owned address (`/`, `/not-found` or a path under it), two commands share an id, or a module declares an area whose id is a built-in area's or another declared area's
- **THEN** the app fails at startup with an error that names the duplicate, before any screen is shown

#### Scenario: An area with no page
- **WHEN** the modules registered into an area bring commands but no page
- **THEN** the app fails at startup with an error that names the area, before any screen is shown

#### Scenario: A module with commands only
- **WHEN** a module with commands and no pages registers into an area that another module gives a page, in either registration order
- **THEN** the app starts and the area opens on the other module's page

#### Scenario: A module registers into an area nobody declared
- **WHEN** a module registers into an area id that is neither built in nor declared
- **THEN** the app fails at startup with an error that names the module and the unknown area

### Requirement: The rail is labelled
On windows wider than 760 logical pixels, the rail SHALL be 68 logical pixels wide and SHALL show each visible area as an icon with its short label beneath it, in rail order, with Admin and Settings at its foot. A label that does not fit SHALL be cut with an ellipsis and stay available in full to assistive technology.

#### Scenario: Labels under the icons
- **WHEN** the app runs at 1440 pixels wide
- **THEN** the rail is 68 pixels wide and the Settings item shows its icon with the text "Settings" beneath it

#### Scenario: A long label in a large text setting
- **WHEN** the platform's text scale makes a label wider than the rail item
- **THEN** the label is cut with an ellipsis, the rail stays 68 pixels wide, no overflow error is reported, and the item's semantic label is the full name

### Requirement: The top bar names where the person is
On windows wider than 760 logical pixels, the top bar SHALL show breadcrumbs at its left: the current area, then the current page when it is below the area's first page. The area crumb SHALL lead to the area's first page. On narrow windows the top bar SHALL show only the current page's name there, and SHALL keep the inspector toggle between the search button and the chip. The app's name SHALL NOT take the place of either.

#### Scenario: A page under Settings
- **WHEN** the person opens the licences page on a 1440-pixel window
- **THEN** the breadcrumbs read Settings, then Licences, and activating Settings opens the Settings page

#### Scenario: The not-found state
- **WHEN** the person opens an address no visible area owns
- **THEN** the breadcrumbs show only the not-found page's name, and no area is shown as current in the rail or the bottom bar

#### Scenario: Phone width
- **WHEN** the app runs at 390 pixels wide on the licences page
- **THEN** the top bar shows Licences, the search button, the inspector toggle and the chip, and no breadcrumbs

#### Scenario: A page that is not listed in the search
- **WHEN** the person opens `/settings/access` directly while their access is not confirmed
- **THEN** the breadcrumbs read Settings, then Access management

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

### Requirement: Settings sections have their own addresses
The Settings page SHALL open at a section when its address carries that section's fragment: `#account`, `#server` or `#game-data`. Settings SHALL scroll the section into view and move keyboard focus to its heading when the page opens on such an address, when the fragment changes, and each time a control leads to that section again. An unknown or missing fragment SHALL open Settings at its top, with no error. Back and Forward SHALL return to the address the person came from, fragment included.

#### Scenario: A link to a section
- **WHEN** the web app is opened directly at `/settings#server`
- **THEN** the address stays `/settings#server`, the server section is scrolled into view, and its heading has keyboard focus

#### Scenario: The same fix chosen again
- **WHEN** the person opened the server section from a problem, scrolled to the top of Settings, and chooses the same problem again
- **THEN** the server section is scrolled into view again and its heading takes focus

#### Scenario: An unknown section
- **WHEN** the person opens `/settings#nothing`
- **THEN** Settings opens at its top, and no error is reported

#### Scenario: Back from a section
- **WHEN** the person on the licences page chooses a problem, which opens `/settings#server`, and presses Back
- **THEN** the licences page is shown again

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
