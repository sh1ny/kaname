# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Corp joins the area registry, access controller and access endpoint. See Context, shell and server. |
| T2 State | Yes | The assignment rows need character provenance. The viewer can be checking, admitted, refused or unable to confirm. |
| T3 Concurrency | Yes | Search responses can arrive out of order. An account link, session or delegation can change while Add waits. |
| T4 Boundaries | Yes | The app and server exchange new group results and selections. Existing assignments need a migration. |
| T5 Volume | Yes | Group and people lists grow independently. Searches can span all registered names. |
| T6 Risk | Yes | An overbroad read would expose character relationships. A stale selection could give another account administrator rights. |

TIER: FULL

## Context

Scope and attribution are in `proposal.md`. Source locations below refer to the branch base `e6bc565`. Server paths starting at `src/` are relative to `server/kaname_server/lib/`.

- Shell: Corp already has a built-in position. The registry looks up literal paths and rejects route parameters (`app/lib/shell/logic/area_registry.dart:55-59,487-519`). The router waits for the sign-in gate before redirecting Settings addresses and builds one branch per area (`app/lib/shell/logic/router.dart:70-104,137-164`). Settings registers access management and the frame groups it separately (`app/lib/settings/settings_module.dart:113-124`, `app/lib/shell/ui/app_frame.dart:309-330`).
- Session: the no-access gate reads the connected pilot's standing (`app/lib/esi_sso/logic/session_gate.dart:93-97`). Checking the credential and reloading the viewer are distinct operations (`app/lib/esi_sso/logic/account.dart:1137-1163,1230-1255`). The frame already ties the access client to the configured secure origin and current credential and checks the generation of a reply (`app/lib/access_control/logic/connected_access.dart:26-39,223-267`). The account panel and the no-access page both use the copy control (`app/lib/esi_sso/ui/account_access.dart:220`, `app/lib/esi_sso/ui/gate_page.dart:311`).
- Server: the access endpoint lists account numbers, accepts them for changes and replaces a name and its grants together (`src/access_control/access_control_endpoint.dart:34-55,61-94`). The summary separates management from ordinary grants (`src/access_control/access_group_store.dart:45-55`). Delegation with no group selected means *some* group, not every group (`src/access_control/capability_gate.dart:340-345`). Read transactions use repeatable read. Writes check permission before resolving a target and again after locking (`src/access_control/access_group_store.dart:295-302,420-435,441-478`).
- Data: both assignment kinds use the pair of group and account (`src/access_control/access_group_member_row.spy.yaml:5-13`, `src/access_control/access_group_manager_row.spy.yaml:5-13`). The identity row has a unique character number, a name without that constraint, a nullable account and an ownership generation (`src/esi/sso_identity_row.spy.yaml:6-13`). A main is an identity of that account (`src/esi/member_roster_store.dart:334-341`). The state reader derives rank from unblocked linked characters (`src/affiliation/member_state_reader.dart:218-253`). The last-admin check also looks for an unblocked linked character, not a session (`src/access_control/access_group_store.dart:248-270`).
- Enforcement: the architecture tests constrain grant storage and admitted effects (`tools/kaname_tools/test/capability_boundary_test.dart:9-36`) and the callers of the rank query (`tools/kaname_tools/test/esi_call_log_boundary_test.dart:99-121`). Extend their positive and negative cases with the new operations. Do not give the app or endpoint a general-purpose roster read.

## Decisions

### D1: Register one Corp destination and keep the selected group addressable

- **Choice:** Register `/corp/access` in the built-in Corp area and use `?group=<group key>` for detail. Resolve `/settings/access` after sign-in by replacing only its path. Keep other query parameters and fragments. While signed out, classify both paths as Corp without resolving the group. Opening a group adds a history entry. Back returns to the list. A malformed or repeated group key cannot select a different group. Group keys identify groups only, never people.
- **Rejected:** A parameterized page per group conflicts with the registry's literal paths. A widget-only selection loses the group on reload.
- **Reversal cost:** medium, because bookmarks survive upgrades.
- **Important:** yes, binds the navigation contract.
- **Chosen by:** agent (implementation)

