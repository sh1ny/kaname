# app-admin Specification

## Purpose
Give authorized pilots a place to inspect and maintain their Kaname installation without putting installation controls in personal Settings.

## Requirements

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
- **AND** a delegated manager still reaches their existing access-management page under Settings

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

### Requirement: Install health reports observed facts

Install health SHALL check on entry and on request. It SHALL show available server version, dependency, static-data and sweep status and the local time of the latest successful check. It SHALL link only to authorized Admin details. The static-data tile does not require mutation authority. It SHALL NOT imply general worker health, a live EVE budget, backup status or integration status.

#### Scenario: Install health has a report
- **WHEN** the current server answers with a version, database up, cache up, an active game-data build and a completed affiliation sweep
- **THEN** Install health shows those facts in words and links to the available Static data and EVE requests pages
- **AND** Check now requests a fresh check without starting an affiliation sweep

#### Scenario: Install health without static-data control
- **WHEN** the app receives a summary that allows Install health but not `static-data.admin`
- **THEN** the tile shows the public static-data status and tells them to ask a static-data administrator
- **AND** it offers no link to Admin Static data and no build mutation controls

#### Scenario: Install checks return different outcomes
- **WHEN** access remains confirmed and the check is pending, a dependency is down, one answer is missing, or no static-data build is active
- **THEN** the app distinguishes those cases instead of marking the dependency or missing answer healthy
- **AND** no exception text, internal dependency address or credential appears

#### Scenario: Database failure prevents confirming access
- **WHEN** a pilot presses Check now on an open Install health page, Postgres is down and a fresh check cannot confirm the current viewer's access
- **THEN** the page keeps its address but shows the unconfirmed-access message with no health tiles, even if the same session previously had confirmed access
- **AND** Server connection still shows the public degraded warning

#### Scenario: The sweep read is missing after access was confirmed
- **WHEN** the sweep read fails to return status but the confirmation for the current viewer still applies
- **THEN** the affiliation tile is unknown; a refusal or a failure to confirm authority instead closes the protected health view

### Requirement: The latest full affiliation sweep is reported for the current boot

The server SHALL expose the current boot's latest full affiliation sweep state and start and end times through an exact-session `access.admin` check. It SHALL distinguish disabled, not yet run, running, completed, completed with issues and failed or interrupted. The answer SHALL contain no identities, affiliation changes, member counts or exception details.

#### Scenario: A scheduled sweep completes
- **WHEN** an enabled server starts a full sweep and all submitted batches finish without a reported issue
- **THEN** an authorized read reports running with a start time while it is active and then completed with its start and completion times
- **AND** a first-known character lookup does not replace that result

#### Scenario: A full sweep cannot finish cleanly
- **WHEN** a batch is refused, malformed, missing observations or fails to save, or the whole sweep fails or stops
- **THEN** a sweep that finished traversal reports completed with issues, and a failed or stopped sweep does not report completed
- **AND** a restart has no record of the previous boot's result

#### Scenario: The caller cannot read sweep status
- **WHEN** the job is disabled, or an anonymous, stale or unauthorized request tries to read its status
- **THEN** only an authorized current viewer can learn that the job is disabled
- **AND** denied or unavailable access returns no summary

### Requirement: Installed organisation and member-state policy are read-only

The server SHALL return only the configured tree shape and declared subjects, and the installed selectors and outcomes, to a live viewer with `access.admin`. Reads SHALL be bounded and SHALL NOT return a collection reference that the roster can redeem. Pages SHALL show available public organisation names and explain rule precedence. They SHALL NOT display numeric IDs, offer editing or preview, enumerate other data, or reinterpret a missing name as missing configuration.

#### Scenario: A configured corporation, alliance or coalition
- **WHEN** an authorized viewer opens the tree and rules on a configured install
- **THEN** they see the declared tree kind and subjects with available names and the rules that this server has loaded
- **AND** exact corporation rules precede alliance rules, which precede the in-tree rule; only an in-tree character can be a member
- **AND** an unnamed coalition is identified as a coalition without an invented name

#### Scenario: No rules, no tree or no known names
- **WHEN** the server has no tree, no rules or a configured subject without a resolved name
- **THEN** the app distinguishes those cases and shows no numeric identifier
- **AND** an explicit guest rule without a tree is still shown

#### Scenario: A missing organisation name becomes available
- **WHEN** a configured name is pending, a lookup produces no usable name, or the pilot refreshes names after one became available
- **THEN** the page distinguishes pending from an answered lookup without a usable name and offers Refresh names while a displayed name is pending
- **AND** a successful refresh updates the names in place, never showing an ID or a roster collection reference

#### Scenario: Refreshing names fails without losing the list
- **WHEN** Refresh names is in progress on a loaded tree or rule list and a read fails while the current viewer's authority still applies
- **THEN** the previously loaded rows remain in order and the page offers Try again
- **AND** Refresh names never requests an unloaded slice, starts overlapping reads, or appends data from a different boot

#### Scenario: A long policy or invalid continuation
- **WHEN** more configured subjects or rules exist than fit in one response
- **THEN** the viewer can read all of them from bounded results without mixing pages from different installed policies
- **AND** an invalid continuation or unavailable read sends no data and is not shown as the end of the list

#### Scenario: Policy is requested without authority
- **WHEN** a request supplies a forged viewer, a revoked or expired session, delegation alone, static-data authority alone, or mismatched web session evidence
- **THEN** the server returns no policy or label data and starts no label lookups for it
- **AND** public endpoints do not include installed rules or the Admin-only affiliation summary

#### Scenario: A visible desktop window loses focus
- **WHEN** a desktop viewer moves focus to another app while Kaname remains visible and then returns focus
- **THEN** installed policy rows and their continuation remain available without a new access read caused just by the focus change

#### Scenario: A delayed Admin answer is no longer applicable
- **WHEN** an installed-policy or affiliation answer arrives after page departure, a newer read, server change, viewer replacement, sign-out or access loss
- **THEN** the answer cannot restore old rows or status on the visible page
