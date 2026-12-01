## MODIFIED Requirements

### Requirement: Public answers carry only public reasons
No status, change-report or admin answer SHALL hold a credential, a password, a file path, a URL, a host name, a port, a connection string or exception text. Every failure reason SHALL be one of a fixed public set. A stored reason outside that set SHALL be shown as "failed, see the server log", and its text SHALL stay in the database and the server log.

#### Scenario: Stored reason with a URL
- **WHEN** the newest check's stored reason contains a CCP URL and a socket address
- **THEN** the status shows the check's reason as "CCP unreachable" or "failed, see the server log", and no part of the answer contains the URL or the address

#### Scenario: Failed import with a path in its error
- **WHEN** the last import failed while reading a file under the server's scratch directory
- **THEN** the status shows the import as `failed` with a public reason, and no part of the answer contains the scratch directory's path

#### Scenario: Admin key set
- **WHEN** the old admin key variable remains set after upgrade and the configured server's public status is read
- **THEN** the public status reports whether connected sign-in is enabled, without revealing the unused key, any credentials, bootstrap characters or grants

### Requirement: Static-data mutations require an authenticated admin

Update now, roll back and set auto-update SHALL require the static-data administration capability at the live server-side admission. No key parameter, key check, Serverpod scope or shared-key configuration SHALL authorize a call. The public status SHALL report whether connected sign-in is enabled, without identifying any grants or administrators. Other static-data reads SHALL stay public.

#### Scenario: Scoped admin action
- **WHEN** a live session with the static-data administration capability sends a valid mutation
- **THEN** the server admits it subject to the existing operation, revision and worker checks

#### Scenario: Anonymous, non-admin or former key holder
- **WHEN** an anonymous caller, expired session, signed-in caller without the capability or caller supplying only the old install key attempts any admin mutation
- **THEN** the server denies the mutation before admission and nothing changes; public status, operation status and the report remain readable

#### Scenario: An existing session loses static-data authority
- **WHEN** a caller loses the last grant before the server admits an Update now, Roll back or set auto-update request
- **THEN** the server denies the request without writing an operation or setting change; public reads and work already admitted continue

#### Scenario: An auto-update request loses access while waiting for the setting lock
- **WHEN** an auto-update write or replay waits for the setting lock and its live signing session or last capability grant is revoked before it acquires the lock
- **THEN** the server denies it without inserting a setting write or confirming a replay

#### Scenario: The final job check refuses a provisional reservation
- **WHEN** Update now or Roll back holds a provisional slot at its final access check and the grant is revoked or the check cannot confirm authority
- **THEN** the server releases the slot, writes no operation row, starts no worker and does not settle an uncertain insert
- **AND** a replay cannot treat the provisional reservation as an admitted job, and a later authorized request can take the slot