Use the confirmed management flag for Corp navigation, drawer, palette, area activation and direct entry. Keep Admin's per-page tests independent. Replace the Settings-only grouping and retry notice rather than hiding them by role. Recheck on protected entry, a change of group, an explicit check, a return to visibility and a reported access change. Ignore a fragment or unrelated query change. Do not authorize a group from the navigation flag. Keep the start destination and standalone Settings behavior.

During a same-viewer recheck carry the previous management flag for navigation labels only, alongside the previous Admin grants (`app/lib/shell/logic/area_visibility.dart:24-46`, `app/lib/access_control/logic/connected_access.dart:66-70,188-194`). Keep Corp selected but withhold protected content, palette offers and actions. Clear those labels on a changed session or origin, refusal or unavailable result.

### D2: Separate viewer authority from page and request state

- **Choice:** Keep the frame controller responsible for the live summary. A Corp notifier owns a view for one origin, credential, summary generation, group and viewer role. It owns independent member and manager sections, the current search and the pending action. Keep server calls and typed result conversion in plain Dart under `data/`, providers only in `logic/` and focus and layout in `ui/`. Use the account notifier's viewer refresh for Check again and for a possible loss of standing, on web and native.
- **Rejected:** Keeping the former assignment review in the frame would let a selection outlive its group. Refreshing only the access summary cannot open a gate that uses the account's standing.
- **Reversal cost:** medium
- **Important:** yes, determines when user data disappears.
- **Chosen by:** agent (implementation)

Check the captured view and request generation after every await, including dialogs, delayed search, page loads, write completion, account refresh, retry, focus moves and announcements. On invalidation remove protected children, overlay routes, in-memory images associated with rows, fields, timers and semantics together. A retained branch cannot keep live controls. Re-entering starts from a fresh read. During a write clear previous offers on invalidation, not on a mere rebuild. After a successful or uncertain write, refresh the frame. Carry only the pending operation and its scoped references across that refresh for the same viewer and target. Rebuild names from a fresh authorized read before restoring any feedback. Never carry the previous admin view into a delegate view.

Check again shares one pending refresh. Capture origin, credential, account epoch and check generation. Sign out and a permitted desktop Return remain usable and take precedence. An ended session follows the existing session recovery rules. A failed refresh leaves the previous no-access page visible. Only a fresh confirmed result can open the retained address, subject to that destination's own gate. Show the signing character, not the current main. Format a negative answer at the device's local time of completion. Remove the ID control from both callers, its clipboard logic, feedback and strings.

Each access check has one ten-second deadline covering the first request, the busy delay and the retry. Override the access client's 15-second factory default (`app/lib/esi_sso/data/credential_client.dart:34-39`). Enforce the remaining budget across both attempts, not just connection setup. Cancel the delay or pending request on expiry and discard late replies. Drive the deadline and delay from the same injectable clock.

### D3: Authorize at the read that selects the response shape

- **Choice:** Keep group operations on the HTTP-only access endpoint, with distinct new method names for the replacement group protocol. Keep summary, policy and affiliation reads separate. Derive admin or delegate from the live session for each request. Require the exact group and assignment kind for every operation below the group index. Project the permitted data in the store, before serialization. Use a typed status for a denial, unavailable authority, a missing group, an invalid choice, a temporary refusal and an uncertain write.
- **Rejected:** Filtering an admin response in Flutter would send private relationships to managers. Keeping the old ID writers would bypass the new selection checks.
- **Reversal cost:** high, because endpoint names and wire types change.
- **Important:** yes, binds the client contract and privacy rules.
- **Chosen by:** agent (implementation)

| Request | Access administrator | Delegated manager |
|---|---|---|
| Group index | Protected first, then active ordinary groups, actions and member counts | Join only active delegations for the current account. No other counts or grants. |
| Detail and lists | Selected group, rights, role counts and rows. Ordinary members and managers separately. Protected members as administrators only. | Only own ordinary group and its members. One refusal for missing, archived and unauthorized. |
| Search, Add, Check and Remove | Selected ordinary member or manager role, or protected administrator role | Selected ordinary membership only, exact-name search only |
| Create, rename, set one right and archive | Ordinary groups only | Deny before resolving a target |

Select the reader and data in one repeatable-read snapshot. Only the index may use a group-independent membership grant. Check the protected row by its system key, never its label. Do not silently downgrade a pending admin action to a manager action. Bind a cursor or selection to the observed role and reject a mismatch. A denied or changed role makes the app discard the entire protected view and refresh. A delegate still entitled elsewhere gets the indistinguishable group refusal. No global existence check precedes authorization.

