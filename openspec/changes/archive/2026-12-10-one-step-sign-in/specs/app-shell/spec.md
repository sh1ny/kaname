## MODIFIED Requirements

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

### Requirement: The character chip is on every screen
The top bar SHALL end with the character chip at every width, except while a narrow window's full-width search is open; the chip SHALL return when it closes. Signed in, it SHALL show the character's initials and name, and its menu SHALL offer Settings and Sign out. In a desktop or phone app with no server, signed out, it SHALL read "Sign in" and open the account section of Settings. The chip SHALL never be placed behind the bottom bar's More item.

#### Scenario: Signed in
- **WHEN** a character named Aster Vey is signed in and the person opens the chip
- **THEN** the chip shows "AV" and "Aster Vey", and its menu lists Settings and Sign out

#### Scenario: Sign out while an account change finishes
- **WHEN** an account change is still finishing and the person opens the chip
- **THEN** Sign out is shown disabled, with a line saying an account change is finishing

#### Scenario: The session changes with the menu open
- **WHEN** the chip's menu is open for one session and a new sign-in replaces that session with another, even for the same character
- **THEN** the menu closes and focus is on the chip before anything else happens, the chip shows the current session's character, and a Sign out activation that was offered for the old session does nothing, so the new session stays signed in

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
- **WHEN** the signed-in character's name is wider than the chip's room on a 390-pixel window
- **THEN** the name is cut with an ellipsis, the chip keeps its initials, and the full name is the chip's semantic label
