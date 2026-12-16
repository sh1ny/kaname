# app-server-connection Specification

## Purpose
Defines how the app finds its server on each platform, calls the server's health endpoint through the generated client, and shows the answer, an unreachable server or a missing server address to the user.

## Requirements

### Requirement: The web app talks to the server on its own origin
A release web build SHALL reach the server's API at the `/api/` path of the origin it was loaded from, whatever server address the build was given, and SHALL make no request to any other origin to reach the server. A debug web build SHALL use a build-time server address instead when one is given, for development without the stack.

#### Scenario: Served by the stack
- **WHEN** the web app is loaded from `http://127.0.0.1:<port>/` served by the self-host stack
- **THEN** its health call goes to `http://127.0.0.1:<port>/api/` and no request reaches another origin

#### Scenario: Served under another host name
- **WHEN** the same web build is served from a different host name
- **THEN** its health call goes to that host's `/api/` path, with no rebuild

#### Scenario: Release web build given an address
- **WHEN** a release web build is made with a build-time server address and served by the stack
- **THEN** its health call still goes to its own origin's `/api/` path and never to the given address

### Requirement: Desktop and mobile take an optional build-time server address
Desktop and mobile builds SHALL read the server address from a build-time setting, unless the pilot stored another one with Change on the sign-in page, which then takes its place. An app with neither SHALL make no server call and SHALL show that no server is configured. An address that is not an absolute `http` or `https` URL SHALL also make no call, and the sign-in page SHALL show that the server address is invalid, with Change.

#### Scenario: Address given
- **WHEN** a desktop build is made with the server address `http://127.0.0.1:8080/` and started with no stored address
- **THEN** its health call goes to that address

#### Scenario: A stored address
- **WHEN** a desktop build made with one server address is started after the pilot stored another with Change
- **THEN** its health call and sign-in go to the stored address

#### Scenario: No address
- **WHEN** a mobile build is made without a server address and started with no stored address
- **THEN** the app makes no network call to a server and the status bar and Settings → Server show "No server configured"

#### Scenario: Invalid address
- **WHEN** a desktop build is made with the server address `localhost` (no scheme) and started with no stored address
- **THEN** the app makes no server call and the sign-in page shows that the server address is invalid, with Change

### Requirement: The app calls the health endpoint at start and on request

When configured, the app SHALL call the public health endpoint at startup and on request from Server connection, the palette or authorized Install health. A check SHALL be given up after 10 seconds. Only one check SHALL be in flight for the current target. A reply for a former target SHALL NOT replace the current result.

#### Scenario: Check again
- **WHEN** the user asks for a fresh check after a first answer
- **THEN** one new health call is made and the shown answer is replaced by its result

#### Scenario: Double press
- **WHEN** the user invokes a second check from another control while one is still running
- **THEN** the app does not start another call for that target and the controls show that a check is running

#### Scenario: The target changes while checking
- **WHEN** the user changes server and the earlier server's check answers afterwards
- **THEN** neither Settings nor Install health displays the earlier server's result

### Requirement: The app shows the health answer

The status bar SHALL summarize whether the app is connected, degraded, checking, unreachable or not configured. Settings SHALL show the app's connection, the device-local time of its latest answer and its recovery control, not individual dependency details. Authorized Install health SHALL show the server version and the dependency statuses from the same check.

#### Scenario: Everything up
- **WHEN** the health call returns version `0.1.0`, Postgres `up` and Redis `up`
- **THEN** the status bar and Server connection show that the app is connected, and authorized Install health shows the version and that both dependencies are up

#### Scenario: Redis down
- **WHEN** the health call returns Postgres `up` and Redis `down`
- **THEN** the status bar reports a degraded connection and authorized Install health names the cache as down with text as well as color
- **AND** Server connection shows Connected, the generic degraded warning and Check again to a pilot without Admin, with neither Redis status nor an Install health link

#### Scenario: A repeat check retains the last answer while running
- **WHEN** a repeat check is still pending and the same target has already answered
- **THEN** the page keeps the last answer and its accepted time while showing that a check is running
- **AND** it never treats the earlier answer as a new one

#### Scenario: Standalone or invalid address
- **WHEN** the server target is absent or invalid
- **THEN** Settings distinguishes the two conditions without starting a health call or offering to connect from standalone mode

### Requirement: An unreachable server is shown without internal detail

A failed health call SHALL show the server as unreachable in the status bar and Server connection, with Check again. The shell SHALL remain usable. Before sign-in the gate SHALL show its unreachable page and Try again. No failure SHALL reveal exceptions or internal addresses. The user's configured app target is not an internal dependency address.

#### Scenario: Server stopped
- **WHEN** the server is stopped and an app that shows the sign-in gate starts
- **THEN** the gate shows the unreachable page and Try again without exception text

#### Scenario: Server stops while signed in
- **WHEN** the server stops while the frame is shown and the pilot presses Check again
- **THEN** the connection becomes unreachable while the shell remains usable and no exception text is visible

#### Scenario: Server comes back
- **WHEN** the server was unreachable, is started again and the user presses Check again
- **THEN** the status bar and Server connection show the new answer