Use separate generated results for privileged and restricted rows. The manager query never selects another character as a fallback. Send only the authorized display name, portrait reference, role-appropriate assignment indicator, list-local duplicate label, own-row marker where needed and opaque action references. Never return another account number. Keep the viewer's own session binding internal to authentication and summary validation. Use the existing portrait source (`app/lib/esi_sso/data/account_picture.dart:31`) only for the character shown. A missing image gives the generic picture. Do not put an ID in text, alt text, tooltips, feedback or the clipboard.

On web use a dedicated no-store portrait fetch for Corp. The ordinary picture transport does not specify a browser cache mode (`app/lib/esi_sso/data/account_picture.dart:26-38`). Keep its fixed public URL, size limit and deadline, omit credentials and referrers, disallow redirects and use browser request cache mode `no-store`. Never fall back to a cacheable image request. On failure use the generic picture. Keep encoded bytes and decoded frames in the current view only. Bypass Flutter's shared image cache on every platform, including for previously fetched images. Dispose frames and discard late decodes when a row leaves the view or loses authority. Test cache isolation and invalidation on native and web, and the request cache mode in the browser. Native keeps the existing bounded in-memory transport.

For each list project the permitted display names first, restricted to one group and one assignment kind. For non-null names compute `count(*)` and `row_number()` partitioned by folded display name, with assignment key ordering for the position, before cursor filtering or limiting. Omit both fields for unnamed and unique rows. Return the same label for a pinned row outside the visible page. Refresh the affected list and its numbering after a change. The manager's partition never touches names outside the displayed membership projection. Neither a search number nor a list number identifies the target of an operation.

The designer clarified the headings and failure states during implementation. For an ordinary group use its own totals, not names or lengths of loaded pages. Show members and managers to admins, only members to delegates. A section gets its own count only after its rows arrive. Use "Neither member nor guest" for the outside state throughout Corp. It needs no organisation lookup. The personal account label stays unchanged.

Use "Group" for an authorized detail until its name arrives. Only a direct selection from the current list may carry a name through that read. Do not retain it in a bookmark, browser history or after a viewer or rights change. A failed detail read exposes no controls. A failed section leaves Add and the other sections usable. Announce loading once and alert on failure. Keep focus on Try again during retry and move it to the matching heading on success.

Use the group's own counts and grants for archive. Omit inapplicable consequences. For an admin removing a named person, use the displayed account state for the conditional loss-of-entry warning. Do not show that warning for an empty account or an ordinary membership that grants nothing. Removing a manager need not end membership. A manager removing a member always gets the same general warning regardless of state or grants. For missing names, keep the same restricted description in the row, question and follow-up. For duplicates repeat the selected portrait and second line in the question, the accessible label and any unresolved result. Discard these descriptions on authority change.

For admins, join the main back to its account. Derive rank with the existing bound account expression, only for the limited candidates. Keep the expression behind the admitted admin projection, with no raw affiliation access by group code. Distinguish no character from a blocked signer. An account without a character remains removable. A protected list counts accounts able to sign in independently of which page is loaded. A delegate never receives the distinction between an old assignment, a departed character and an empty account.

### D4: Keep assignment provenance separate from authority

- **Choice:** Add nullable `addedIdentityId` to both server-only assignment tables. Reference the identity, allowing its deletion to clear only the reference. Keep account and group keys and uniqueness unchanged. Leave old rows null. On a new insert record the exact selected identity, including on an administrator appointment. Record the proven signer on a new bootstrap claim. In a manager read join the recorded identity only when its current account matches the assignment. Order unnamed rows last by assignment key.
- **Rejected:** Backfilling the current main invents a relationship and can reveal an alt. Keying the assignment by character would give a subsequent owner the previous account's rights.
- **Reversal cost:** high, because the character used cannot be reconstructed later.
- **Important:** yes, binds stored data.
- **Chosen by:** agent (implementation)

