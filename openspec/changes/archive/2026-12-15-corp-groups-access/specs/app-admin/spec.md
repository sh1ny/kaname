# Spec Delta

## MODIFIED Requirements

### Requirement: Admin visibility follows each page's existing capability

Admin SHALL require the exact viewer's confirmed capability. `access.admin` allows Install health, Organisation tree and Member-state rules; `static-data.admin` allows Static data and its report; `esi.call-log.totals` allows released EVE route totals. Entry SHALL open the first allowed main page. Delegation alone SHALL NOT open Admin.

#### Scenario: An access administrator opens Admin
- **WHEN** a signed-in member of the protected Administrators group opens Admin
- **THEN** Install health opens and the contextual navigation lists Install health, Organisation tree, Member-state rules, Static data and EVE requests
- **AND** the static-data report is reachable from Static data and search

#### Scenario: A viewer has only one Admin capability
- **WHEN** the current summary confirms only `static-data.admin` or only `esi.call-log.totals`
- **THEN** Admin opens Static data or EVE requests respectively and no unauthorized Admin page appears in the sidebar, phone drawer, breadcrumbs or palette

#### Scenario: A manager has no Admin capability
- **WHEN** a viewer only manages a delegated group or has no Admin capability
- **THEN** Admin is absent from the rail and bottom bar and a direct visit shows no protected page or data
- **AND** a delegated manager still reaches Groups and access under Corp for their own groups

#### Scenario: A direct Admin address survives uncertain or lost access
- **WHEN** a protected address is opened before access is confirmed or the current viewer's access is later unavailable or revoked
- **THEN** the app keeps the address, shows that the page cannot be opened yet or anymore, and presents no earlier protected data or controls
- **AND** if the current viewer later confirms the required capability, the page opens at that address without a second navigation

#### Scenario: A cold Admin landing waits for confirmed access
- **WHEN** a pilot opens `/admin` before access is confirmed
- **THEN** the address stays and shows the access check rather than not-found
- **AND** a failed or denied check keeps the address without exposing a protected page, and a later allowed result opens the first allowed main page automatically

#### Scenario: An Admin address over HTTP
- **WHEN** a signed-in app opens Admin over HTTP to a remote server or to an allowed loopback address
- **THEN** a remote server shows the HTTPS message without Retry or a protected read, and a loopback address still follows existing capability checks
