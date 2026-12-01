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

### Requirement: Each admin job carries an operation id

Update now and Roll back SHALL carry an app-made UUID. Store each job under its ID before worker dispatch; run one at a time. Retain open jobs and ended jobs for 30 days. A retained ID SHALL start no job. Within the deadline, apply token, recovery, live access and request checks. Resolve stored rows and dispatched inserts first, including a bounded relookup after a stale miss. Otherwise an authorized contender SHALL receive "admin busy" if the slot is still provisional at the reply decision.

#### Scenario: Replay during start-up recovery
- **WHEN** the server restarts while ended job X is stored and start-up recovery has not committed, and the app resends X
- **THEN** the call answers "worker not running" and starts nothing; after recovery commits, a resend of X answers ended with X's stored outcome

#### Scenario: Another admin job running
- **WHEN** an update now or rollback started by an admin has not ended and an update now with a new operation id arrives
- **THEN** it answers "import running" without reaching the compute worker

#### Scenario: Repeat before the lock
- **WHEN** update now X has been sent to the worker but does not yet hold the static-data lock, and a call with id X arrives
- **THEN** it answers "no answer yet" and no second check runs

#### Scenario: Repeat while running
- **WHEN** update now X holds the lock and a call with id X arrives
- **THEN** it answers "started" and no second check runs

#### Scenario: Repeat of an ended job while another runs
- **WHEN** rollback X ended "rolled back", rollback Y is running, and a call with id X arrives
- **THEN** it answers "ended" with X's stored outcome "rolled back"

#### Scenario: Id reused for another action
- **WHEN** update now X is stored and a roll back call carries id X
- **THEN** the call is refused as malformed and nothing runs

#### Scenario: A contender reaches a provisional slot
- **WHEN** the first request holds the provisional slot but has not dispatched its insert, and a second caller passes the live access check and contends for that slot
- **THEN** the second caller receives "admin busy", even for the same operation id or a different revision, without job evidence or a second dispatch

#### Scenario: Authorization fails while a slot is provisional
- **WHEN** the slot holder has not dispatched its insert and work tokens are available, but a contender is denied or its access cannot be confirmed
- **THEN** the contender receives the same answer and payload as it would under the same conditions with an empty slot; it discloses no job and starts no insert, worker or settlement
- **AND** a public operation read still reports the holder's previously unused ID as unknown

#### Scenario: The slot phase changes during the replay lookup
- **WHEN** a contender's lookup starts while the slot is provisional and the phase changes before the authorized reply decision
- **THEN** the contender uses the slot phase at that decision, not the earlier observation; a retained row for its ID still wins over another job's provisional slot

#### Scenario: Two calls with one id at once
- **WHEN** two update now calls contending for id X miss lookup and the second arrives after the first dispatches its insert but before storage is confirmed
- **THEN** the second call answers "no answer yet" at once and sends nothing to the worker, one check runs, and the operation call for X shows X's job

#### Scenario: Two lookups miss
- **WHEN** two rollback calls with id X and revision R both miss on lookup, and the first dispatches its insert before the second comes to claim the slot
- **THEN** the second looks up X once more: it answers from X's row when the row is there, else "outcome unknown", never "import running", and no second request reaches the worker; with revision R+1 instead it is refused as malformed

#### Scenario: Stale miss after the row moved on
- **WHEN** two update now calls with id X both miss on lookup, the first stores X and its job ends `up to date` before the second comes to claim the slot, which X still holds
- **THEN** the second looks up X once more and answers "ended" with `up to date`

#### Scenario: Rollback resent while it is being admitted
- **WHEN** rollback X with revision R has dispatched its insert, storage is unconfirmed, and a second rollback call with id X and revision R arrives
- **THEN** the second call answers "outcome unknown" at once and no second request reaches the worker

#### Scenario: Same id with another revision while admitting
- **WHEN** rollback X with revision R has dispatched its insert, storage is unconfirmed, and a rollback call with id X and revision R+1 arrives
- **THEN** that call is refused as malformed and nothing runs

#### Scenario: Same id after the first job ended
- **WHEN** two update now calls with id X arrive together, neither finds X stored, and job X runs, ends and frees the admin-job slot before the second call stores X
- **THEN** one check runs, and the second call's store finds X stored and answers "ended" with X's stored outcome

#### Scenario: Replay conflict answer lost after a successful rollback
- **WHEN** two rollback calls with id X miss their lookups, the first is stored and its rollback succeeds and frees the slot, and the second call's store conflicts with X but its acknowledgement is lost
- **THEN** the second call answers "outcome unknown", not "rollback failed", X keeps its stored success, and the app following X shows the rollback succeeded

#### Scenario: Slow store
- **WHEN** storing update now X gets no answer from Postgres for 6 seconds
- **THEN** the call answers "no answer yet" 5 seconds after its arrival, no request for X reaches the worker even when the store later commits, X is ended "update failed" "Postgres unreachable" once Postgres answers, and the app following X shows that

#### Scenario: Same id while storing is slow
- **WHEN** storing update now X is slow and a second call with id X arrives
- **THEN** the second call answers "no answer yet" at once, without waiting or reaching the worker, and the operation call for X shows X's job once it is stored

#### Scenario: Store answer lost
- **WHEN** storing update now X commits, its acknowledgement is lost and Postgres then stays unreachable for 2 minutes with the server running
- **THEN** the call answers "no answer yet", no check runs for X, a settle attempt starts within 30 seconds of Postgres coming back with no orphaned settler connection outstanding, and X is ended "update failed" by the first attempt that completes, which frees the admin-job slot

#### Scenario: Malformed id
- **WHEN** an update now carries the operation id "abc"
- **THEN** the call is refused as malformed and nothing runs

#### Scenario: Resend after expiry
- **WHEN** update now X ended 31 days ago, its row is still stored, and a call arrives with X
- **THEN** the expired row is deleted in the admission transaction before the insert, the insert stores X as a new waiting job, and the call answers as a first send of X

#### Scenario: Resend after expiry whose store aborts
- **WHEN** id X names a job that ended over 30 days ago, a resend of X times out storing and that store's transaction aborts
- **THEN** the settler removes the expired row and stores X ended "update failed" "Postgres unreachable", and the operation call for X answers that, not "unknown operation" and not the old outcome

#### Scenario: Settler close stays pending
- **WHEN** a settle attempt is abandoned, its forced close does not return for 2 minutes, and Postgres is reachable again meanwhile
- **THEN** the settler token returns within 20 seconds, no attempt starts while the close is outstanding, the status shows settlement stuck after 60 seconds, and after a server restart start-up recovery ends X

#### Scenario: Replay while the commit is unknown
- **WHEN** the insert for update now X threw after it was sent, and a call with X arrives before the settler has ended X
- **THEN** the call answers "no answer yet" from memory and sends nothing to the worker

#### Scenario: Replay after the row moved on
- **WHEN** update now X was stored, its job is running, and a call with X arrives while the slot is still held by X
- **THEN** the call answers "started" from the row

#### Scenario: Replay after another job took the slot
- **WHEN** a resend of update now X misses on lookup, the original X is then stored and ends, and update now Y takes the slot before the resend claims it
- **THEN** the resend looks X up once more and answers "ended" with X's outcome, not "import running"