Apply the generated migration with old writers stopped. Test both a fresh schema and an upgrade containing older duplicates, protected assignments, delegations and accounts without characters. Do not rename groups, infer a character, reset bootstrap, detach a session or change a grant during upgrade. A conflict on insert preserves the first row and its provenance. Change the guide for operator setup and verification (`deploy/README.md:164,291-303,328-333`). Deploy matching app and server builds. An old management call on a new server cannot list IDs or write. Rolling back the server would restore the unsafe protocol. Keep group management unavailable during recovery and restore a matching release rather than running mixed writers.

Add an optional `groupProtocol` version to the access summary (`src/access_control/access_summary.spy.yaml:1-7`). A successful summary for the current session with `managesGroups` false denies entry before checking the version. If authorized but the field is absent, show the update notice on both index and detail without retry or a management call. A missing or failed summary is an access-check failure, not proof of an old server. If support was advertised but a list request fails, use the retryable list error. Test a genuine old-format response through the generated client decoder.

### D5: Count admitted searches by account and keep selections opaque

- **Choice:** Store the rolling allowance in Postgres and keep a separate server-only context for each exact session that uses group management. Use a random private key in that context for authenticated encryption of scoped references. Create it once under the unique session key and delete it with the session. Create it in a short read-committed transaction after admission and before the repeatable-read snapshot. On a concurrent insert, read the existing row in the next statement. Recheck authority in the result snapshot. Use the workspace's `cryptography` package (`packages/kaname_esi_vault/pubspec.yaml:11`) directly in the server and regenerate notices. Never reuse an EVE key, bearer, cookie, public session reference or vault key.
- **Rejected:** A process counter resets at restart. A process-lifetime key would also invalidate Check after a restart precisely when a write may have lost its reply. A signed but readable payload discloses account numbers. A table of every result would store the people someone searched for and grow with browsing.
- **Reversal cost:** medium, because only active management views use these references.
- **Important:** yes, binds what callers may present as a selection.
- **Chosen by:** agent (implementation)

Keep one bounded sequence of admitted UTC instants per searching account, with no query or target. Use an account-keyed row lock to prune expired instants and record one admission atomically. Remove transient rate state when the account retires. Do not count it as durable product data that prevents absorption. Preflight the exact session, group and role before charging. Release the quota lock before the name lookup. Check authority again in the result snapshot. A concurrent revocation can consume a slot but cannot release a result. Count unsuccessful matches. Do not refund errors or fill a queue. Use one injected UTC clock through admission, pruning and tests.

Use bound literal comparisons on trimmed names, with database case conversion for both inputs and stored names. Compare the whole query with the beginning of the name or a word after whitespace. No wildcard, user pattern or fuzzy expansion. Match only currently linked identities, with no live EVE call. Eligibility to become an administrator is a separate check.

For admins prefer exact matches, then order by folded name and stable character key. Include separate matches for different characters of the same account. Calculate position and count by folded exact name across all registered matches before limiting, using the character key as the stable tie breaker. All characters sharing the same folded name pass the same prefix filter. Return these numbers for duplicates only. Read one extra match only to decide whether to ask for a narrower query. Never send a query total. Show one explanation per shared name before the more-results line. Repeat the selected search label in the administrator question. For managers compare by equality and stop at the second match. Find and Add both refuse two matching characters, even from the same account, before inspecting membership. Return only the ambiguity status. Clear the first result and refocus the field.

Seal a versioned, fixed-field payload with a fresh nonce and authenticated purpose, viewer session, group, role and kind. Search references identify the selected identity, account, observed ownership generation and name fingerprint. Removal references identify the assignment key and account. A check can use the appropriate reference, including after the row is gone. It cannot change the person, disclose a target by ID or convert a removal into an Add. A page cursor carries only the authorized ordering position and scope. Reject malformed, tampered, cross-purpose and stale references without resolving a different person. Accept references only alongside live admission. Keep them out of URLs, logs and device storage.

### D6: Serialize only the changes that can conflict

- **Choice:** Preflight authority, validate the scoped reference, then lock affected characters for Add, accounts in increasing order, the acting session, then the selected group. Recheck authority after waiting. Check the current identity and account pair, name and ownership generation before insertion. For a manager repeat the exact-name uniqueness check. Require the same assignment key on deletion. Serialize ordinary name claims with one transaction-scoped lock for group naming, then check active names in a fresh statement. Keep rights changes independent.
- **Rejected:** A unique index across every active name cannot be installed over duplicates. A read before taking the lock loses a name race. Deleting by account alone can remove someone else's later insertion.
- **Reversal cost:** medium
- **Important:** yes, changes the effect of overlapping actions.
- **Chosen by:** agent (implementation)

