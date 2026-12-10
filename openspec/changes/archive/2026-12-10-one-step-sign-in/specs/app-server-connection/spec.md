## MODIFIED Requirements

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

### Requirement: An unreachable server is shown without internal detail
When the health call fails (no answer, a network error, a time-out or an unexpected response), the app SHALL show the server as unreachable in the status bar and in Settings → Server, with a "Check again" control, and the shell SHALL stay usable. Before sign-in, where neither is shown, a server that cannot be reached SHALL show the sign-in gate's unreachable page with Try again. No failure SHALL show exception text, stack traces, host names or ports.

#### Scenario: Server stopped
- **WHEN** the server is stopped and an app that shows the sign-in gate starts
- **THEN** within 10 seconds it shows the unreachable page with Try again and no exception text

#### Scenario: Server stops while signed in
- **WHEN** the server stops while the frame is shown and the pilot presses "Check again"
- **THEN** within 10 seconds the status bar shows the server as unreachable, the shell's navigation still works, and no exception text is visible

#### Scenario: Server comes back
- **WHEN** the server was unreachable, is started again and the user presses "Check again"
- **THEN** the status bar and Settings → Server show the new answer
