# Groups and capabilities design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Connected Settings, SSO, capability gate, group management, static data, ESI diagnostics and Postgres. |
| T2 State | Yes | Manual groups, grants, membership, delegation and durable first-admin claim. |
| T3 Concurrency | Yes | Transfer, expiry, affiliation updates and group revocation can race with admission. |
| T4 Boundaries | Yes | Additive Postgres migration, deployment policy and new connected RPCs. |
| T5 Volume | Yes | Group and assignment counts can grow; a request must not load a directory. |
| T6 Risk | Yes | Admission to server mutations and private-route aggregates. |

TIER: FULL

## Context

- Exact bearer authentication returns the account ID and exact persisted session ID. The live read joins the signing identity, requires current unblocked membership, checks database UTC expiry and deletes a recognized expired session. Today that path also calculates the signer allowlist bit and maps it to Serverpod admin scope (`server/kaname_server/lib/src/esi/sso_sessions.dart:154-176`, `:219-251`, `:267-290`).
- Ordinary sign-in is distinct from link and scope authorization and commits its session before returning the bearer (`server/kaname_server/lib/src/esi/sso_route.dart:390-436`, `server/kaname_server/lib/src/esi/sso_sessions.dart:364-379`, `:503-527`). A verified transfer sets `wasDetached` and increments the ownership generation (`server/kaname_server/lib/src/esi/sso_sessions.dart:648-667`). Ordinary unlink sets `wasDetached` without changing that generation (`server/kaname_server/lib/src/esi/member_accounts.dart:203-209`). The list parser accepts only positive decimal character IDs and disables a malformed list (`server/kaname_server/lib/src/esi/server_sso.dart:148-161`).
- Alt linking locks character IDs, then affected accounts and the acting session; retirement deletes the standalone account under the same transaction and treats a restrictive foreign key as a link refusal (`server/kaname_server/lib/src/esi/member_accounts.dart:39-59`, `:128-151`). A transfer refresh locks the affected character and account before mutating them (`server/kaname_server/lib/src/esi/sso_sessions.dart:592-610`).
- The state reader takes a caller-owned transaction and derives the strongest state from linked, unblocked characters and observed affiliation. The app does not supply that input to the gate (`server/kaname_server/lib/src/affiliation/member_state_reader.dart:98-136`).
- Static-data job calls start with a scope prefilter and pass a live check into their work admission; the job helper rechecks replays but its final insert currently has no fresh authorization call. Auto-update checks the scope and the exact viewer before its write. The writer takes an advisory transaction lock before examining replay and revision (`server/kaname_server/lib/src/static_data/static_data_admin_endpoint.dart:18-42`, `:53-80`, `server/kaname_server/lib/src/static_data/admin_admission.dart:79-97`, `:119-124`, `:165-171`, `server/kaname_server/lib/src/static_data/auto_update_setting_writer.dart:64-87`). Public status uses an install-wide flag from the SSO allowlist (`server/kaname_server/lib/src/static_data/static_data_access.dart:28-45`, `:71-86`).
- ESI route totals check the scope and signer before consulting the release seal and aggregate cache (`server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart:98-125`). Own-history privacy and the returned receipt fields are separate (`openspec/specs/esi-call-log/spec.md:49-55`, `server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart:59-87`).
- The app currently obtains static-data and ESI totals visibility from `AccountPilot.admin`. The auth decoder requires that boolean even for ordinary sign-in (`app/lib/static_data/logic/admin_session_notifier.dart:31-39`, `:154-167`, `app/lib/esi_sso/logic/call_log.dart:9-19`, `:107-121`, `app/lib/esi_sso/data/account_types.dart:29-46`). The viewer response already carries the account ID as a string (`server/kaname_server/lib/src/esi/sso_route.dart:471-478`).
- Settings already contains both affected sections (`app/lib/settings/ui/settings_screen.dart:53-62`). Its branch has a child route for the static-data report (`app/lib/shell/logic/router.dart:62-84`). The app listens to route and lifecycle changes for foreground Settings (`app/lib/static_data/logic/server_static_data_status_notifier.dart:217-226`, `:239-253`). The shipped proxy skips access logs for private RPC paths (`deploy/Caddyfile:53-56`), and Compose passes the tree, state policy and list into the server (`deploy/compose.yaml:91-102`).
- The roster ingress recognizes HTTP RPC forms and has a server-wide limit before it calls through to Serverpod (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:61-81`). Its authentication path rejects a streamed invocation before bearer lookup (`server/kaname_server/lib/src/esi/sso_route.dart:631-641`).

## Decisions

### D1. Module catalogue and one capability check

- Choice: Each owning server module declares stable IDs. The composition root builds one catalogue and rejects duplicate IDs before listening. `static-data.admin` is assignable to states and manual groups. `access.admin` and `esi.call-log.totals` are reserved for the protected Administrators group. The access module also declares a group-scoped membership operation. The gate accepts a trusted Serverpod session identity plus the declared capability and optional target group. Requested IDs are not permission claims. Keep ESI grants, holder checks and row-privacy predicates independent.
- Implementation: The gate owns the single committed-instant decision for the exact bearer and account. Use one parameterized SQL evaluation against the current session, signing identity and grant rows. Extract/reuse the existing exact-session facts (including expiry and the account-link predicate) from SSO and the ranking expression with its bound policy values from `MemberStateReader`; do not duplicate either rule. SSO still owns expiry deletion, which commits before a denial based on expiry returns. The gate returns allowed, denied or unavailable. For ordinary capabilities, skip the state query if policy cannot grant the requested capability. Summary can resolve multiple registered IDs in the same statement. No authorization cache, module-scope claims or general administrator bypass. Group-admin grants are fixed catalogue entries; a future capability is not implicitly granted. Unknown stored IDs never match.
- Guard: Keep protected effects behind a gate-admitted callback. The gate invokes that callback only after an allow and issues a private-constructor admission value bound to the capability and target. The restricted effect entry points take that value, not a boolean or raw authentication. The access store, static-data RPC admission/replays, auto-update under its writer lock and the ESI totals loader consume it at their owning call sites, without retaining it for a later request. The AST guard extends the existing ownership scan (`tools/kaname_tools/test/esi_call_log_boundary_test.dart:30-49`, `:95-118`): restrict grant/table access and protected work entry points to their owners, and require the protected effect to consume the permit passed by the owning gate callback. A call outside that callback, a nullable/default admission argument, an ignored proof or a legacy scope does not pass. Negative fixtures keep a gate invocation but attempt the effect outside its allowed callback, add a second unguarded entry, and try raw SQL or ORM grant access. Behavioral tests prove each actual deny path does not start work. Classify scheduler-owned static-data maintenance separately; it never uses an RPC principal.
- Rejected: Map dynamic permissions to Serverpod scopes, which would add a second decision source and still require an admission recheck.
- Reversal cost: High. Module callers and deployment policy use the IDs.
- Important: yes (server capability contract).
- Chosen by: agent (Ormy, on the owner's delegation). The roadmap requires one server check and an architecture test; ADR 0003 supplies the module ownership rule.

### D2. Persistent groups and scoped management

- Choice: Use server-only `.spy.yaml` tables for `access_group`, `access_group_member`, `access_group_manager` and `access_group_grant`. Use an optional unique system key on groups, an archive timestamp on ordinary groups, unique `(groupId, accountId)` or `(groupId, capabilityId)` pairs, and reverse account indexes. Reference accounts with restrictive foreign keys. A persisted member or manager assignment is durable product data and prevents standalone absorption. A transfer cannot move or inherit it. Archive the group as in D8; no unarchive or audit-log feature in this change.
- Interface: Use generated `accessControl` RPCs for a viewer summary, keyset-paged manageable groups and assignments, group create/definition edit/archive, requested-state member or manager assignment, and administrator appointment/removal. Model outcomes as fixed typed statuses, not exception messages. All IDs crossing the app use canonical decimal strings to preserve the full database ID on web. A manager can read their group's identifier, label and current member account IDs and edit memberships; only an access administrator can see/edit grants, see/edit managers, change the group's definition or use the protected administrator action. A manager cannot query arbitrary account details. A delegate's membership power includes adding themselves to the group; delegation implies trust to grant the group's ordinary permissions through membership. It does not itself grant those permissions.
- Rejected: Keep groups in deployment config and require a restart for edits. That cannot support the accepted live Settings workflow or the M3 grant-and-revoke walk.
- Reversal cost: Medium.
- Important: yes (storage, lifecycle and delegation).
- Chosen by: agent (Ormy, on the owner's delegation). S2 and S4 require live group management.

### D3. Protected Administrators group

- Choice: The protected row's unique system key is the irreversible first-admin marker. Create it and its first membership in the same transaction as the first eligible ordinary sign-in. No rows are granted by the migration. On conflict only the winning insert can add the bootstrap member. The row cannot be renamed, archived or delegated; only explicit administrator actions can change its membership. An administrator may appoint a second active account before removing the first. An active account for this rule has at least one currently linked, unblocked identity; it need not have an open browser session. Refuse removing the last active administrator. Do not block a verified CCP transfer; if it leaves no active administrator, the one-time marker still stands. Tell operators to appoint a second administrator on a separate account.
- Rejected: Use one account pointer with an atomic handover. This leaves an install without a second administrator if the only signing account is stranded.
- Reversal cost: High after installs persist authority.
- Important: yes (operator authority and recovery boundary).
- Chosen by: user (item 222, event `e6053`), "Administrators group (recommended)".

### D4. Dedicated connected access summary

- Choice: Use a new summary read, not the identity payload, as the app's display authority. The response includes the exact account's registered capabilities and whether it can manage any group, never why another account has access. Request it on entry to Settings or its Access management page, explicit refresh, and after a confirmed group write. A pending or failed refresh exposes no stale privileged views. Fence every read and action by exact connected session, server, and request generation. A denial invalidates presentation for the same viewer without signing out an otherwise-live account. Do not restart or abandon an already submitted public static-data job follow when permission changes. The existing public `adminConfigured` field means connected sign-in is enabled. Keep the existing identity response shape for older clients by always returning `admin: false`; remove all authority and app decoding based on that field. Old clients can still sign in but need the updated app to show controls. A new client talking to an older server provides public reads and ordinary sign-in, with access management unavailable.
- Invalidation: One presentation generation belongs to the exact connected session and server. Starting a summary refresh, recording a protected denial or changing viewer advances it for all privileged consumers. A management result or ESI totals reply must match the generation that started it and a currently allowed view before it can populate the app. Clear current affected data as well as late results. Keep the own-history request epoch and an already submitted public static-data job independent of that privilege generation. A denial from an older viewer cannot advance the new viewer's generation.
- UI: Add a Settings child page, `Access management`, using the existing Settings typography, controls and scrolling column. The sign-in account section exposes a selectable, copyable account ID. On the management page put group selection and paged lists before edit controls. Use the server's roles to expose only allowed actions. An explicit archive/remove confirmation names the group or account; the archive warning says it removes the group's permissions, members and managers. Distinguish loading, no access, unavailable, write not confirmed and saved. Use words as well as color, visible labels and keyboard focus. Keep a single narrow column without horizontal scrolling and test light and dark. Reuse the route/lifecycle signal rather than a timer or background poll. Use `data/` for the plain-Dart client, `logic/` for Riverpod state owners and `ui/` for rendering. Localize app copy with generated localizations. Keep native solo unchanged.
- Rejected: Put capabilities in the sign-in and viewer replies. These replies serve identity and holder flows, and their lifetime does not match admission authority.
- Reversal cost: Medium (wire and client behavior).
- Important: yes (app behavior and public status).
- Chosen by: agent (Ormy, on the owner's delegation). The dedicated read follows D1's separation from session claims and caches.

### D5. Startup state grants

- Choice: `KANAME_STATE_CAPABILITY_GRANTS` accepts comma-separated `member:static-data.admin` and `guest:static-data.admin` style pairs; a given state-ID pair may appear once. Validate length in UTF-8 before parsing, use trimmed entries, and reject blank components, unsupported states, unknown or reserved IDs and duplicates without reporting the raw value. A missing or empty policy grants nothing. Pass it through Compose alongside `KANAME_MEMBER_STATE_RULES`.
- Rejected: A JSON map adds a separate syntax for related startup policy and needs special handling to detect duplicate keys.
- Reversal cost: Medium.
- Important: yes (deployment contract).
- Chosen by: agent (Ormy, on the owner's delegation). Startup policy and the empty default follow S1; pairs match the existing deploy convention.

### D6. Known transfers cannot bootstrap

- Choice: Use the existing verified owner generation, after the ordinary sign-in transaction has processed any owner mismatch. Only a listed current signer with generation zero can claim the unused marker. Do not use prior linkage, stale attempt data, roster main or a client claim as proof. A failed claim based on ineligibility does not deny ordinary sign-in. If the character had no previously observed ownership, Kaname cannot infer a prior transfer and the operator must configure an ID they control.
- Rejected: Honor the configured character ID when its known owner changed before the first claim. That could grant the new owner a previous owner's install authority.
- Reversal cost: High after a claim.
- Important: yes (bootstrap eligibility).
- Chosen by: agent (Ormy, on the owner's delegation). S3 makes the configured ID a one-time invitation, not an authority that follows future owners.

### D7. Order the access check and the effect

- Choice: Before locking or reporting on an input target, use the common gate as a read-only preflight for the operation and group scope. A caller not entitled to target the group gets the same denial for an unrelated existing, missing or contended group or account; do not lock or resolve that account. An allowed preflight never authorizes a write. Lock affected account rows in ascending order, then the acting session, then the target group row. Run the same gate again after the locks, before inspecting target results or writing. The protected row serializes all administrator changes; deletion checks for another active assignment in its statement snapshot under that row lock. If another administrator's transfer commits before that snapshot it does not count. A transfer after admission can still strand the install. Group writes do not lock or edit identity rows. Ordinary bootstrap sign-in locks an existing account before session-row work and uses the unique group insert after verifying the current signer. No path acquires account or session locks after a group row lock, and no external calls run inside these transactions.
- Read and work admission: Evaluate group read authority and its scoped data in one repeatable-read transaction. Static-data job replies follow D9 inside the bounded owner-session work. Recheck the deadline after each await and live access before the final insert. Denial, unavailability or expiry before dispatch releases only the matching provisional reservation and starts no settlement. Change the slot phase and issue the insert without an intervening await. Only a dispatched insert can need uncertain-insert settlement. Auto-update checks the exact session and capability in its write transaction after acquiring the advisory lock, before reading replay or revision state. A denial commits any required expiry deletion and never settles a setting write. ESI totals take a slot within the shared read budget before capability evaluation. The totals sublimit leaves a place for own history. Check access before joining, computing or consulting cached work; the seal and own-history rules do not change. No lock is held for an admitted compute job.
- Rejected: Hold an install-wide authority lock across privileged requests and identity writes. It would tie short revocations to static-data and diagnostics work and conflict with their bounded admission model.
- Reversal cost: Medium.
- Important: yes (admission and revocation ordering).
- Chosen by: agent (Ormy, on the owner's delegation). The live snapshot follows D1, and ordered group actions preserve D3 without changing transfer authority under ADR 0020.

### D8. Archiving removes access assignments

- Choice: Archive an ordinary group by marking its row and deleting every grant, member assignment and manager assignment in the same transaction. Use indexed, set-based deletes under the group lock. An account with no other durable rows can be absorbed after those assignments are removed. A failed archive leaves the previous group and every assignment intact.
- Rejected: Keep hidden assignments after archive. Restrictive FKs would otherwise block future standalone absorption without a way to remove the assignments.
- Reversal cost: Medium.
- Important: yes (account lifecycle and removal of permissions).
- Chosen by: user (item 222, event `e6121`), "Remove them (recommended)".

### D9. Answer busy before static-data insert dispatch

- Choice: Keep the deadline, recovery, token and request checks. After live access is confirmed, select the reply using the current slot phase. A retained row or matching dispatched replay takes precedence; a stale miss can recheck storage within the existing deadline. A new contender gets `admin busy` while the slot is provisional, whether the requested ID or revision matches or differs. After dispatch, keep the existing waiting, outcome-unknown and revision replies. Denial or unavailability returns the same reply as with an empty slot. Token saturation can independently return generic `admin busy` before authorization and carries no job evidence.
- Rejected: Answer from the provisional reservation as though a job were being stored. The final access check can still refuse that reservation without inserting a row.
- Reversal cost: Low.
- Important: yes (what a replay can learn before admission).
- Chosen by: user (item 222, event `e6269`), "One more round (recommended)". This authorizes one additional pre-ship fix round and the narrow amendment to the replay contract.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | State grants | Startup policy, no implicit grant for none | Live editor or ban explicit outside grants | Medium | yes | user |
| S2 | Delegation | Manage memberships in assigned groups | Edit grants and delegation | Medium | yes | user |
| S3 | First admin | One persistent account-bound claim | Permanent character allowlist | High | yes | user |
| S4 | Owner walk | Connected Settings with exact account IDs | RPC-only management | Low | yes | user |
| S5 | ESI route totals | Separate protected capability | Assignable diagnostics | Medium | yes | user |
| D1 | Capability check | Compiled catalogue and one exact live check | Capability scopes | High | yes | agent (Ormy, delegated) |
| D2 | Group authority | Postgres groups and account assignments | Deployment-only groups | Medium | yes | agent (Ormy, delegated) |
| D3 | First administrator | Protected group with safe appointment/removal | Single administrator pointer | High | yes | user |
| D4 | App access | Dedicated live read, no polling | Identity payload carries authority | Medium | yes | agent (Ormy, delegated) |
| D5 | State policy format | Comma-separated state and capability pairs | JSON map | Medium | yes | agent (Ormy, delegated) |
| D6 | Transfer and bootstrap | Known transferred signer is ineligible | Claim by ID after known transfer | High | yes | agent (Ormy, delegated) |
| D7 | Ordering | Snapshot at admission, ordered group writes | Install-wide lock across all work | Medium | yes | agent (Ormy, delegated) |
| D8 | Archive lifecycle | Archive group and clear its assignments atomically | Keep hidden restrictive assignments | Medium | yes | user |
| D9 | Static-data replay | Admin busy while the slot is provisional | Show a waiting job before insert dispatch | Low | yes | user |

## Assumptions

None.

## Carried constraints

- **C1:** A compiled-in module declares each checked capability. One server evaluator checks current account authority and the exact signer. Client hints and session scopes are not authority. Kind: invariant. Destination: ADR 0022.
- **C2:** Account-owned grant rows use restrictive foreign keys. They never accompany a transferred character, and the bootstrap marker never reopens. Kind: invariant. Destination: ADR 0022.
- **C3:** Module permissions do not extend character ESI grants or replace receipt/roster privacy. Route totals are protected independently of static-data authority. Kind: invariant. Destination: ADR 0022.
- **C4:** Group delegates manage membership only. A protected administrator can appoint another eligible account and cannot use removal to leave no active administrator. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Administrator authority stays with its account.
- **C5:** Static-data authorization applies at admission; losing it does not cancel admitted work or close public reads. Kind: invariant. Destination: spec: specs/static-data-admin/spec.md → Requirement: Static-data mutations require an authenticated admin.
- **C6:** Switches of viewer and server fence presentation replies; app permissions remain in memory. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Connected Settings can show and change current access.
- **C7:** No automatic bootstrap reset, no smart groups, no EVE role tokens, and no organisation data sharing through these grants. Kind: deliberate gap. Destination: ADR 0022.
- **C8:** Admission uses a bounded snapshot instead of a lock held across worker execution. Use final authorization before a new operation row; preserve the job's completion model. Kind: rejected alternative. Destination: doc comment: server/kaname_server/lib/src/static_data/admin_admission.dart AdminAdmission.request.

## Diagrams (FULL)

### T1. Components and trust boundary

```mermaid
flowchart LR
  App[Connected Settings] -->|Exact bearer| Entry[RPC entry points]
  subgraph Server[Server main isolate]
    Entry --> Gate[Capability gate]
    Boot[Ordinary SSO sign-in] -->|Bootstrap only| Groups[Group store]
    Gate -->|Allowed| Work[Module work]
    Gate -->|Denied or unavailable| Stop[No protected work]
  end
  Deploy[Startup policy] --> Gate
  Gate -->|Live snapshot| PG[(Postgres)]
  Groups --> PG
```

### T2. Persistent state

```mermaid
erDiagram
  MEMBER_ACCOUNT ||--o{ ACCESS_GROUP_MEMBER : joins
  MEMBER_ACCOUNT ||--o{ ACCESS_GROUP_MANAGER : manages
  ACCESS_GROUP ||--o{ ACCESS_GROUP_MEMBER : includes
  ACCESS_GROUP ||--o{ ACCESS_GROUP_MANAGER : delegates
  ACCESS_GROUP ||--o{ ACCESS_GROUP_GRANT : grants
  ACCESS_GROUP {
    bigint id PK
    string system_key UK "Only protected group has a key"
    timestamp archived_at
  }
```

### T3. Delegation revoked before an edit checks it

```mermaid
sequenceDiagram
  participant A as Administrator
  participant M as Group manager
  participant P as Postgres
  A->>P: Lock account, session, group A
  M->>P: Lock own accounts and session; wait for group A
  A->>P: Delete delegation and commit
  P-->>M: Group A lock acquired
  M->>P: Check exact session and group A delegation
  P-->>M: Denied; no membership write
```

### T4. Read and write contracts

```mermaid
flowchart LR
  CCP[Verified ordinary CCP sign-in] -->|Server-only claim| DB[(Postgres)]
  Rules[Startup grants] --> Gate[Live capability evaluation]
  DB -->|Session, state, group facts| Gate
  Gate -->|Typed own summary| UI[Connected Settings]
  UI -->|Group commands and account IDs| RPC[Access RPC]
  RPC --> Gate
  Gate -->|Authorized change| DB
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Capability declarations | Compiled server module; composition root validates IDs | Process | Deploy new code | Code |
| State-grant policy | Operator | Process | Restart validates new config | Startup environment |
| Effective account grants | No writer | One admission/read | Recompute using current session and inputs | Postgres snapshot plus startup policy |
| Manual group, grants and account assignments | Access-control store | Install until archive; group row remains archived | Transactional edit; archive deletes grants and assignments in the same commit | Postgres |
| Protected group and its assignments | Access-control store; ordinary verified sign-in may make only the initial claim | Database | Row is permanent. Only explicit authorized assignment changes after first claim | Postgres |
| Access summary, pages and pending edits | Connected app notifiers | Current viewer and server only | Drop on denial, session/server change and refresh; reject stale replies | Display only; server rechecks writes |

## Failure & Visibility (FULL)

| Component | Failure | Recovery and retry | Who finds out |
|---|---|---|---|
| Startup catalogue / config | Duplicate or invalid grant declaration | Refuse startup. Correct the named setting or registry and restart. | Operator gets a fixed diagnostic without config data. |
| Bootstrap / ordinary sign-in | Transaction rolls back or commit reply is lost | Atomic sign-in and first membership: no half-bootstrap. Repeat ordinary sign-in after unknown outcome; a committed marker prevents a second claim. | User gets the ordinary sign-in result; exact account summary confirms authority after sign-in. |
| Gate and access store | DB unavailable, lock timeout or unconfirmed write | Reject new work. No unauthorized write reports target lock/existence results. A permitted write can report busy or unconfirmed. Refresh current state before retrying an unconfirmed write. Membership and delegation use requested-state operations. Do not retry create automatically. | Connected user sees typed failure; no exception text, account details or grants in public diagnostics. |
| Static-data / ESI | Revocation or inability to confirm access | No new admitted work. Preserve submitted job follow and public reads. ESI does not return cached totals to a later denied request. | The relevant section shows denial or unavailability. |
| Client access view | Network failure, stale response or unsupported server | No privileged controls, public status stays available. Re-enter or refresh authorized Settings. A stale reply cannot sign the user back in or reauthorize. | Viewer sees unavailable or no access. |
| Last active admin transfers | No signer remains on an account with authority | No automatic reset and no move to new owner. Appoint a second admin on a separate account before this can happen. | Deployment guide names the risk and upgrade order. |

## Resource Bounds (FULL)

| Resource | Bound and behavior | Timeout | At 10x / 100x |
|---|---|---|---|
| Startup grants and IDs | 16 KiB UTF-8 startup policy; positive canonical decimal database IDs cross as strings. Unknown IDs and invalid values are refused. | No I/O in parser. | Work depends on capped input, not member count. |
| Catalogue and capability reply | Registry count is compiled in; grant lookup asks only for the registered keys it checks. No process cache of account decisions. | Existing call budgets; access RPC SQL bounds below. | Indexed lookups start from the exact session, account and group, not install-wide account enumeration. |
| HTTP access work | Four active `accessControl` HTTP RPCs per install, from before body intake and Serverpod auth through request settlement. Match bare and decoded method forms. A full slot set returns HTTP 429 `busy` without database work. Reject stream authentication for this HTTP-only endpoint. | Read a bounded 8 KiB request envelope under a 10 s body deadline, without forwarding partial data. Retain the slot until the request really settles. | Excess concurrent requests do not create database work. No queue. |
| Group RPC | One bounded page of at most 50 groups or assignments, index-backed cursor. A write accepts one group definition or a single account edge; group names at most 80 Unicode scalar values, grant list at most catalogue size. | Existing proxy and Serverpod ceilings; set local lock timeout to 1 s and local statement timeout to 5 s for access reads/writes. | Add pages, not response size or retained app rows. No data-dependent per-row RPC. |
| Archive cleanup | One group at a time; indexed set-based deletes, no materialized membership list | Same transaction statement limit; a failed delete rolls back archive | Work grows with that group's own assignments only; a timeout leaves it active. |
| Group transaction | At most two account locks, the acting session and one target group row. No queue or external work. A conflicting lock can fail without a write. | Same local limits. | A busy group can refuse mutations without keeping the database open indefinitely or blocking other groups. |
| Existing consumers | Static-data keeps its work tokens and admission deadline. ESI keeps one read per account and four per server across own history and totals. No more than three of the four can be totals requests, including their capability checks. A fourth totals request returns `busy` before a capability query, seal read or cache access. | Existing deadlines continue. | No new data buffers or caches; totals cannot use the last overall slot. |
| Connected app | One current summary and page per open view; at most one action or same-view refresh in flight. Obsolete replies cannot populate a new view. | Same current-origin request bound as the connected settings client. | Rendering and retained data stay bounded by one page. |

## Flow & State Gaps (FULL)

- **Upgrade:** Start from the additive migration; do not infer a grant from existing sessions or the environment alone. The operator signs in again once to bootstrap. An earlier unexpired bearer keeps its signer and uses the current account's grants after bootstrap. Remove the old authority from Serverpod auth and all protected paths together.
- **Grant removed while a bearer is live:** The next admission sees the removal if it committed before the capability snapshot. A state grant or another active group can still grant the same capability. Changing the account's main does not change module authority or the signer used for ESI.
- **Write not confirmed:** Do not portray it as rolled back or saved. Refresh the relevant group/member page; a temporary denial or failure cannot restore an older allowed view. Do not auto-replay a mutation.
- **Transfer and absorption:** Verified CCP transfer revokes signer sessions but never moves durable grants. Account deletion for standalone absorption and a new assignment serialize through the same account row. If the assignment commits first, the restrictive FK refuses absorption and the original account and sessions stay intact. If retirement commits first, the old ID cannot acquire an edge. No copying to the absorbing/new account.
- **Static-data replay:** Deny a new request or replay without capability. After live access is confirmed, a contender for a provisional slot receives `admin busy` without waiting, started or completed operation evidence. Once insert dispatch starts, the existing confirmation, revision and settlement rules apply. Losing authority does not cancel admitted work. The public operation read stays available.
- **Proxy and authorization:** New access RPCs take the existing origin validation and bearer path. Add both bare and method paths to the proxy's private log matcher and the existing server privacy guard. Do not log account/group command bodies, access decisions with full IDs, or bearer data.
- **Scheduled work:** The bearer check gates operator work, not the scheduler's own daily check and maintenance. Neither static-data access nor ESI totals grant access to another account's roster or individual receipts.

## Mechanism Ledger (FULL)

| Mechanism | Build? | Reason | Evidence that would change the call |
|---|---|---|---|
| Live admission and AST ownership tests | Yes | Both current admin consumers rely on a coarse scope; moving them independently risks a bypass. | None in M3. |
| Restricted relational assignments and protected unique key | Yes | Concurrent first sign-ins and account retirement require persistent integrity. | None in M3. |
| Group row lock | Yes | Without it, an edit can use manager authority concurrently with a completed revocation, or two admin removals can each see the other. | A design that proves the same write ordering without it. |
| Access RPC ingress bound | Yes | Waiting lock transactions and bearer lookups can otherwise use the shared database pool before work admission. | A lower-layer request cap that guarantees the same isolation. |
| Cache or push capability authority | No | The server must read current authority; Settings can refresh on entry or request. | Measured need for push UX, still without using it for admission. |
| Directory, unarchive, general audit, reseed | No | Not needed for M3 or the owner walk. A reseed could restore an old owner's authority. | Separate approved requirements for account discovery, retention, or recovery. |

## Risks / Trade-offs

- Giving a delegate membership control gives them power to assign that group's ordinary grants. The group editor makes that clear; it never offers protected privileges as ordinary grants.
- A single active administrator can lose all signers to transfer. Keep a second separate administrator; do not override the transfer or replay bootstrap.
- Without polling, another client's open page may not show permission changes until re-entry, refresh or a denied request. The server admission is always current.
- No policy or data-path duplication: derive state in the server, keep group and session data in Postgres, and keep only presentation hints in the app.

## ADRs

- **In force, constraining this change:** ADRs 0001, 0003, 0005, 0006, 0009, 0010, 0018, 0020 and 0021. Static-data no-key, public-read and admitted-job rules from ADR 0018 carry forward. Its interim admin scope and signer allowlist are superseded. ADR 0020's character-bound ESI grants and transfer rules remain in force; any references there to interim admin access are replaced by the account-capability decision.
- **To record during apply:** ADR 0022, Account capabilities and group authority, supersedes ADR 0018 and qualifies ADRs 0020 and 0021 for module grants. Update the in-force index and the main-isolate/state ownership rows in `openspec/architecture.md`.