Create and rename take the naming lock before the selected group lock. An archive can release a name only on commit. Preserve the existing trim, scalar length and invalid-character checks (`src/access_control/access_group_store.dart:127-133`). Compare the folded name against all other active groups and the reserved protected label. A case-only rename excludes its own row, not another duplicate. Use a single right ID and desired boolean, validate against the current ordinary catalogue and change only that grant. Refuse an ordinary operation on a protected row. Archive removes the ordinary group's grants and both assignment kinds in the same commit, retaining the archived row.

The protected row serializes all administrator changes. Count distinct eligible accounts under that lock at the removal decision, excluding the target. An absent row is already removed. Never block a later verified transfer or create a recovery administrator. Recheck the actor after waits even if they are the target. On a confirmed self-removal reload standing and current rights. Do not infer the result from a list of remaining groups: a state grant or another delegation can still admit the viewer.

### D7: Resolve lost replies without repeating commands

- **Choice:** Give the session context a monotonically increasing group-write revision. A fresh management read returns the current revision. A mutation requires that revision and advances it in the same commit. Check takes the acting session lock and closes the submitted revision if still open before reading current state. A creation carries a random request value. Store its session-bound digest on the new group so Check can locate it even after a rename or beyond the first page. Other checks use the group key, right or scoped assignment reference.
- **Rejected:** A list refresh alone can overtake a delayed write. Looking for a name could open another admin's creation. A general change history would persist unrelated personal data.
- **Reversal cost:** medium
- **Important:** yes, binds recovery across concurrent requests.
- **Chosen by:** agent (implementation)

A stale revision causes no write. Reload before permitting another submission. Serialize checks and writes in the same lock order. If Check arrived first, a late command with the closed revision cannot apply. If the command committed first, Check sees its result or the state that superseded it. A check that cannot establish this remains uncertain. Never present an ordinary read as proof of which actor changed the state. Check does not grant Undo. A changed or missing assignment after a lost response loads its current authorized row or absence, including when off-page. A new insertion returns its exact removal reference. Undo uses that reference and current authority, never the character's current owner. If the row was replaced, reload instead of deleting the replacement. Treat an uncertain Undo as an uncertain removal.

Every committed mutation and every Check returns the current revision. Use it immediately for Undo without waiting for a list reload. Start the eight seconds when the notice appears, using the injected clock. A later submission in a second tab using an earlier revision must reload before retrying. Do not combine a new revision with an older queued command.

Check compares the current label with the label at submission, even if an intervening read already saw the rename. A confirmed edit carries the selected group's counts and rights at commit, limited to the caller's role. If the next read fails, that receipt preserves the confirmed outcome and any Undo. A denial, lost session, changed role or missing group still takes precedence. A self-removal returns no group details.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Scope | One PR and cutover, groups only | Server first or future pages | medium | yes | user (owner) |
| S2 | Assignment | Find a character, assign the account | Per-character rights or main for delegates | high | yes | user (owner) |
| S3 | Discovery | Role-specific results, shared allowance, admin disambiguation | Lower allowance or blanket refusal | medium | yes | user (owner) |
| S4 | Compatibility | Keep links, retire old calls | ID writers or partial legacy app | high | yes | agent (Ormy) |
| S5 | Edits | Separate rights, narrow Undo and warnings | Combined saves and predicted losses | medium | yes | agent (Ormy) |
| S6 | Shared names | Search-wide exact-name labels for admins, list-local labels by role | Portraits alone or global counts for managers | medium | yes | agent (designer and Ormy) |
| D1 | Address | Literal route with selected group, stable labels on recheck | Dynamic registry or transient selection | medium | yes | agent |
| D2 | Client state | Frame authority, scoped page and one check deadline | Frame-owned assignments or per-attempt deadlines | medium | yes | agent |
| D3 | Disclosure | Server projection on admission, memory-only portraits | Client filtering or browser disk cache | high | yes | agent |
| D4 | Provenance | Nullable identity per insertion | Main backfill or character authority | high | yes | agent |
| D5 | Lookup | Durable account limit, session key before read snapshot | Process counter, restart-sensitive key or result history | medium | yes | agent |
| D6 | Races | Ordered locks, compare exact row | Global uniqueness or account-only delete | medium | yes | agent |
| D7 | Lost reply | Close pending revision, read and return current revision | Replay or infer from a name | medium | yes | agent |

