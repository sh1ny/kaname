## ADDED Requirements

### Requirement: The cookie shares the session's fixed expiry

A new web sign-in SHALL set the session cookie for the time remaining until the server's fixed 30-day expiry, rounded down to whole seconds. A viewer check, an account change or a page reload SHALL NOT extend the session or reset the cookie lifetime.

#### Scenario: The callback finishes after session creation

- **WHEN** the server issues a session and writes the cookie later
- **THEN** the cookie's Max-Age is the whole seconds still left of the original 30 days, not 30 days from the reply

#### Scenario: Use near expiry

- **WHEN** a pilot uses Settings just before expiry and asks for the viewer at expiry
- **THEN** the earlier call issues no renewed cookie and the viewer reports sign-in required

### Requirement: A connected app explains a lost session without guessing the cause

If a viewer check confirms loss of a previously shown session, the connected app SHALL explain that the pilot has been signed out, keep the destination and offer sign-in. It SHALL NOT infer why the session ended. A fresh visit without a session SHALL omit that explanation. When another tab replaces a session while the list is open, Settings SHALL discard the old view and explain the replacement.

#### Scenario: An open page loses its viewer

- **WHEN** expiry, remote sign-out or eviction ends the shown session and a viewer check confirms its absence
- **THEN** the app offers sign-in back to the requested page and gives the same explanation in each case: "A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places."

#### Scenario: No previous viewer

- **WHEN** the pilot opens a new tab or starts the native app without a session
- **THEN** the sign-in page does not claim the pilot was just signed out

#### Scenario: The same character signs in elsewhere in the browser

- **WHEN** the session list is open and the viewer check finds a different session for the same character
- **THEN** the previous list and actions disappear, a dismissible notice identifies the tab change and focus returns to the section heading if it was in the list

### Requirement: A refusal checks the session that received it

A tab SHALL share an outstanding refusal check only among requests for the same shown session. A pending check for a replaced session SHALL NOT satisfy or clear a check for its replacement, even when both signed in through the same character.

#### Scenario: Concurrent refusals for one session

- **WHEN** two requests for the same shown session receive 401 or 409 before the first viewer check finishes
- **THEN** both wait for one viewer check and the tab adopts its confirmed result

#### Scenario: A focus check adopts another session during a refusal check

- **WHEN** a check for A is outstanding, focus adopts B, a request for B is refused, A's check finishes and a second B request is refused before B's check finishes
- **THEN** B gets its own check shared by both B refusals, A's answer changes nothing and the tab adopts B's check result

### Requirement: A settled write checks the browser even when the tab shows no session

When a tracked link or permission settles while the starting tab shows no session, the tab SHALL check the browser's viewer before counting the reload as complete. It SHALL respect pending sign-out and unlink recovery, retry an inconclusive reload on the next check and withhold the former session's notice and actions.

#### Scenario: A link finishes after another tab signs in

- **WHEN** focus signed the starting tab out, another tab established a new session and the old link settles as added
- **THEN** the starting tab checks the viewer and adopts the new session on that check without showing the old link's notice

#### Scenario: The old outcome was lost

- **WHEN** the tab shows no session and a tracked write settles as unknown while the viewer is unavailable
- **THEN** the reload remains pending and the next check adopts a confirmed new session without the former account's data or notice

#### Scenario: No cookie remains

- **WHEN** a grant settles after the starting tab lost its session and the viewer confirms no session
- **THEN** the tab stays on sign-in and shows no grant notice

#### Scenario: Recovery is not a signed-out tab

- **WHEN** an old write settles while sign-out or an ambiguous unlink still awaits confirmation
- **THEN** no viewer result can restore the old session or expose a roster before the required confirmation and fresh viewer check

### Requirement: Remote session controls use the shown cookie session

A web session list or remote sign-out SHALL require the same origin, cookie-mode marker and matching shown session as other protected cookie calls. It SHALL NOT use the exception that lets a tab end its own session by reference alone. A list entry key is neither a session reference nor a credential. It SHALL NOT authorize any action on its own. Remote actions SHALL NOT set or clear the session cookie.

#### Scenario: End a second browser

- **WHEN** a signed-in tab submits a valid request for a different session on its own account
- **THEN** the server ends that session without writing a cookie, even if another tab signs in while the request is in flight

#### Scenario: Sign out everywhere else from a browser

- **WHEN** a tab confirms signing out all other sessions under its own named cookie
- **THEN** the server retains the acting session and neither sets nor clears a cookie
- **AND** a missing cookie, cross-site request or mismatched tab reference cannot authorize the operation

#### Scenario: The cookie switched while Settings stayed open

- **WHEN** a tab names A but the cookie now names B, even on the same account
- **THEN** the server returns session changed with no list or mutation, and the tab rechecks the viewer

#### Scenario: A site or a reference tries to act alone

- **WHEN** a request relies on a session reference or a list entry alone, or uses cookie mode without the marker or the exact install origin
- **THEN** it cannot list or revoke any session
