# Presentation authority

## MODIFIED Requirements

### Requirement: Connected Settings can show and change current access

The frame SHALL keep a live summary for the exact session. It SHALL refresh on protected-page entry, return to visibility, request or access change. Refresh, refusal or viewer change SHALL fence pending protected results. Only server confirmation SHALL enable privileged actions or show protected data. The app SHALL NOT use the former admin boolean or persist grants. Server admission, group operations and their retry rules SHALL stay unchanged.

#### Scenario: A user refreshes access with the same bearer
- **WHEN** an administrator adds or removes a grant while the recipient is signed in, and the recipient next opens the relevant page or requests a refresh
- **THEN** the permitted actions and destinations reflect the new server result without another EVE sign-in

#### Scenario: A delayed access reply follows a server or session change
- **WHEN** a previous viewer's allowed result arrives after sign-out, server change or a replacement session for the same account
- **THEN** it cannot restore the old viewer's permissions, management data or controls

#### Scenario: The access summary is unavailable
- **WHEN** the current server cannot confirm access or does not implement the summary read
- **THEN** protected pages and actions remain unavailable, without signing the pilot out or breaking personal bundle status or public reads

#### Scenario: A late group reply cannot restore revoked access
- **WHEN** a group data reply is delayed while the same bearer learns it no longer has access
- **THEN** the older reply cannot restore the group list, selected assignments or controls

#### Scenario: A delegated manager uses the interim Settings page
- **WHEN** a delegated manager opens Groups and access from Settings, the palette or `/settings/access`
- **THEN** only their delegated groups and existing membership actions are available
- **AND** the app does not open Admin, change the ID assignment flow, or give the manager any additional operation

#### Scenario: An access check hits the server work limit
- **WHEN** the summary read returns busy for the current viewer and server
- **THEN** the app retries that read once after a delay without a pilot press
- **AND** another busy answer offers Check again, a changed viewer or server discards the queued retry, and no mutation is retried

#### Scenario: An authority check does not belong to one page
- **WHEN** an eligible pilot leaves Settings for another open page
- **THEN** the frame still has the current viewer's capability summary and permission to show Admin is not abandoned just because Settings unmounted
- **AND** a query or fragment change on the same protected page does not itself start an extra access check