A delegated manager can add their own account as a member. If the confirmed insertion grants an ordinary right, publish the new grants to the shell. Keep the existing Corp view for Undo only while the same session still manages the selected group as a delegate. A role change, a new target or a recheck still discards that view.

## Assumptions

None.

## Carried constraints

- **C1:** `privacy-scope` must take over the assignment-only cross-account search and roster projections without widening them. Kind: deliberate gap. Destination: ADR 0025.
- **C2:** The character selected for display is not the holder of a grant. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: A selection binds one character to one account and role.
- **C3:** A group-independent management flag cannot authorize a selected group. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Assignment reads disclose only the selected role's data.
- **C4:** An uncertain write must be checked before repeat, even if Check overtakes the command. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: A selection binds one character to one account and role.
- **C5:** The retired address is an alias, not a second permission path. Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: Settings addresses preserve personal pages and moved destinations.
- **C6:** A manager's duplicate labels count only names in the permitted member list, never the install. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Assignment reads disclose only the selected role's data.
- **C7:** Allowance follows the searching account across sessions, roles and groups. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Search limits follow the searching account.
- **C8:** Name edits cannot replace rights, even during concurrent updates. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Active group names are reserved separately from rights.
- **C9:** A rollback must not reopen account-number writes. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: A selection binds one character to one account and role.
- **C10:** Assignment portraits must not enter the browser's persistent cache. Kind: invariant. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Character search is a narrow assignment exception.

## Diagrams (FULL)

### T1: Component responsibilities

```mermaid
flowchart LR
  Account[Account and session] --> Frame[Frame and live summary]
  Frame --> Corp[Corp view]
  Corp --> Client[Typed access client]
  Client --> Endpoint[Access endpoint]
  Endpoint --> Store[Group store]
  Store --> Gate[Capability gate]
  Gate --> DB[(Postgres)]
  Store --> DB
```

### T2: One protected visit

```mermaid
stateDiagram-v2
  [*] --> Checking
  Checking --> Unavailable: cannot confirm
  Unavailable --> Checking: retry
  Checking --> Closed: denied
  Checking --> Ready: authorized
  Ready --> Sending: confirm or add
  Sending --> Uncertain: reply lost
  Uncertain --> Checking: check state
  Sending --> Checking: settled
  Ready --> Checking: refresh
  Ready --> Closed: lost viewer
  Sending --> Closed: lost viewer
  Uncertain --> Closed: lost viewer
  Closed --> Checking: new visit
```

### T3: A transfer can win before Add

```mermaid
sequenceDiagram
  participant UI as Corp
  participant Store as Group store
  participant DB as Postgres
  UI->>Store: Search in group and role
  Store->>DB: Admit, charge, read scoped matches
  Store-->>UI: Permitted fields and sealed selection
  UI->>Store: Add selection
  Store->>DB: Preflight, lock and recheck
  alt Character still belongs and authority holds
    Store->>DB: Insert once and advance revision
    Store-->>UI: New row or already assigned
  else Character moved or authority changed
    Store-->>UI: Refuse without changing either account
  end
```

### T4: Project the same assignment in two ways

