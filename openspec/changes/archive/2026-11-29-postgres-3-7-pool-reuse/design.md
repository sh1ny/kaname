# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The changed path connects a Serverpod transaction, the driver pool and the Postgres backend. |
| T2 State | No | No Kaname persistent state, cache policy or state machine changes. |
| T3 Concurrency | Yes | A driver timer can race a reply; the pool can admit another borrower after a failed transaction. |
| T4 Boundaries | Yes | The driver upgrade changes behavior at the Postgres connection boundary. |
| T5 Volume | No | No new work grows with requests or stored data. Existing admission budgets stay in force. |
| T6 Risk | Yes | Reusing a dirty session could make an unrelated request run with the previous borrower's settings or locks. |

TIER: FULL

## Context

The [archived design](https://github.com/sh1ny/kaname/blob/b173ab5d95f9870ae70ed955509a12c3f009b049/openspec/changes/archive/2026-11-23-static-data-settings/design.md#L530) describes A13 as observed with `postgres` 3.6.0. Its [task 2.9](https://github.com/sh1ny/kaname/blob/b173ab5d95f9870ae70ed955509a12c3f009b049/openspec/changes/archive/2026-11-23-static-data-settings/tasks.md#L394) requires a new backend after both a clean cancellation and a hard timeout. Kaname's work budgets instead wrap the session future, not the socket (`server/kaname_server/lib/src/static_data/read_work_tokens.dart:43-65`).

The [discovery run](evidence/a13-probe.md) falsified the old replacement check with 3.7.0. Serverpod returned `DatabaseQueryException` with SQLSTATE `57014` at 60.031 s. The pool kept the same PID and backend start time, and `pg_stat_activity` showed `DISCARD ALL` before the next checkout. With the replies withheld, the session failed at 75.004 s, the interrupted backend was gone, and the next borrower used a different backend. Both borrowers saw the defaults for the state the probe changed.

## Decisions

### D1: Require clean state from the next borrower

- **Choice:** Pin `postgres` 3.7.0. Assert that the next borrower sees clean state after both cancellation paths. Independently verify that the interrupted backend released the exact session advisory lock so an unrelated clean backend cannot mask a leak. Keep backend identity and reset commands as observations, not assertions.
- **Rejected:** Close the connection in Kaname after each cancellation to force replacement. The real pool already protects the next borrower, and closing it would add a second cleanup mechanism.
- **Reversal cost:** low.
- **Important:** yes. The clean-state rule governs future upgrades of a shared dependency.
- **Chosen by:** user, conditional on the probe and dependent checks.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Conditional dependency upgrade | Verify 3.7.0 before pinning it | Upgrade on changelog evidence alone | low | yes | user |
| S2 | Roadmap placement | Off-milestone maintenance | Count the upgrade towards M3 | low | no | user |
| S3 | Report fault-test timing | Remove wall-clock races in this change | Keep the baseline test unchanged | low | no | user |
| D1 | Checkout after cancellation | Assert clean state and record backend identity | Force replacement in Kaname | low | yes | user |

## Assumptions

- **A13 (supersedes the archived A13):** After a cancelled or timed-out query ends a Serverpod transaction, the next borrower gets the default read/write mode and no transaction-local marker or session advisory lock from that transaction. The interrupted backend releases the session advisory lock whether the pool resets or replaces that backend. The real 16-connection Serverpod probe observed clean borrower state on both paths with the driver candidate. The final probe also checks release of the exact lock independently of the borrower. The observed 60 s soft cancellation and 75 s hard timeout describe the blocked statement, not a bound on the whole Serverpod session future. Rerun both paths with the final pin. Depends on it: D1 and the archived D2, D3, D9, D19, D23 and D28.

## Carried constraints

- **C1:** Check both the next borrower's state and the release of the interrupted backend's session advisory lock. Do not require a different backend or a particular reset command. Kind: invariant. Destination: doc comment: `server/kaname_server/test/integration/static_data/postgres_connection_probe_test.dart` `_probePooledTimeout`.

## Diagrams

T1 and T4, components and database boundary:

```mermaid
flowchart LR
    S[Serverpod session] -->|Transaction callback| P[postgres pool]
    P -->|Postgres protocol| B[Postgres backend]
```

T3, the observed order of failure, cleanup and the next checkout:

```mermaid
sequenceDiagram
    participant S as Serverpod
    participant P as postgres pool
    participant B as Postgres
    S->>P: Run transaction with blocked statement
    P->>B: CancelRequest
    alt Replies flow
        B-->>P: Query cancelled
        P->>B: Roll back and reset session
    else Replies stay withheld
        P->>P: Hard timeout and close connection
    end
    P-->>S: Failed transaction
    S->>P: Next checkout
    P-->>S: Clean session
```

## State & ownership

| State | Owner (sole writer) | Lifetime | Invalidation or rebuild | Authoritative copy |
|---|---|---|---|---|
| Transaction mode, `SET LOCAL` marker | The transaction through Postgres | One transaction | Transaction end or backend close | Postgres |
| Session advisory lock | The test's borrowed backend through Postgres | Until unlock, reset or backend close | The driver resets a reusable backend or closes it | Postgres `pg_locks` |
| Physical connection eligibility | Driver pool | Checkout to return or close | Driver rejects a broken or non-idle connection | Driver and Postgres transaction status |
| Status generation, waiters and work tokens | Existing Kaname readers and `ReadWorkTokens` | Request or session, plus statement grace for tokens | Cache invalidation, caller deadline or session completion as appropriate | Main isolate |

## Failure & visibility

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Serverpod transaction | Returns query cancellation or times out | Pool resets or replaces the backend before it can serve clean work | The probe does not replay the failed transaction | Session caller; public readers map failure to their existing outcomes |
| Kaname read | Caller or owner deadline fires while PostgreSQL work remains | Return the existing error; hold the work token until session completion and statement grace | Only a later request with its own admission can start another read | RPC or report caller |
| Dependency upgrade | The probe or bounds scenario shows drift | Stop the upgrade and ask the owner | No automatic retry or forced close | Maintainer, through the failing check |

## Resource bounds

| Work | Bound | At the bound | Timeout | At 10x or 100x |
|---|---|---|---|---|
| Status (D2, D3) | One logical read per generation, 256 total waiters | A valid cache hit takes no place. A caller with a place can still join current work; only starting a new read requires a free token. | 5 s caller, 12 s owner, 1 s backend data statements | The same budgets apply. |
| Operation (D9) | One indexed read per admitted call | Return `operationReadBusy` without a token | 2 s owner, 1 s backend data statement | Four operation tokens cap admitted work. |
| Admin (D19) | One job slot and two independent work tokens | Return `adminBusy` when both tokens are held | 5 s admission, rechecked before slot and insert | No extra work while tokens are exhausted. |
| Report (D23) | One logical read, four queued, two work tokens | Return `reportBusy` | 5 s queue, 12 s owner, 10 s backend data statement | Queue and work budgets stay fixed. |
| Pooled work (D28) | Two status, two report, four operation and two admin tokens. The server rejects a pool below 16. | Fail closed when no token of that kind is free. | A token waits for session return and, where applicable, 1 s status/operation or 10 s report grace from the last marked dispatch. Admin has no statement grace. No token depends on a driver checkout or cleanup deadline. | More callers can be refused, but cannot increase these budgets. This does not cap detached work on Postgres. |

The [3.7.0 changelog](https://pub.dev/packages/postgres/changelog#370) also says a query can time out while waiting for a connection and is not sent if still queued. None of the Kaname limits above relies on that timer. The read deadlines, token ownership and refusal outcomes are decided outside it.

## Flow & state gaps

- D2 and D3 still use the same pooled snapshot and cache generation. The reader sets read-only mode and its statement timeout in the transaction (`server/kaname_server/lib/src/static_data/static_data_status_reader.dart:34-45,214-217`). A setting write invalidates the cache in `finally`; an old read can still answer its callers but cannot refill the new generation (`server/kaname_server/lib/src/static_data/static_data_admin_endpoint.dart:110-112`, `server/kaname_server/lib/src/static_data/static_data_status_cache.dart:69-73,91-99`).
- D9's owner can answer before cleanup. The call's timer and the pooled work future are separate (`server/kaname_server/lib/src/static_data/admin_operation_reader.dart:22-47`). D19 likewise takes its own tokens and checks the admission deadline again after lookup, before reservation and before insert (`server/kaname_server/lib/src/static_data/admin_admission.dart:120-124,156-171,226-228`).
- D23 still selects a report only within its stored size limit and finishes its logical slot independently of cleanup (`server/kaname_server/lib/src/static_data/static_data_report_reader.dart:82-93,108-118`). D28 still takes a token at the start and releases it only after the session future completes and any remaining grace expires (`server/kaname_server/lib/src/static_data/read_work_tokens.dart:43-65`). The minimum pool size is checked at startup (`server/kaname_server/lib/server.dart:106-114`).
- The discovery run passed the two named status scenarios and the real report connection-loss scenario. The status tests use gated sessions and an injected clock rather than the driver's timer. The report test cuts the sockets of real reads, holds both work tokens and admits the next read only after grace. No scheduling, cache, admission or restart behavior changes.
- In the report fixture, disable the short SQL and driver deadlines only on the two cut reads and the missing-reply read (`server/kaname_server/test/integration/support/observed_database_session.dart:145-180`). For each attempt, capture its transaction's PID and observe that backend's report statement waiting on the test's table lock. Use one pooled connection so a cut cannot leave a second closed socket unaccounted for. After each cut, await session cleanup before issuing one unrelated query. For the missing reply, release the blocker, observe that the same backend finished the report and wait for the proxy to buffer reply bytes before advancing fake time. Fake time drives report admission, expiration and token grace. Keep the report outcomes, work counts and payload bound. A whole-test timeout guards the database and proxy observations.

## Mechanism ledger

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Clean-state regression on the real pool | Yes | A replacement-only check cannot guard a reused connection. A session advisory lock tests state a rollback cannot clear. | A different driver or Serverpod version changes the contract and needs a new probe. |
| Kaname sends an extra reset or forces close | No | Both observed fault paths delivered a clean borrower without application cleanup. | Dirty state or a broken design point requires an owner decision. |
| Retry failed reads or change admission | No | The app deadlines and work-token limits passed without changing their ownership. | A named bounds scenario fails because of the upgrade. |

## Risks / trade-offs

The A13 integration probe keeps the real driver timers. A direct connection holds the blocking advisory lock. PostgreSQL must report that the interrupted PID is executing the probe statement and waiting on that holder. The proxy must observe the complete [CancelRequest](https://www.postgresql.org/docs/16/protocol-message-formats.html#PROTOCOL-MESSAGE-FORMATS-CANCELREQUEST) for that PID and forward it on the cancellation socket. With replies flowing, Serverpod must receive SQLSTATE `57014`. In the held branch, the direct observer must see the same PID and backend start time report the same statement as `idle in transaction (aborted)`, with the blocker still held and replies gated. The statement has no backend timeout. This transition shows that PostgreSQL processed the cancel and produced the failure; the driver cannot receive it through the gate. Hold the replies until either the 75 s query timeout or the cancellation reply timeout ends the attempt. Then release the replies and acquire the exact session advisory lock from a separate connection before the next pool checkout, and verify the borrower's session defaults. This order prevents cleanup at checkout from masking a lock left behind. Real elapsed times, reset commands and backend identities are observations, not pass criteria. One generous test timeout guards a hung run.

## ADRs

- **In force:** ADR 0012 (`docs/adr/0012-worker-isolate-access.md:13-20`) keeps worker connections outside the main pool. ADR 0018 (`docs/adr/0018-scoped-static-data-administration.md:8-12`) keeps reads public and mutations gated.
- **To record during apply:** None. A13 is a version-specific implementation assumption. This design supersedes it without changing the archived file, the public specifications or an ADR.
