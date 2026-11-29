# Member states design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Install policy, Postgres state read, roster RPC and connected Settings. |
| T2 State | Yes | Each read can produce member, guest or none from the authoritative inputs. No stored result. |
| T3 Concurrency | Yes | Affiliation and account writes can commit while a roster read is in flight. |
| T4 Boundaries | Yes | Startup environment and an additive roster wire contract. |
| T5 Volume | Yes | A single account can exceed one roster page. |
| T6 Risk | Yes | State will feed authorization later; roster data crosses a live session's privacy scope. |

TIER: FULL

## Context

- `KanameServerpod` reads its tree at construction (`server/kaname_server/lib/src/kaname_serverpod.dart:9-18`); production constructs it before calling `serve` (`server/kaname_server/lib/server.dart:33-46`). Tree flavours use exact corporation or alliance IDs (`server/kaname_server/lib/src/affiliation/org_tree_config.dart:12-34,39-50`). Compose passes the declaration to the server (`deploy/compose.yaml:93`).
- The affiliation adapter writes only greater lookup orders and joins against existing identities (`server/kaname_server/lib/src/affiliation/affiliation_store.dart:101-114`). The observation has a unique identity ID and nullable alliance (`server/kaname_server/lib/src/affiliation/character_affiliation_row.spy.yaml:6-14`). The identity table indexes account ID and character ID (`server/kaname_server/lib/src/esi/sso_identity_row.spy.yaml:19-21`).
- The job allocates lookup order before submission and samples the observation time only when the reply returns (`packages/kaname_core/lib/src/affiliation_job.dart:150-165`). A later completion from a lower-order lookup therefore does not update the stored row (upsert above).
- Authentication resolves the bearer digest to an exact session and account (`server/kaname_server/lib/src/esi/sso_sessions.dart:154-176,248-251`). The roster rejects overlapping reads for one account and rechecks that exact session and account inside a repeatable-read transaction (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:20-46,80-89`). The recheck enforces expiry and the signer's current, unblocked membership (`server/kaname_server/lib/src/esi/sso_sessions.dart:219-230,244-251,267-272`). The roster caps pages at 50 and keeps main and signer outside the page (`server/kaname_server/lib/src/esi/member_roster_endpoint.dart:47-79`).
- The roster notifier holds one page, fences replies on viewer and membership changes, and refreshes from page one (`app/lib/esi_sso/logic/member_roster.dart:60-93,102-129`). Settings already has the roster, character actions and a refresh button (`app/lib/esi_sso/ui/member_roster_panel.dart:35-80,104-126`).

## Decisions

### D1. Rules in startup configuration

- **Choice:** Parse `KANAME_MEMBER_STATE_RULES` once, alongside the tree, before listening. The value is optional and at most 16 KiB. Use comma-separated `tree=<state>`, `corporation:<id>=<state>` and `alliance:<id>=<state>` entries. Use the same positive decimal ID domain as the tree. Reject malformed and duplicate selectors, including numerically equal IDs spelled differently. Unset or empty means no rules. Pass the variable through Compose and give a working example in the deployment guide.
- **Rejected:** A mounted policy file would add local file setup, permissions and a container mount for three selector forms.
- **Reversal cost:** Medium.
- **Important:** yes (deploy-time format and failure behavior).
- **Chosen by:** user.

### D2. Precedence and the tree limit

- **Choice:** Apply the first match in the S2 precedence order. If it says member but the character is outside the tree, return none without falling through. With no tree configured, no character is inside; an exact guest rule can still match. A known absence of alliance never matches an alliance selector.
- **Rejected:** Try lower-priority rules after a disallowed member or suppress every rule if the tree is unset. The former can give a guest state the winning rule did not assign; the latter makes exact guest rules depend on unrelated tree settings.
- **Reversal cost:** Medium.
- **Important:** yes (changes the computed state).
- **Chosen by:** user.

### D3. Time of the stored observation

- **Choice:** Use the committed observation that won by lookup order. Failure, omission, and transfer do not age out or erase public affiliation. A character with no observation contributes none. Settings labels the stored row's timestamp “Affiliation observed”. A lower-order response that completes later replaces neither the IDs nor the timestamp. Leave refresh cadence and the scheduler unchanged.
- **Rejected:** Track the time of the most recently completed response separately. A superseded reply could then make an older observation look newer. Do not expire observations on a timer: CCP or scheduler outages would demote members without evidence that they left.
- **Reversal cost:** Medium.
- **Important:** yes (user-visible freshness and future capability inputs).
- **Chosen by:** user.

### D4. Derive in Postgres on read

- **Choice:** Aggregate the strongest state in Postgres in one parameterized query over current unblocked identities of one account joined to existing observations. Compute the winning rank once for each contributing row; apply the tree limit before taking `MAX`. Bind startup policy as query data, never SQL text. Return one scalar; no cache, new table, migration, or writes from the reader. Reuse this server reader when a future change checks capabilities; record the boundary in ADR 0021. The current change does not check or grant capabilities.
- **Rejected:** Materialize account state on every rule, affiliation and link write. A missed refresh, unlink, transfer or startup path could then leave an outdated grant behind. Reading and filtering a full account roster in Dart would also grow application memory with account size.
- **Reversal cost:** Medium.
- **Important:** yes (authority used by future changes).
- **Chosen by:** user.

### D5. Own-roster privacy scope

- **Choice:** Classify both the observations and derived account state as account roster affiliation data under ADR 0006. One data-access operation rechecks the exact session and scopes both fields to the resulting account. It is the only outbound read for this data class. Admin status cannot widen the scope. A focused architecture test, following the existing AST-based storage guard (`tools/kaname_tools/test/esi_call_log_boundary_test.dart:30-54,59-68`), forbids new production access to the raw observation store or trusted state reader outside their named owners.
- **Rejected:** Scope only the row list in the endpoint and let it read a scalar by a separate account ID. This can produce correctly scoped rows paired with another account's state. Do not introduce general M4 sharing or consent for an own-account read.
- **Reversal cost:** Medium.
- **Important:** yes (outbound privacy and future consumers).
- **Chosen by:** user.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Admin rules | Deployment configuration on restart | Live in-app editor | Medium | yes | user |
| S2 | Matching | Exact corporation, exact alliance, optional in-tree rule | Implicit in-tree membership | Medium | yes | user |
| S3 | Account state | Strongest linked, unblocked character | Main only | Medium | yes | user |
| S4 | Member view | Existing connected Settings roster | Server-only with delayed display | Low | yes | user |
| D1 | Format | Bounded environment value, strict startup validation | Mounted policy file | Medium | yes | user |
| D2 | Tree limit | Outside member gives none; exact guest can apply without a tree | Fall-through or disable all rules without a tree | Medium | yes | user |
| D3 | Freshness | Winning observation and its recorded time | Separate completion time or expiry | Medium | yes | user |
| D4 | Authority | Read-time Postgres derivation | Persist and maintain derived state | Medium | yes | user |
| D5 | Privacy | One exact-session own-account read for both fields, with a bypass check | Independent row and state delivery | Medium | yes | user |

## Assumptions

None.

## Carried constraints

- **C1:** Member state is an input for later server authorization, never a session claim or client grant. Derive it from authoritative account links, unblocked identities, public observations and startup policy. Kind: invariant. Destination: ADR 0021.
- **C2:** Failed or omitted lookups and verified owner transfer do not invalidate a valid public observation. Current linkage determines which account can use it. Kind: invariant. Destination: ADR 0021.
- **C3:** The account roster affiliation data class includes both new fields. Only the exact live session's account can receive them; admin status does not widen the scope. Guard the data-access path with an architecture test. Kind: invariant. Destination: spec: specs/member-accounts/spec.md → Requirement: Own account state and affiliation share a roster snapshot.
- **C4:** Determine the full account state in the same snapshot as its roster reply, not from page rows or a client cache. Kind: invariant. Destination: ADR 0021.
- **C5:** Keep current signer authority, token holders, static-data administration and capabilities unchanged here. Kind: deliberate gap. Destination: ADR 0021.

## Diagrams (FULL)

### Components (T1)

```mermaid
flowchart LR
  Admin[Install administrator] -->|Startup configuration| Server[Kaname server]
  ESI[Existing affiliation job] -->|Valid observations| DB[(Postgres)]
  Server -->|State and scoped roster reads| DB
  Settings[Connected ESI Settings] -->|Live viewer roster| Server
```

### Derived states (T2)

```mermaid
flowchart TD
  Read[Read current account] --> Rank[Rank linked unblocked characters]
  Rank --> Best{Highest eligible rank}
  Best -->|Member| Member[Member]
  Best -->|Guest| Guest[Guest]
  Best -->|None or no contributor| None[None]
```

### Concurrent commits (T3)

```mermaid
sequenceDiagram
  participant R as Roster read
  participant P as Postgres
  participant W as Affiliation job or identity writer
  R->>P: Start repeatable-read snapshot and recheck viewer
  W->>P: Commit new observation or membership
  R->>P: Derive state and read scoped page in original snapshot
  P-->>R: State and page from the same snapshot
  R->>P: Next read opens a new snapshot
  P-->>R: State and page reflect committed change
```

### Wire contract (T4)

```mermaid
flowchart LR
  Rows[Own account identity IDs] --> Join[Scoped roster projection]
  Obs[Public affiliation observations] --> Join
  State[Derived account state] --> Reply[Generated roster reply]
  Join --> Reply
  Reply --> View[Localized member view]
```

## State & Ownership (FULL)

| State | Sole writer | Lifetime | Invalidation / rebuild | Authority |
|---|---|---|---|---|
| Tree and rules | Install administrator; constructor validates and binds the immutable policy to the pod | One process | Restart with a complete valid config | Deployment environment |
| Observations | Existing affiliation adapter | Until replacement or identity deletion | Higher valid lookup order replaces the row | `character_affiliation` |
| Membership and blocked status | Existing identity transactions | Until identity change | Existing link, unlink, block or verified transfer semantics | `esi_identity` |
| Account state | No stored copy; server reader computes it | One read snapshot | Read again after a change | Policy and Postgres inputs |
| Roster presentation | Existing roster notifier | Visible connected Settings | Current refresh and viewer/membership fences | Latest accepted server reply, presentation only |

## Failure & Visibility (FULL)

| Component | Failure and effect | Recovery / retry | Who finds out |
|---|---|---|---|
| Rule parser | Invalid explicit configuration stops startup, with no policy in service | Fix the named setting and restart; error omits raw input | Install administrator |
| Affiliation job | Failed, omitted, invalid or superseded response does not replace a valid observation | Existing next scheduled lookup; no new retry | Existing job diagnostics; member can see the observation time |
| Snapshot reader | Invalid or expired viewer, database failure, or exceeded statement budget returns no state, affiliation or partial page | Existing denied or unavailable path; retry a fresh read after recovery | Member via existing roster feedback; no synthetic `none` on failure |
| Roster display | A reply finishes after sign-out, origin change or a local mutation invalidates it | Existing notifier discards it | Member sees only current viewer's page |

## Resource Bounds (FULL)

| Resource | Bound and behavior | At 10x / 100x |
|---|---|---|
| Startup policy | The rule input is bounded by D1; validate before tokenizing. Pre-encode rule and coalition maps once per pod; pass them as bound JSONB objects keyed by decimal IDs. The existing tree parser has no separate coalition size limit (`server/kaname_server/lib/src/affiliation/org_tree_config.dart:65-72`); coalition payload size is linear in the IDs the deployment environment accepts. | The rule size stays capped. Coalition transmission and JSONB parsing grow with the configured coalition, not with the number of identities. |
| State query | One account-filtered aggregate over unblocked identities with observations. PostgreSQL can use the existing account and observation indexes (Context). Return one scalar. Each contributing row does keyed lookups in the rule maps and, for a coalition, one keyed membership test instead of scanning the coalition list. Reuse the existing 10-second per-statement budget set in the roster transaction (`server/kaname_server/lib/src/esi/sso_sessions.dart:152`). | At worst one account contains all 2,000 characters at the current target (`openspec/architecture.md:102`), 20,000 or 200,000 at larger sizes. The policy is bound once per aggregate, not once per identity. Budget failure returns unavailable; there is no completion promise above the target. |
| Page projection | Read affiliation for only the roles and current page, at most 52 unique IDs, in one batched query scoped by account. Never query per row. Reuse the existing page and admission limits in the `member-accounts` spec. | No growth in payload or app memory; the member requests subsequent pages. |

## Flow & State Gaps (FULL)

- Parse immutable policy in the production Serverpod composition, regardless of whether SSO or the affiliation worker is enabled. The account-state reader takes an existing transaction and a trusted account ID; it never trusts a client state or account ID. Keep all query parameters bound. If policy has no effect, no state lookup is needed.
- The viewer-scoped roster store rechecks the exact session ID and account in the existing transaction. It uses only the resulting viewer's account for both the full state and the bounded affiliation query. No caller can pass an account ID independent of that session or use an admin exception. Read main, signer, page, affiliation and state from one snapshot. A later snapshot can differ; paging does not pin a cross-request version.
- Use nullable additions to the existing generated reply: an account `MemberState` and a per-character observation with decimal-string corporation and alliance IDs and a UTC observation timestamp. A successful new-server reply always includes account state. A null account state from an older server does not mean none; the app keeps the main, signer and rows without the new labels. In a new-server reply, a missing observation means unknown, while an observation without an alliance means no alliance. Do not resolve organisation names or add an ESI call for the view.
- Put the labelled account state under the roster heading and the affiliation with each character, in localized text that wraps. On pages where the main or signer has no listed row, show that character's affiliation or the same unknown-affiliation label with the role. Show the stored time using the D3 label and the member's locale. Keep the existing Ember styles and actions. Existing refresh or page navigation gets a new server snapshot; there is no new timer, stream, data store or polling loop. Local membership mutations already fence old replies through the roster notifier (Context).
- An admitted read may finish from a snapshot before a concurrent update. A request starting after unlink, transfer, or a successful affiliation update uses the committed state. Public affiliation can still be reused after the new owner signs in; the read does not return private records or revive any revoked session.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Reason | Evidence that would change the call |
|---|---|---|---|
| Strict bounded startup rules | Yes | Partial policy can assign the wrong state without warning. | A different owner-approved policy management contract. |
| One account-filtered scalar state read per snapshot | Yes | Reducing state from one display page can demote a member whose qualifying alt is on another page. | A measured sustained cost at supported volume may justify revisiting storage. |
| Own-account bounded affiliation query in the same snapshot | Yes | Per-ID or unscoped reads can race membership or disclose another account's observations. | None while roster fields are per character. |
| Focused outbound privacy boundary check | Yes | A new call to the unscoped sources could bypass the exact-session scope. Check raw observation storage and reader references, allowing only the existing ingestion owner and the new internal read and composition owners. | Update the allowed owners when an approved change adds a scoped consumer. |
| Materialized state, new worker, TTL, or write hook | No | The committed inputs and repeatable read are enough. A second copy could lag. | An owner-approved freshness contract or observed read cost that the query cannot meet. |
| New route, editor or public directory | No | Deployment rules and the existing connected roster cover the brief. | A later approved change with a distinct access requirement. |

## Risks / Trade-offs

- A CCP outage leaves state based on an old observation. Show the stored observation time and take the next successful lookup, per D3.
- A very large account could hit the statement budget. Return unavailable rather than a state derived from an incomplete roster.

## ADRs

- **In force, constraining this change:** 0003, 0005, 0006, 0009, 0010, 0017, 0018, 0020.
- **To record during apply:** ADR 0021, member-state authority and read-time derivation. No supersession.