```mermaid
flowchart LR
  Edge[Account assignment] --> Main[Current main and rank]
  Main --> Admin[Admin row]
  Edge --> Via[Recorded character]
  Via --> Same{Still linked here?}
  Same -->|yes| Member[Matched name and portrait]
  Same -->|no or absent| Unknown[Unnamed member]
  Member --> Delegate[Manager row]
  Unknown --> Delegate
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Signing session, standing | Account notifier in the app | Current credential | Recheck, sign-out, origin or session change | Server session and live grants |
| Summary and generation | Frame access notifier | One confirmed viewer | Protected entry, foreground, refusal or change | Capability gate |
| Group location | Router | History entry | Back, alias resolution, group selection | URI, never an authorization |
| List, panels, search, confirmations, unknown reply and Undo | Corp notifier | Active visit only | D2, fresh reads and operation checks | Authorized server replies |
| Focus, field selection and dialog presentation | Active page | Mounted view | Dismiss on invalidation | Current view state |
| Names, grants and account assignments | Group store, with the initial protected claim in the sign-in transaction | Until edited or archived | D4 and D6 | Postgres |
| Linked characters and derived state | Account membership writers and read-only rank calculation | Present links and observations | Recompute on read | Identity, main and affiliation records |
| Search allowance | Group store | Searching account | Prune at admission and clear expired windows in bounded batches during session maintenance. Discard on account retirement. | Postgres |
| Reference key and write revision | Group store | Exact session | End session, invalidate earlier revision on write or Check | Server-only session context |
| Creation digest | Group store | Group row | Write once on creation | Postgres |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Viewer check | No confirmed new standing | Check again, or sign in after confirmed expiry | Read only | Pilot, in place |
| Access gate | No protected content | One bounded busy retry on summary only, then manual check | Read only | Pilot, unnamed refusal or unavailable page |
| List or panel | Initial failure or missing next page | A 429 means the read did not run. Retry it once after the summary's delay, then offer manual retry. Keep only confirmed same-view rows. | Only reads under fresh admission | Viewer, in that section |
| Search or quota | No selectable result | Keep current text, manual retry | Counts as another search | Viewer, failure or rate message |
| Portrait | Image unavailable | Generic picture | No role expansion | Viewer |
| Rejected change | No commit | Correct input, refresh rejected right or retry after busy | Only after a definite refusal | Actor, inline or in question |
| Lost write, process exit or database error after work started | Result unknown | D7; an unavailable Check stays unknown | No automatic write retry | Actor, Check on affected action or row |
| App exit | No durable draft, question or Undo | Reopen with current standing and fresh lists | No automatic action | Returning viewer sees current state |
| Upgrade failure | New protocol unavailable | Stop writers and recover database and app together | No mixed deployment | Operator through migration failure, viewer through failed read |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Access HTTP admission | 4 requests, 8 KiB per body including selections (`src/access_control/access_control_ingress.dart:9-12,35-46`) | Reject excess before authentication, reject malformed or oversized input on both method spellings | 10 seconds for body | Four slots for the whole install, shared with search. Busy replies increase with concurrent administrators; measure before raising the bound. |
| SQL work | Page-sized projections. Context creation and quota admission precede the result snapshot. One transaction per change, no external calls inside. | Failed admission releases nothing | 5 seconds per statement, 1 second per lock (`src/access_control/capability_gate.dart:103-107`) | Sort and literal comparison may scan more names. Fail closed on timeout; measure before adding a search index. |
| Search | S3 rolling window, query no longer than the verified name limit (`packages/kaname_esi_sso/lib/src/ccp_jwt.dart:202`), result cap plus one lookahead | Refuse over-limit searches. No query total or continuation. | One active search, cancel superseded work | Fixed per-account storage and response. No table of past searches. |
| Portraits | Only visible images, maximum 256 KiB each (`app/lib/esi_sso/data/account_picture.dart:26-38,48-61`) | Abort excessive responses and show generic picture | 15 seconds | Release off-screen images; no speculative fetching or disk cache |
| Group index and people | 50 per transfer plus one internal lookahead, first five visible per role. One group read in flight per Corp view: detail, then members, then managers. | Explicit paging, no speculative fetch | 10 seconds per client read including any busy delay and retry | Lazily render loaded rows. Memory grows only with pages explicitly opened, up to the authorized list. Discard on leaving. |
| Names and rights | Group name bound in the group spec, ordinary grants bounded by the compiled catalogue | Reject invalid values before editing | Same request deadline | No unbounded client-supplied grant list |
| Scoped references | One session context, fixed-size references below 1 KiB each, one digest per created group | Reject oversize and invalid forms | Current session only | No growth per match or per retry |
| App work | One write, one delayed query, one current confirmation and one Undo offer per view | Disable duplicate submits, replace stale work | Check and viewer requests use the client deadline. Undo lasts eight seconds. | Unchanged with group size |

## Flow & State Gaps (FULL)

- Recheck viewer and capability on navigation, visibility, auth refusal and a change of standing. A newer summary wins even for the same bearer. If it confirms a different role, discard all privileged projections before fetching restricted ones. A session ending while Check again runs cannot be revived by the old reply.
- Group selection includes the query key, not just the registered page path. A switch of group, member versus manager panel, input or role invalidates its outstanding search, timer and row action. Never reuse a previous group's counts or right state. A lost action cannot become a button for a different row after sorting.
- Page with a scoped cursor over display order plus a unique tie breaker. Give each row a stable, opaque display key derived by a keyed digest over session, group, kind and assignment key, separate from the randomized action reference. Refresh the affected list after edits, de-duplicate by display key and restart from the beginning on invalid continuation. Do not imply that different pages are one database snapshot. Pin a confirmed addition until reload without adding a second copy to later pages.
- A name claim, an assignment and a capability change each commit atomically. A renamed group remains the same target. Replacing a character's account never retargets a selection. The server checks its linked state at admission, not by comparing the text the caller typed. A client cannot supply a substitute person, including after an ambiguous search.
- A refusal, unknown result and confirmed absence are different states. A write that times out after the app leaves does not reopen a question. Entering again starts from the server. An earlier success cannot restore a revoked right. An unconfirmed dismissal retains Check in the current view where the action was offered.
- Test the above interleavings with controlled completions, database barriers and a single clock for each timed path. Before pre-ship, map scenarios to tests, change each decision outcome in isolation to verify a failing test, and compare the rendered desktop and phone pages in both themes against the approved layouts.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Exact group admission, role-specific replies and architecture checks | Yes | A general management bit admits the wrong group; hiding fields after delivery leaks them. | A common privacy scope enforcing the same projections replaces the temporary lookup owner. |
| Stored selected character and conditional display | Yes | There is no safe later reconstruction. | A changed disclosure policy, never a guess at the main. |
| Account-wide allowance and explicit result cap | Yes | More sessions otherwise multiply discovery. | Owner changes the accepted disclosure budget. |
| Sealed session references and row-specific deletes | Yes | A hand-supplied ID or stale Undo can change another person's rights. | A shared reference protocol with equivalent guarantees. |
| Naming lock and independent grant write | Yes | Two admins can take a name or overwrite an unrelated edit. | A database constraint that also handles older duplicate names. |
| Revision and creation correlation | Yes | A delayed command can arrive after Check; a name alone does not identify a creation. | A transport that proves the final result after interrupted delivery. |
| Cached roster, global directory, automatic mutation retry and loss prediction | No | Each widens disclosure, repeats an action or guesses at other grants. | Separate approved requirements and privacy rules. |
| Audit history or general search service | No | Neither is needed to address one role in one group. | Future privacy and audit changes define the data and retention. |

## Risks / Trade-offs

- An access administrator can infer who registered. S3 limits the rate, not that possibility. A manager can test an exact name and membership in the selected group. Do not claim that either lookup is anonymous.
- A manager can infer that two characters share an account. A search for one can report existing membership while the list shows the other, and removing then searching again can confirm it. Account-wide assignment makes this unavoidable with these membership controls. The owner accepted this consequence and approved the design, including S6's number labels, on 2026-12-15.
- A manager can add their own account and receive the group's rights. Delegation by itself still grants no ordinary right. Membership changes use the same check for self and other accounts (`src/access_control/access_group_store.dart:208-225`).
- A session shared by tabs can receive a stale-write refusal after another tab changes a group. Reload current data rather than applying a stale edit. Other sessions are not serialized by that revision.
- The UI can describe what this group gives but cannot promise that removing it ends every right. State, another group or delegation may preserve access. Only the next authorization decides.
- Older assignments can remain unnamed to their manager. Giving them a guessed name or automatically replacing the recorded identity on a second Add would disclose information the initial assignment did not grant.

## ADRs

- **In force, constraining this change:** 0001, 0003, 0005, 0006, 0010, 0020, 0021, 0022, 0023 and 0024. Keep account capabilities, character EVE authority and the privacy of individual records separate.
- **To record during apply:** ADR 0025 and the architecture index. Qualify the cross-account read rules in 0006, 0021 and 0022 for this assignment-only projection. Record the discovery costs, role-specific fields and takeover by `privacy-scope`. Keep assignment portraits memory-only, including on web. Qualify ADR 0006's audit rule: assignment lookups are not audited until `member-consent` adds the view audit (`openspec/roadmap.md:43`). No other module inherits the exception.

