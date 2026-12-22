# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | A new privacy module that every store, endpoint, route and scoped stream depends on, plus a new bypass check. |
| T2 State (persistent state, caches, 3+ state machine) | yes | A scoped stream moves between open, delivering, pending and closed. No new table; one new column (D13). |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | Scoped bus delivery races session revocation and later wake-ups; worker isolates are bound by a new rule (R56). |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | `kaname_core` gains the data class names and changes `resolveDeliveryScope`; a new server setting; a new CI check; one migration adding a column (D13). |
| T5 Volume (grows without a fixed bound) | no | Reads keep their existing page bounds (100 call-log rows, 50 roster cards, 6 sessions, 5 matches). A scoped stream holds at most one delivery in flight and one pending (D4). The settlement gate keeps one entry per gated account and class, at most accounts × classes, with one database attempt in flight (D4). |
| T6 Risk (security, money, data loss, unrecoverable user data) | yes | This is the privacy boundary for every member's data. |

TIER: FULL

## Context

The proposal says why. What the approach builds on:

- **Each read finds its viewer its own way.** The call log derives the account and session from the authenticated call (`server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart:58-62`) and re-checks the live session inside its transaction before filtering by `memberId` (`server/kaname_server/lib/src/esi/esi_call_log_store.dart:139-163`). The roster does the same through `viewerById` (`server/kaname_server/lib/src/esi/member_roster_store.dart:67-73`) and filters `i."accountId"=@account` (`member_roster_store.dart:122`). Skills check the target against the viewer's account through the ORM (`server/kaname_server/lib/src/esi/sso_skills.dart:61-70`, `103-117`). Signed-in devices filter by the live session's account (`server/kaname_server/lib/src/esi/session_management.dart:93-104`, `123-127`). No shared type expresses "what this viewer may see", so removing one predicate (`member_roster_store.dart:122`) leaks with nothing to catch it.
- **Some reads check the viewer twice on purpose.** Skills check membership before taking the character's dispatch gate, so a foreign caller can't learn whether another character is busy, then check session, membership and grant again inside admission (`sso_skills.dart:52-95`, `119-136`). Signed-in devices reserve the account first and read the page in a second snapshot (`server/kaname_server/lib/src/esi/sso_route.dart:1793-1799`, `session_management.dart:63-68`). Assignment reads prepare references, charge the search limit and authorize the snapshot through the capability gate (`server/kaname_server/lib/src/access_control/access_group_store.dart:229-266`, `888-913`), whose live check is `readExactProjection` (`server/kaname_server/lib/src/access_control/capability_gate.dart:177`).
- **The viewer lookups.** `SsoViewer` holds account, session and signing identity (`server/kaname_server/lib/src/esi/sso_sessions.dart:19-25`). `viewerForDispatch`, `viewerForRefresh`, `viewerForKey` and `viewerById` go through `_live` (`sso_sessions.dart:288-365`, `406-413`), which joins the live session to its unblocked identity on the same account (`sso_sessions.dart:145-148`).
- **Typed permits are an existing pattern.** `CapabilityAdmission` has a private constructor, and `require` rejects a permit for another operation (`capability_gate.dart:51-65`). The gate issues one to the caller's `run` callback (`capability_gate.dart:135-137`). Store functions that need authority take the permit (`esi_call_log_store.dart:366-371`).
- **The 5-account rule already exists for one aggregate.** Route totals count distinct accounts and drop accounts sharing a character and excluded accounts (`esi_call_log_store.dart:384-404`). A private route below `_minimumMembers` is skipped, and a qualifying one releases all attributed receipts (`esi_call_log_store.dart:421-437`). The floor is a constructor argument clamped to 5 (`esi_call_log_store.dart:55-61`), not an operator setting. Route totals take no argument (`esi_call_log_endpoint.dart:19-20`).
- **Assignment replies are richer than list and search.** People rows carry controls, positions among equal names and administrator details (`access_group_store.dart:1076-1095`). Add and Check return a pinned person (`access_group_store.dart:637`). The index returns member counts to anyone who may read the group. Administrators also get a manager count for ordinary groups and an active-administrator count for the protected Administrators group, never both (`access_group_store.dart:951-961`, `984-987`). The delegate query stops at two identities (`access_group_store.dart:278-285`).
- **Issued credentials leave the server by design.** Sign-in issues a new bearer (`sso_sessions.dart:801-806`). A successful link returns an Undo proof to the initiating session (`server/kaname_server/lib/src/esi/member_accounts.dart:54-62`).
- **Scoped topics are refused today.** `resolveDeliveryScope` refuses every scoped topic (`packages/kaname_core/lib/src/realtime_bus.dart:100-111`). The only stream resolves a public scope and checks `passes` before each send (`server/kaname_server/lib/src/static_data/static_data_endpoint.dart:93-106`, `125-135`). Bus delivery doesn't wait for the consumer, and endpoint streams have no backpressure (`server/kaname_server/lib/src/realtime/serverpod_realtime_bus.dart:81-110`, `static_data_endpoint.dart:56-68`). A refused stream logs its reason and returns an empty stream (`static_data_endpoint.dart:202-209`). Roster and access-control streams are refused by the session layer (`sso_route.dart:2119-2123`).
- **SQL is mostly raw text built from constants.** Reads use `unsafeQuery` with text that interpolates `static const` fragments (`sso_sessions.dart:145-148` used at `session_management.dart:96-98`), conditional literals (`esi_call_log_store.dart:155`) or a number (`esi_call_log_store.dart:153`). The static-data store runs SQL with interpolated settings on its own connection (`server/kaname_server/lib/src/static_data/postgres_static_data_store.dart:265-268`). It also builds statements at run time from column lists, table names, predicates and placeholder tuples (`postgres_static_data_store.dart:319-329`, `643-647`, `1183-1195`, `1210-1231`, `1299-1319`).
- **Statement budgets differ by path.** The call log and roster use 10 s (`esi_call_log_store.dart:135-138`, `sso_sessions.dart:157`); access-control requests use 5 s (`sso_sessions.dart:243`). Session management and capability admission use 5 s (`session_management.dart:51-59`, `capability_gate.dart:101-109`).
- **Start-up settings come from the environment and fail fast.** `serve` throws on a bad pool size and reads `KANAME_TRUSTED_PROXIES`, whose bad entry stops start (`server/kaname_server/lib/server.dart:105-119`).
- **Architecture tests already parse the server.** `tools/kaname_tools/test/esi_call_log_boundary_test.dart:31-48` parses `lib` and `bin`, skips `lib/src/generated/`, and fails on call-log and affiliation access outside owner files (`esi_call_log_boundary_test.dart:125-168`). It uses `analyzer`, a development dependency of `kaname_tools` (`tools/kaname_tools/pubspec.yaml:19-20`). `mise run check` runs these tests.
- **Workers don't deliver.** The worker isolate runs static-data imports (`server/kaname_server/lib/src/workers/compute_worker.dart:235-240`). The affiliation job runs in the main isolate and writes through an `AffiliationStore` on the main session (`server/kaname_server/lib/src/affiliation/affiliation_runtime.dart:222-230`). ADR 0014 lets only the main isolate publish.

## Decisions

### D1: Enforce the scope as a typed parameter and owner-filtered tables

- **Choice:** A `PrivacyScope` (server, `lib/src/privacy/`) is a value with a private constructor, made only by `PrivacyScopes` from the live session (D6). A scoped read never names a personal table. It reads `${scope.table(PersonalTable.x)}`: a subquery the privacy module defines once per table, filtered by that table's full visibility predicate for `@scope_account`. The scope owns that binding: SQL that uses a fragment runs only through `scope.query(session, sql, parameters, transaction)` (or `assignmentScope.query`), which adds the reserved `scope_*` parameters itself and throws if the caller passes any parameter whose name starts with `scope_`. So a query can't keep the fragment and point it at another account. Tables owned through another table (affiliation, opt-ins and holders through `esi_identity`) are filtered through a join to the owner table inside the same fragment. For call-log receipts the predicate is the whole current one, not only the account: the receipt's character is still linked to the account, not blocked, and on the same ownership generation (`esi_call_log_store.dart:151-160`). So a receipt stays hidden while its character is unlinked or blocked, and a character transferred away and back doesn't bring back receipts from its earlier ownership. An ordinary unlink and relink doesn't change the generation (`member_accounts.dart:217-233`, `413-435`), so after a relink the receipts show again, as today. Route totals keep their own eligibility, which follows historical attribution. Without a sharing policy, `scope.allows(dataClass, account)` is true only for the viewer's own account. `signedInDevices` and `permissions` stay own-only whatever a later policy says.
- **Rejected:** Postgres row-level security, because every query in the server would need the viewer setting, sign-in code would need a privileged role, and a mistake shows up as an empty result instead of a failed check. One central repository module, because it means rewriting sign-in and account code in the same PR.
- **Reversal cost:** high (every module's data access is built on it)
- **Important:** yes, high reversal cost and binds future changes
- **Chosen by:** user (owner, 2026-12-18, D1 A). The owner-filtered fragment form: agent, after design review round 1.

### D2: Check where data leaves the server; seal everything read without a scope

- **Choice:** Personal data reaches a person through one privacy-module call, and data read without a scope comes back sealed.
  - **Delivery.** Every endpoint return, route response, stream send and public bus delivery takes its value from a `Delivery` call:
    - `Delivery.scoped(scope, value)` sends to the scope's own viewer;
    - `Delivery.assignment(assignmentScope, value)` sends an assignment reply (D9);
    - `Delivery.public(value)` sends public and org data;
    - `Delivery.status(...)` sends an outcome without personal fields, or an empty reply: a personal model whose catalogue-personal fields are all absent, `null` or empty collection literals, while its status and flag fields may be any expression. The call log's failure reply (`esi_call_log_endpoint.dart:57-58`) and the search's `limited` reply (`access_group_store.dart:272-276`) are passing fixtures;
    - `Delivery.issue(sealed)` sends an issued credential or proof-bound reply (D11);
    - `Delivery.outcome(sealed)` sends the outcome of the caller's own mutation (D8);
    - `Delivery.release(sealed, threshold)` sends an aggregate (D3).
  - **Sealing.** The named entry points of D8 are the only way to read personal tables without a scope. Each has an `Opener` callback, except `OwnRead`, whose callback gets a key instead (D14). Its result is a `Sealed<T>`. `Sealed` has no public member besides those of `Object`: `toString` returns a constant, and equality and hash code are identity. There is no `map`. Other code can only pass a sealed value around or open it inside another entry point's callback, whose result is sealed again. The one exception is `OwnRead.open`, which opens an own-account result outside a callback, only for the request that ran the read (D14). Only the privacy module opens one for delivery, for seven named cases:
    - making a scope from the live-session lookup (D6);
    - an admission decision about the caller's own standing (the capability gate, the session reservation);
    - an issued credential (D11);
    - an aggregate that passed the threshold (D3);
    - the outcome of the caller's own mutation, whose target came from the caller's scope, assignment scope or fresh EVE proof (D8);
    - the operational end state of a background job, a catalogued enum with no personal field, such as the affiliation sweep's `SweepEnd` (D8);
    - a read of the caller's own account through `OwnRead.run` (D14), opened only for the request whose session ran the read.
  - **No plain personal values outside the scope.** Values read through the scope's tables belong to the viewer. Sealed values can't be read. So a plain personal value exists only for its own viewer. A skill total, a permission flag or "does this character exist" read without a scope is a `Sealed<int>` or `Sealed<bool>`, and no `Delivery` call accepts one, whatever its type. Code outside a scope holder and outside a run therefore never has a plain personal value. That is why `Delivery.status` and `Delivery.public` need no per-field classification of HTTP maps. A value a scope holder passes down to a helper still belongs to the same requester.

  A new architecture test, `tools/kaname_tools/test/privacy_bypass_test.dart`, run by `mise run check` (so CI), parses every `.dart` file under `server/kaname_server/lib` and `bin` except `lib/src/generated/`, without resolving types. It fails on:
  1. **Catalogue:** a table column or protocol model (read from the `.spy.yaml` files) missing from `lib/src/privacy/catalogue.dart`, or a catalogue entry that names nothing.
  2. **Personal tables:** SQL text or ORM access naming a personal table anywhere except `lib/src/privacy/fragments.dart`, an entry point's callback other than `OwnRead`'s, or a function with an `Opener` parameter. An `OwnRead` callback or another D14 key holder names them only through `key.table`. The check resolves SQL from literals, adjacent strings, conditional literals and `const` strings. It covers `unsafeQuery`, `unsafeExecute`, `unsafeSimpleQuery`, `unsafeSimpleExecute` (with a negative fixture that copies personal rows into another table), `execute`, `query`, generated `<Row>.db` and `<Row>Table`, and `session.db.find*` and `count`.
  3. **Unresolvable SQL:** an interpolation outside those places that isn't a resolved constant, `scope.table(...)`, `key.table(...)` (D14), an assignment fragment or `sqlIdentifier(...)`. `sqlIdentifier` checks a name against the catalogue's public and org tables at run time. Numbers move to query parameters. Static-data statement builders use a small privacy-module SQL builder (`PublicSql`): `table`, `columns`, `predicate` over checked columns, and `placeholders` and `tuples` for bulk inserts and updates. It accepts only catalogued public and org tables and their columns and throws on anything else. Interpolating a `PublicSql` value is allowed. Passing fixtures are the bulk insert and the typed-table read. A failing fixture swaps a personal table into the same builder.
  4. **Fragment filters:** a fragment whose SQL lacks any condition of its table's visibility predicate from the catalogue (the owner column or owner join, and for receipts the link, blocked and generation conditions). Fixtures remove each condition on its own. Where readers need a fact about an internal column, the fragment projects that fact, not the column. The vault fragment gives `credentialPresent` (`"sealedCredential" IS NOT NULL`), with the lease, holder and generation columns. So the roster's saved, renewal and parked states and the details' absent, saved and inconsistent states keep their current expressions (`character_permission.dart:60-78`, `87-137`; `member_roster_store.dart:107-122`). Passing fixtures use those real expressions (`character_grants_test.dart:129-195`). A fragment also selects only columns the catalogue doesn't mark `internal`, so `esi_session.digest`, `esi_identity.linkDigest` or `access_group_session.secret` can't be read through an otherwise valid fragment. A fixture tries each. The one widening is the D14 key fragment, which also selects the `steering` columns D14 lists and still never a `secret` one; a fixture makes a key fragment select `sealedCredential`.
  5. **Exits:** a delivery point whose value isn't a `Delivery` call. Delivery points are:
     - every `return` in a method of an `Endpoint` subclass, and the expression of every expression-bodied (`=>`) method there;
     - every `Response` built outside `lib/src/privacy/`;
     - every `yield` in an endpoint stream;
     - every `add` on a stream controller or sink that an endpoint returns;
     - every throw of a serializable exception from an endpoint.

     The value must be a `Delivery` call, an `await` of one, or a conditional, `switch` or `if` whose branches all are. The route helpers `_json` and `_failure` become thin wrappers around `Delivery.scoped`, `Delivery.public` and `Delivery.status`.
  6. **Delivery matches its holder:**
     - `Delivery.scoped` needs a `PrivacyScope` that the function holds as a parameter or got from `PrivacyScopes`;
     - `Delivery.assignment` needs an `AssignmentScope` held the same way;
     - `Delivery.public` and `Delivery.status` are findings in a function holding a scope, an `Opener` or an `OwnKey`, or calling `OwnRead.open`;
     - any `Delivery` call inside an `Internal.run` callback or an `Opener` holder is a finding.
  7. **Sealed stays sealed:**
     - `Opener` appears only as a parameter type, never in a field, a variable or a return type.
     - A run callback or `Opener` holder writes nothing declared outside it. That covers assignment, compound assignment, `++` and `--`, index assignment, and calls of `add`, `addAll`, `insert`, `putIfAbsent`, `complete` or `sink.add` on anything not declared inside it.
     - An `Opener` holder's parameters all have declared types. None is a collection, stream controller, sink, completer or function.
     - A run callback or `Opener` holder throws nothing of its own (`throw` and `rethrow` are findings). A refusal that depends on data is an outcome through a named case (D8). When the refusal must undo writes already made, the callback returns `abort(outcome)` and the privacy module rolls back, then releases the outcome. A callback may catch a database exception and turn it into an outcome.
     - A constraint rejection at settlement, including a deferred constraint checked at commit after the callback has returned, maps to a sealed refusal when the entry point names that error class in its catalogued rejection list. The match is on what the database supplies, the SQLSTATE class, not on constraint names. The link entry point maps `foreign_key_violation` (23503), at statement execution or at settlement, to `LinkRefused`, as it does today (`member_accounts.dart:280-287`). That covers a restrictive product reference and the deferred trigger in the cited test, with no test-only names in production code (`member_accounts.dart:237-287`; `connected_sso_test.dart:1716-1744`; `affiliation_identity_hook_test.dart:270-307`, with no identity inserted and nothing queued). That rejection is a confirmed rollback, kept apart from an unknown commit outcome and from other database faults.
     - Anything else that escapes is a fault. The privacy module rolls back and throws `InternalRunFailed`. Its only field says whether the run had passed its `open.beginWrite()` mark, so a path keeps its existing mapping: `unavailable` (or 503) before the write began, and `notConfirmed` after it for group edits (`access_group_store.dart:828-867`).
     - The server log for a fault holds the run's reason, the fault category (database, timeout, EVE, other) and the exception's type name. It never holds the exception's message or arguments. So credentials, search text and account details stay out of logs (`esi-sso` diagnostics, `groups-and-capabilities` search logging, `access_control_endpoint.dart:12-14`). The existing secret-sentinel tests extend to this path, including a failing search with a recognisable query.
     - Request code can't start a generic run (rule 15). A fault in a named case can only show something about the caller's own data, a proven character or an org record. So success against failure doesn't reveal another account's data.
  8. **No shared copies of scoped values:** a function holding a scope writes no field or top-level variable, and no field or top-level variable holds a credential or key (D14). There are two named exceptions:
     - `add` or `remove` on an admission set annotated `@admissionSlot`, with `scope.account` as the argument (the roster's and sessions' busy sets);
     - an in-flight EVE sign-in attempt, written to a map annotated `@AttemptSlot(_Attempt)` (`SsoRoute._attempts` and `_states` in `sso_route.dart`). The map's declared type is `Map<String, T>`, where `T` is the class the annotation names, declared in the same library. `T` is a `final class` with no `extends`, `with` or `implements` clause, and no class in its library extends or implements it. Every field of `T` has a type from this list: `int`, `String`, `bool`, `DateTime`, `Set<String>`, an enum declared in the parsed server tree, `SsoRequestedGrant`, `LinkSource`, `ClientKey`, `ProvenCharacter`, `CcpGrant`, `NativeRefusal`, a record of these, or a nullable form of one. An unknown type name is a finding. The record typedefs `SsoRequestedGrant` and `LinkSource` are checked the same way: each of their fields must also come from this list. Only the declaring class, in the annotated map's own library, may write the map. So no other cache can claim the exception: an `Object`, collection or reply-model field, a `T` that doesn't match the map's value type, or `@AttemptSlot` on anything else is a finding. Before EVE answers, an attempt holds the caller's own session, account, signer and target character numbers, and the requested permissions. These come with the target's identity row id, its ownership, authority, vault, linked and assignment generations, assignment phase, explicit flag, policy fingerprint and EVE owner hash, all read in the caller's own transaction. After EVE answers, it also holds the proven character's key, made from the verified identity at verification (D14), and the EVE token response. The maps are keyed by the random attempt id and the OAuth state. An attempt is read back only by the EVE callback carrying that state (web attempts also need the attempt cookie), or by cancel and complete requests that prove the attempt's proof (complete also needs the one-time completion code, plus the source session's bearer for permission and link attempts). Nothing in it is sent out except outcomes, which may name the proven character. It is removed on completion, cancellation, a failed start or expiry. Expired attempts are swept on the next sign-in request by `_sweepExpired`, the only code that iterates the maps (D14), and at most 128 attempts (4 per client) exist at once. This is today's sign-in behaviour, unchanged here. Chosen by: user (owner item 523, 2026-12-18, option A, confirmed after the full description).

     Any other write, or a write to an annotated map from anywhere else, stays a finding. Fixtures cover both annotations, a write to an unannotated field, an annotated map written outside its owner, a same-named unannotated field in another class, an unrelated class annotating its own cache, a same-library value type with an `Object` or reply-model field, a map whose value type doesn't match the annotation, a subclass of `T` with an `Object` field, a same-library class that implements `T` with an `Object` field, a `List<Object>` field, a `T` that extends a same-library base class with an `Object` field, a field of an unknown type name, a field added to `SsoRequestedGrant` or `LinkSource` with a disallowed type, and an annotation naming another library's type.
  9. **Bus delivery:** `subscribe` on any topic, public or scoped, outside `lib/src/privacy/`, and `session.messages.addListener` or `session.messages.createStream` outside the bus adapter (`serverpod_realtime_bus.dart:104-110`), each with a negative fixture, and `publish` on a public topic outside `lib/src/static_data/`, today's only public publisher. The module's two delivery helpers, `PublicDelivery` and `ScopedDelivery`, check the delivery scope before the first send and before every send after a wake-up. The existing static-data stream moves onto `PublicDelivery`. A fixture keeps that stream's subscription and controller but drops the scope check, and it must fail (ADR 0014 allows no public-topic exception). A `ScopedMessage` (class and account only) is never published directly. A run or mutation queues it with `open.wakeAfterCommit(message)`, and the privacy module publishes it only after the transaction commits, never from one that rolls back. A direct `publish` of a `ScopedMessage` is a finding.
  10. **Workers:** code under `lib/src/workers/` that names a client-reply model from the catalogue (from any import path, including a model's own generated file), a bus symbol (`RealtimeBus`, `Topic`, `publish`, `subscribe`, `ScopedMessage`, even through the `kaname_core` barrel), an endpoint, a route or a privacy-module symbol. Importing the `kaname_core` barrel and worker outcome models such as `SdeAdminOperationOutcome` stays allowed. Passing fixtures are today's compute-worker imports (`compute_worker.dart:10-13`). Failing fixtures build an `AccessGroup` imported from its own file, and use the bus through the barrel.
  11. **Names:** a declaration of `PrivacyScope`, `PrivacyScopes`, `AssignmentScope`, `CharacterRead`, `Internal`, `Opener`, `Sealed`, `Delivery`, `admissionSlot`, `AttemptSlot`, `sqlIdentifier`, `OwnRead`, `OwnKey`, `MutationTarget`, `OwnCharacter`, `ProvenCharacter`, `LiveViewer`, `LiveSessions`, `SessionCredential`, `RequestCredential` or `KeyCredential` outside `lib/src/privacy/`.
  12. **Live character data:** a vault token take or an authenticated EVE read in a function without a `CharacterRead` (made by `scope.ownCharacter(...)`) or an `Opener`. The catalogue lists live EVE sources as well as tables. Skills are `skills`. The affiliation job's anonymous lookup (`esi_affiliation_lookup.dart:7-20`) is `corporationAndAlliance`, which may run only inside background work.
  13. **Scope bindings:** SQL that contains `scope.table(...)`, `key.table(...)` or an assignment fragment run by anything other than `scope.query`, `key.query` or `assignmentScope.query`, and any query parameter whose name starts with `scope_` or `own_` outside `lib/src/privacy/`. Key fragments bind `@own_account`, which only `key.query` supplies, so one run through another runner fails at run time. Fixtures keep a real fragment but bind another account, or pass an overriding `scope_account`, for both `scope.query` and `key.query`.
  14. **Mutation targets:** a `scope.mutate` call whose `target` isn't `scope.own(...)`, `assignmentScope.target(...)` or a `ProvenCharacter`, or a session end that isn't `SessionEnd.byReference` or `SessionEnd.byBearer`, and a `Delivery.outcome` of a type the catalogue doesn't list as an outcome. A fixture mutates a caller-chosen foreign character number without proof.
  15. **Generic runs only in background work:** `Internal.run` takes a `BackgroundWork` handle. The privacy module gives one only to registered background jobs and maintenance (the affiliation sweep, pruning) when they start. A `BackgroundWork` parameter or variable in an endpoint, a route handler, or a function that takes a `Session` from one, is a finding. Request code reaches unscoped data only through the named cases: `PrivacyScopes`, admission, `scope.mutate`, issuance, aggregate release and `OwnRead` (D14). Their inputs are the caller's own session, a scope-checked or proven target, or no caller-chosen key. A failing fixture reads a caller-chosen character in a request with `.single` and maps the exception; another uses a generic run in a route. The rule also fails on:
     - `Admission.decide` outside these functions: `CapabilityGate.reading`, `_evaluate` and `SessionStanding._rank` in `capability_gate.dart`, and `SsoSessions._liveWithin`, `viewerTargeting`, `viewerForKey` and `readExactProjection` in `sso_sessions.dart`. Each runs a capability decision or a live-session lookup;
     - a `CapabilityGate.reading` call without an `AssignmentScope` argument, so assignment-store reads stay inside the D9 case;
     - `Opener.step` outside an `Internal.run` callback or a function that takes a `BackgroundWork`;
     - `LiveSessions.found` outside the session-row readers D14 names, and an `AuthenticationInfo` construction or `updateAuthenticated` call outside `SsoSessions.authenticate`;
     - `SessionKey(...)` outside the file `sso_sessions.dart`, except on an attempt's `sourceSessionDigest` in `sso_route.dart`, and `as SessionKey`, `is SessionKey` or a `SessionKey` pattern outside `sso_sessions.dart`;
     - a `forTest` or `@visibleForTesting` constructor of a rule-11 type called under `lib/` or `bin/`;
     - `scope.readKey()` anywhere but as the key argument of `OwnRead.run`;
     - `CcpJwtVerifier(...)` outside `server_sso.dart`, and a `verify` that makes a `ProvenCharacter` on anything but a constructor-injected `CcpJwtVerifier` field;
     - `ProvenCharacter.fromProof` anywhere but on a `final`, never reassigned local holding the result of a `verify` call on the EVE token verifier in the same function;
     - the D14 key-holder and `mutateProven` rules.

     Failing fixtures read a caller-chosen character through admission, write through admission, call `CapabilityGate.reading` with only a permit, step outside background work, call `LiveSessions.found` in a route, build an `AuthenticationInfo` in a route, call `updateAuthenticated`, make a `SessionKey` from a caller-sent string or by a cast, call `LiveViewer.forTest` in `lib/`, keep `scope.readKey()` in a variable, build a `CcpJwtVerifier` in a route, make a `ProvenCharacter` from a stored identity, and break each D14 rule.

  **Deferred to the next change** (owner, 2026-12-19): seven parts of the rules above ship with the next change, not this one. They harden the check against the privacy module's own internal APIs. Until then:
  - rule 15's `CapabilityGate.reading` takes no `AssignmentScope` argument;
  - rule 15 trusts admission anywhere in `capability_gate.dart` and `sso_sessions.dart`, not only in the named functions;
  - rule 2 skips every file under `lib/src/privacy/`, not only `fragments.dart` and the entry-point callbacks;
  - rule 7's no-copy and no-throw checks don't cover `OwnRead` callbacks;
  - rule 6 doesn't count an `OwnKey` parameter or an `OwnRead.open` result as a holder;
  - rule 5 doesn't check stream sends inside an endpoint's callbacks;
  - no fixture removes only the public stream's scope check while keeping its subscription.

  From the tenth pre-ship review on (owner, 2026-12-19, rule C), a new P1 that is only a gap in the bypass check itself, under `tools/kaname_tools`, joins this follow-up list without a fix round. This section and the bypass requirement then name it. Every other must-fix finding is still fixed in this change. The eleventh review added two:
  - rule 12 finds a vault take, inspect or park only when the receiver's source text contains `vault`;
  - rule 7's write check misses a run that copies rows into an outer list with `insertAll`.

  The thirteenth review added six:
  - SQL resolution falls back to a same-named constant when a parameter or mutable local shadows it;
  - rule 7 treats a write through a local alias of an outer collection as local;
  - the route-exit check misses a `Response` built through an import prefix;
  - the throw rule misses a serializable exception stored in a local before it is thrown;
  - rule 15 misses explicit `const` or `new` calls of test-only constructors other than `Opener`'s;
  - the subscription checks find `session.messages` only by the receiver's name, and the finding omits the topic.

  The fourteenth review added six: SQL resolution that joins conditional alternatives into one buffer, so a table named in a later branch can drop out; generated ORM reads through an import prefix; rule 7 treating a name declared in any nested block as local at every write; rule 15 not treating a helper that takes a plain `Session` from request code as request code; bus subscriptions through a bound `subscribe` reference; and fragment conditions that are present only inside SQL comments.

  The sixteenth review added one: rule 5 checks only classes whose direct superclass is `Endpoint`, so an endpoint that extends an intermediate endpoint base has its exits unchecked. The seventeenth review added three: SQL text whose interpolated constant is joined after a placeholder marker, so a table name split across the interpolation drops out; a delivering helper that throws a serializable exception, since only the endpoint's own throws are checked; and stream sends written as a cascade (`controller..add(value)`), which the send check does not see. The eighteenth review added three: rule 7 treating a parameter's object as local storage, so a helper can write a personal row into an output object its caller passed in; a stream sink held in a local inferred from `controller.sink`; and SQL run through a database method stored in a local, such as a bound `unsafeQuery`. The owner also deferred one runtime gap the eighteenth review found (owner, 2026-12-20): unguarded lookup facts. `PrivacyScopes.resolveWithFacts` hands the route its lookup's facts unsealed, and nothing checks that they come from the caller's own rows. The 13 current lookups read only the caller's own rows; until the next change guards them, a new or changed lookup needs manual review against this rule. The twentieth review added four checker gaps: rule 7 missing destructuring assignments (`(a, b) = ...`) to outer variables; rule 4 accepting a fragment whose required condition text is present but no longer joined by `AND`; the attempt-slot check looking for subclasses only in the declaring file, not its part files; and a `StreamController.broadcast` controller held in an inferred local, whose sends the send check does not see.

  Every rule has failing fixtures and production-shaped passing ones. The failing fixtures include:
  - a foreign-character existence flag from an internal run sent through a route;
  - a skill total and a member state enum read in an internal run;
  - a generic projection helper returning rows to a route;
  - an internal run copying a result into an outer list;
  - removing each predicate condition from a real fragment;
  - the public stream subscribed outside the privacy module.

  The failing fixtures also include taking that existence flag out through a `Sealed` value outside a run, and through success against a thrown exception. The passing fixtures mirror whole workflows through to their final reply:
  - the live-session resolver, route totals with its per-response seal check, and roster labels;
  - the affiliation sweep through to the administrator's sweep report;
  - sign-in and the link refusal after fresh proof;
  - remote sign-out, main selection and unlink;
  - the assignment search, Add, Remove and the last-administrator refusal;
  - the call log's failure reply. Each moved read also gets a runtime test with two accounts. The existing boundary tests stay. Their owner lists gain exactly one file, `lib/src/privacy/fragments.dart`, for the tables it filters: `esi_call_log_entry` and `character_affiliation` in `esi_call_log_boundary_test.dart`, and the assignment tables in `capability_boundary_test.dart`. Run callbacks that read those tables stay in today's owner files. The catalogue names tables as `PersonalTable` enum values, never as SQL text, so it needs no owner entry. Each boundary test's negative fixtures for unrelated files stay.
- **Rejected:**
  - A rule on internal-read return types (round-2 design), because personal numbers and flags passed it and sign-in, jobs and totals couldn't satisfy it.
  - Runtime tests only, because they miss code no test calls.
  - A text search, because it misses SQL built from constants.
  - Type-resolved analysis, because the sealed type does the provenance work and rule 11 makes name matching unambiguous.
- **Reversal cost:** high (every exit and internal read is built on it)
- **Important:** yes, binds future changes
- **Chosen by:** user (owner, 2026-12-18: D2 A, static check plus runtime tests; Q1 A, check the exits, seal unscoped reads, unseal only in the privacy module for named cases). The rule list and fixtures: agent.

### D3: One threshold setting

- **Choice:** `KANAME_PRIVACY_MINIMUM_MEMBERS`, read once in `serve` next to the trusted proxies. Unset means 5. A value that isn't a whole number, or is below 5, throws a `StateError` naming the setting, so start fails. `PrivacyThreshold` owns the value and the release rule (`released(eligibleAccounts)`). An aggregate is computed inside the aggregate entry point's callback, so it is sealed. Each row carries its count of eligible distinct accounts, and `Delivery.release` opens only the rows that pass and drops the rest. Public routes are not personal aggregates: today only authenticated routes face the threshold (`esi_call_log_store.dart:421-437`). A public route's row is released whatever its account count, even when the setting is raised, so a single unattributed public probe still appears. A fixture mixes public and private routes. An unset or empty value means 5, because Compose forwards an unset variable as empty. `deploy/compose.yaml` passes `KANAME_PRIVACY_MINIMUM_MEMBERS: ${KANAME_PRIVACY_MINIMUM_MEMBERS:-}` to the server, next to the other optional settings (`deploy/compose.yaml:91-107`). `deploy/.env.example` lists it commented out with its default, `deploy/README.md` documents it with the other `.env` settings, and `tools/kaname_tools/test/compose_config_test.dart` checks that the server service receives it. A server test parses the forwarded values: 8, empty, `3` and `five`. The shared calculation across authorised readers stays, and the seal check stays per response (`esi_call_log_endpoint.dart:147-160`): moving the threshold comparison doesn't move that check into the shared calculation. The call log keeps its eligibility SQL and released values. Only the comparison moves, and its constructor argument goes away. "Aggregate" means a count or sum over personal rows the reader may not see one by one. Counts of members in a group the reader may list are not aggregates.
- **Rejected:** One setting per aggregate, because an operator could lower one by mistake and each new aggregate would need its own key.
- **Reversal cost:** medium (an operator-facing key)
- **Important:** yes, binds future changes (config key)
- **Chosen by:** user (owner, 2026-12-18, D3 A). The key name and the definition of an aggregate: agent.

### D4: A scoped stream closes when its viewer loses the right

- **Choice:** `ScopedDelivery` (privacy module) is the only code that subscribes to a scoped topic. It holds the stream's scope, an `open` flag, one delivery in flight at most and one `pending` bit.
  - A message whose class and account the scope doesn't allow is dropped.
  - An allowed message sets `pending`, which coalesces any number of messages. If nothing is in flight, a delivery starts.
  - A delivery clears `pending`, makes the scope again in a short transaction (one lookup), then re-reads through it. When the read finishes, the result is discarded if `pending` was set meanwhile (a newer state exists) or `open` is false. Otherwise the stream checks the scope again at send time, in one short transaction that covers the result's subjects as well as the signer.
  - Every scoped read returns, with its result, the subjects it contains: each character and its ownership generation.
  - The check takes the viewer's `member_account` row `FOR SHARE`, then the exact session row `FOR UPDATE`, as `lockSession` does. The session lock is write-compatible from the start, so an expiry deletion never upgrades a shared lock, and two checks on the same session run one after the other. That is the existing account-before-session order (ADR 0020; `sso_sessions.dart:855-898`).
  - Every write that detaches a character, transfers one or ends membership takes the account row `FOR UPDATE` through `lockAccountMains` (`sso_sessions.dart:860-872`). That includes unlink (`member_accounts.dart:413-440`) and verified transfer (`sso_sessions.dart:963-1023`). So those writes and the check are ordered against each other.
  - Under the locks, one query checks that the session is live and that every subject is still linked to the account and on the same generation. The check runs at read committed, as a new statement after the locks are granted, so it sees every change committed by a writer it waited for, as the bulk session revocation does (`session_management.dart:201-214`).
  - The blocked rule belongs to the read, not to the check. Each read records, with each subject, whether it required the character to be unblocked. The call-log read does. The roster and saved-access reads list blocked linked characters on purpose (`member_roster_store.dart:107-122`; `member-accounts`), so they don't. The check applies only the recorded rule, so an unchanged allowed result with a blocked character doesn't fail forever.
  - If any subject fails, nothing is sent: the stream discards the result, sets `pending` and reads again.
  - The check takes no character advisory locks. It never waits on one while holding the account row, so it can't deadlock with writers, which take character locks first (ADR 0020).
  - While it holds those locks, the stream checks `open` and `pending` again, then hands the result to the synchronous controller and commits.
  - A "send" is that synchronous `add` on the controller.
  - A sign-out, remote revocation or expiry deletion of that session deletes the row, so it waits for the lock, and the lock is held only for the handoff. Either the send happens before the revocation commits, or the check sees the session gone and nothing is sent.
  - A cancellation, a closure after a failed publication, or a newer wake-up received during the check sets `open` false or `pending`, and that suppresses the send.
  - If the check fails, nothing is sent, and the stream closes and logs "no longer allowed".
  - A successful check only reads. If it finds the session expired, it deletes that exact row without reading the clock again, then commits, as admission does (`sso_sessions.dart:433-440`, `467-489`; `esi-sso`). Only after that commit does it close the stream as "no longer allowed". If the deletion or its commit fails, nothing is sent and the stream closes as "unavailable". That is not logged as a loss of authority. So a read that began before the viewer lost the right is never sent, which matters for revoke in `member-consent` (owner, 2026-12-18).
  - Scoped messages are published only after their change commits (D2 rule 9). So every wake-up a stream processes comes after a commit, and the read it starts sees that commit.
  - A wake-up can still arrive after a read that started before its commit has been sent. Then that read went out first, and the next read sends the newer state.
  - This is how the change meets ADR 0014's purpose, that "a late message never resends a replaced value": a message always causes a fresh read, never a resend of something held. Every commit is followed by a delivery that read after it, and deliveries go out in read order. ADR 0027 qualifies ADR 0014 for scoped streams: an older read may go out just before the newer one when a wake-up arrives late, and the newer state always follows (D12).
  - **Failed publication.** The bus posts in-process only (`MessageScope.local`, `serverpod_realtime_bus.dart:72-79`), and an install has one server process (ADR 0009). If publishing a scoped wake-up fails after commit, the privacy module closes every open scoped stream for that account and class, with the log reason "wake-up lost". The client reconnects and reads fresh. The mutation's reply is unchanged, because its change did commit. A test uses a failing publisher with no later message and asserts the stream closes.
  - **Commit outcome unknown: the settlement gate.** One `SettlementGate` per process owns this. It publishes nothing late.
    - If a transaction with queued wake-ups throws after its write began and the module can't confirm the outcome, it publishes nothing and doesn't claim the change committed. The mutation's reply stays the existing failure, even if the change later turns out to have committed.
    - **Closed first, synchronously.** Before it awaits anything or closes a listener, the gate marks the queued accounts and classes gated, with no watermark yet. Scoped stream registration checks the gate in the same synchronous step that adds the stream to the registry. So an admission that resolved its scope before the closure, but registers after it, is refused, and one that registered before it is closed with the rest. Then the gate closes every open scoped stream for those pairs ("change unconfirmed").
    - **The watermark is a transaction the gate assigns itself.** On a new connection, the gate runs a transaction that calls `pg_current_xact_id()`, which assigns a new id, and commits. That id is the watermark W. Transaction ids are assigned in increasing order, and the outstanding writer got its id at its first write, before the failure was seen. So its id is below W. Snapshot `xmax` is not used: it is one past the highest completed id, so it can sit at or below a writer that is still committing.
    - **Reopening.** The gate polls `pg_snapshot_xmin(pg_current_snapshot()) > W` on the injected clock's retry schedule. `xmin` is the lowest id still active, and every id below it has committed or rolled back (PostgreSQL 16, section 9.26.9). W itself is complete, so the condition holds only when every transaction below W has settled, including the outstanding writer. It doesn't depend on any later write, so a quiet install reopens. A stream opened after that reads committed state, so no wake-up needs publishing.
    - **Several outcomes.** Each pair keeps a count of unknown outcomes still waiting for a watermark, and the highest W it has received. It reopens only when that count is zero and its highest W has passed. A second unknown outcome during recovery raises the count at once, so an earlier recovery finishing can't reopen the pair.
    - **One recovery owner.** The gate runs one database attempt at a time: assigning a watermark or polling. If an attempt fails, including the first one, while the database is down, the pairs stay gated and the attempt retries on the schedule. A connection whose close hasn't finished blocks the next attempt, as `AdmissionConnectionAttempt` does (`admission_connection_attempt.dart:30-34`, `57-76`).
    - **After a restart** the gate starts closed for all scoped streams, with one pending outcome for the whole process. `serve` builds the gate before it registers endpoints, so the listener can't admit a scoped stream first (`server.dart:133-141`). The boot watermark is assigned the same way. Admission stays refused until every transaction older than it has settled. That includes leftovers from the previous process, whose backend may outlive its connection (`admission_recovery.dart:10-18`). Unrelated long transactions also hold it closed. One server process uses the database (ADR 0009), so those are almost always the old process's leftovers.
    - **Bounds.** State is one entry per gated pair (pending count and highest W) plus the boot entry. That's at most accounts × classes, and it never grows with transactions or retries. There is one attempt in flight on one connection and one retry timer. The gate logs "waiting for earlier transactions" once per minute on the injected clock while anything stays gated. Shutdown cancels the timer and closes the connection. Nothing needs to survive, because the next start gates everything.
    - Tests use the approved test topic and the injected clock. A test holds a transaction at commit, reports the unknown outcome, tries a replacement stream (refused), then commits with no further change: a stream opened after the gate reopens reads B. The rollback branch is covered too. A restart test holds an old-connection transaction at commit, builds a fresh gate (the in-memory state is gone), asserts scoped admission is refused, releases the commit or rollback, and asserts the stream then opens on the settled state. A two-transaction test settles them in both orders and asserts the pair stays closed until both have settled. A newest-id test has the outstanding writer hold the newest assigned id, with no unrelated write completing before the replacement attempt. It runs against the real database barrier, not a fake returning chosen values, and asserts admission stays closed until settlement, then checks the first read after both commit and rollback. Further tests hold the first watermark attempt, fail it, and add a second unknown outcome while an earlier recovery is finishing. None may let a replacement in early. A failing-poll test asserts the gate stays closed and runs one attempt at a time. All assert admission results and poll counts, not elapsed time.
  - Tests cover separately a publish attempted before commit (refused by rule 9, and nothing published on rollback), a late wake-up, a failed publication and an interrupted read. A further test removes the right between the read and the send: nothing is sent and the stream closes. It holds the finished read on an event barrier, revokes, then releases it. A third test holds the send-time check after it has seen the live session and the lock is held, then starts a revocation. It asserts that the revocation waits until the handoff, and that the send comes before the revocation commits. Tests also cancel, and close after a failed publication, during the send-time check, and assert nothing is sent. Subject tests use the test topic over the call-log read: the result holds an alt's receipt, another session unlinks or transfers the alt, and the wake-up is held back. The old result must not be sent. Two variants order the race both ways: the check takes the locks first and the unlink waits, or the unlink holds the account lock first and the check must see its commit. Injected-clock tests cover expiry during delivery followed by a backward clock step, and a deletion whose commit fails. Another test runs two deliveries on the same session as it expires: both send nothing, the deletion is durable, and neither reports "unavailable".
  - When the session ended, was revoked or lost its character, the stream sends nothing, sets `open` false, removes the bus listener, closes and logs "no longer allowed".
  - After a delivery, sent or discarded, if `pending` is set, one more starts. While messages keep arriving faster than one read, the stream sends after the first read that no message interrupts.
  - Cancellation sets `open` false and removes the listener at once. A read still running is discarded when it finishes.
  - As the public stream does today (`static_data_endpoint.dart:164-187`), a scoped stream subscribes before its first read, so no message falls between the two. Ordering tests hold the old read on an event barrier and release it only after `ScopedDelivery` has processed the wake-up (pending set), not merely after the publish call returned.

  This change adds no client endpoint on a scoped topic (S5), so no browser transport opens. The web-session rule that streams are bearer-only stays.
- **Rejected:** Keeping the stream open and dropping what the viewer may no longer see, because a stream of a revoked session would stay authorized forever. One delivery per message, because work then grows with the publish rate and deliveries can finish out of order.
- **Reversal cost:** low
- **Important:** yes, binds future changes (every scoped stream)
- **Chosen by:** user (owner, 2026-12-18, D4 A). Coalescing and the in-flight bound: agent, after design review round 1.

### D5: Class names in `kaname_core`, column catalogue on the server

- **Choice:** `kaname_core` declares `DataClass` (`charactersAndAlts`, `corporationAndAlliance`, `memberStateAndGroups`, `esiRequestHistory`, `skills`, `signedInDevices`, `permissions`), each with `ownOnly`, plus the `ScopedMessage` contract (class and account) and a `resolveDeliveryScope` that takes the viewer's delivery scope. The server's `lib/src/privacy/catalogue.dart` holds `const` maps:
  - each table column to a class, `org` or `internal` (an `internal` column is `steering` or `secret`, D14), and each personal table to its owner column or owner join;
  - each protocol model to `personal`, `org`, `public` or `outcome`.
- **Rejected:** Everything on the server, because the app's policy editor in `sharing-policies` would need a second copy of the names.
- **Reversal cost:** medium
- **Important:** yes, binds future changes (shared contract)
- **Chosen by:** user (owner, 2026-12-18, D5 A)

### D6: Make each delivering scope from a lookup the path already does

- **Choice:** No path gains a lookup. Each delivering scope replaces a lookup the path already makes, in the same transaction. Admission checks stay where they are. No cache.

  | Read | Admission checks kept | Delivering scope made from |
  |---|---|---|
  | Call log own rows | Busy slots | `viewerById` inside the store's transaction |
  | Route totals | Busy slots; capability gate | none: computed in the aggregate entry point and sent by `Delivery.release` |
  | Roster page and ordered | Ingress slots; busy set | `viewerById` inside the repeatable-read transaction |
  | Roster labels (`MemberRosterEndpoint.labels`, `MemberRosterStore.labels`, `OrganisationLabels.collect`) | The batch stays bound to the exact account and session, used once, and limited to subjects the authorized roster selected | The request's authentication. That RPC makes no `viewerById` call (`member_roster_store.dart:287-300`). Its live lookup is in authentication: `SsoSessions.authenticate` runs `_liveWithin` (`server_sso.dart:190-195`, `sso_sessions.dart:164-195`, `247-262`). Authentication becomes a privacy entry point: on success it binds a `PrivacyScope` to that exact `MethodCallSession` in an `Expando`, and `PrivacyScopes.ofRequest(session)` returns it with no database call. Only method-call sessions get one; stream sessions don't, and a scope is never stored in the label cache. `collect` keeps its one-use batch bound to the account and session, waits for the public lookups with no transaction open, and delivers through `Delivery.scoped`. Tests call the RPC through authentication: revoked session, another session of the same account, another account, a spent reference and the original session, and count the live lookups: one for a bearer request and two for a cookie request, where the `staleSession` middleware's existing check (`server.dart:122-126`; `sso_route.dart:2155-2187`; `sso_sessions.dart:265-275`) stays as it is. The label store and resolver add none. The middleware's session never supplies the endpoint's scope. Public organisation names don't make another session's selection public |
  | Viewer (`/auth/esi/viewer`) | Standing via the gate | `viewerForRefresh` inside its transaction |
  | Signed-in devices | `listAccount` reservation (returns an account number, an outcome) | the page snapshot's live-session read, turned into `PrivacyScopes.byDigest` |
  | Skills | Pre-gate membership through the first scope's own-identity table. Today the viewer and the target membership are two lookups (`sso_skills.dart:103-136`); the target fact becomes a projected column of the viewer lookup, so the refusal before the gate comes from one statement | `viewerForDispatch` inside admission, which also issues the `CharacterRead`; the transaction ends before the EVE call |
  | Group index, people, search, Add, Check, other group edits | References, search charge, the gate's exact projection | `AssignmentScope` from the gate's permit and the same projection |
  | Character permission details and unlink consequence (`sso_route.dart:494-559`) | The 8 s operation budget (`character_permission.dart:175-210`); the access lock on the removal branch only (`sso_route.dart:507-537`) | `actorTargeting` inside the operation's transaction. Details read the identity, permission and consequence through `OwnRead.run` with `scope.readKey()` (D14). Removal locks, reads and erases inside `scope.mutate` on `scope.own(character)` |
  | Permission-request preparation (`sso_route.dart:774-823`, `server_sso_grants.dart:128-170`) | Session match | `viewerForKey` inside the preparation's transaction, then the selected character's identity and current permission read through `OwnRead.run` with `scope.readKey()` (D14) before the pending approval is created |
  | Approved-character check, including the native selector (`sso_route.dart:878-945`, `character_action.dart:48-61`) | Session match, stale-target check | `viewerByKeyIn` inside its transaction; the identity rows are read through `OwnRead.run` with `scope.readKey()` (D14), so another account's approved name is never read |
  | Character move and take intent (`sso_route.dart:2085-2120`, `sso_handoff.dart:237-300`) | Session match; the change gate | The move reads the selected identity through `OwnRead.run` in the transaction its scope came from. The take intent makes its scope from `viewerById` on the caller's `LiveViewer` inside one transaction, and reads the selected row and its assignment there through `OwnRead.run` with `scope.readKey()` (D14); its old live check is that lookup, so no lookup is added |
  | Own capability summary (`access_group_store.dart:51-74`) | none | the gate's summary projection, turned into a `permissions` scope for the viewer's own rows |
  | Handoff preparation, with or without a device proof (`sso_route.dart:1897-1934`, `2018-2028`) | The route's `viewerForKey` or `viewer` and character selection. The selected character's facts (on the account, revision) become projected columns of that viewer lookup in one statement instead of a separate select (`sso_route.dart:1897-1934`), so `notAuthorized` against `staleTarget` (`sso_route.dart:586`, `2341-2350`) comes from the same snapshot as the live session | the handoff's own repeatable-read live check (`sso_handoff.dart:83-118`), turned into the scope; `sourceEpoch` is an own-character result sent with `Delivery.scoped` |
  | Handoff reconciliation of an existing reservation (`sso_handoff.dart:282-294`) | The device's own proof | `confirmSelected`'s transaction and proof checks (`sso_handoff.dart:163-200`); the owner fingerprint and assignment generation are a proof-bound reply (D11) |
  | Handoff completion of a new reservation | The device's own proof | the target checks in `sso_handoff.dart:368-428`, `568-624`; the same proof-bound reply |

  `PrivacyScopes` runs each existing lookup inside an internal run and opens the result as the scope, one of D2's named cases. The session reservation and the capability gate's decision are opened the same way as admission decisions about the caller's own standing. Tests count lookups per path with an injected counter and assert they equal today's count.
- **Rejected:** A per-session cache for a few seconds, because a revoke would lag and every path already looks up the session.
- **Reversal cost:** low
- **Important:** yes, changes behaviour users see if wrong (stale access)
- **Chosen by:** user (owner, 2026-12-18, D6 A). The per-path table: agent, after design review round 1.

### D7: ADR 0027 records the design

- **Choice:** ADR 0027 "Privacy scope and data classes" records D1 to D6, D8, D9, D11 to D14, the class list (S2), the member definition (S3) and the worker rule (S6), which closes the privacy part of R56. ADR 0006 and ADR 0014 stay unchanged. The architecture index names 0027 as their implementation, and the ADR 0012 row stops listing the privacy scope as open.
- **Rejected:** Amending ADR 0006, because accepted ADRs are immutable here.
- **Reversal cost:** low
- **Important:** yes, binds future changes
- **Chosen by:** user (owner, 2026-12-18, D7 A)

### D8: Unscoped work goes through named entry points

- **Choice:** Unscoped work runs through named entry points, each with a sealed result and an `Opener` callback (`OwnRead`'s callback gets a key instead):
  - `PrivacyScopes` makes a scope;
  - admission covers the capability gate and session reservation;
  - `scope.mutate` covers the caller's own writes;
  - issuance covers sign-in, link and handoff;
  - aggregate release covers route totals;
  - `OwnRead.run` covers reads of the caller's own account (D14); its callback gets an `OwnKey`, not an `Opener`, and the key binds the SQL;
  - `Internal.run(work, reason, ...)` covers background jobs and maintenance only (rule 15).

  Each callback returns `commit(result)` or `abort(result)`. Abort rolls the transaction back and still releases the result through its case. This keeps today's rollback-and-refuse paths:
  - expiry checked again after writing the vault and holder (`server_esi_vault.dart:58-115`);
  - an approval refused after saving consent (`server_sso_grants.dart:379-428`);
  - a link refused after deleting the former account's sessions (`member_accounts.dart:237-287`);
  - a permission removal undone when the acting session expires (`sso_route.dart:565-583`).

  The opposite case stays too: an admission that finds an expired session commits the deletion, then returns the denial. Passing fixtures cover the post-write expiry cases (`connected_sso_test.dart:554-624`: 403 with the original vault and holder intact).
  - **Exact-session end.** `SessionEnd.byReference(ref)` and `SessionEnd.byBearer(digest)` are a mutation case of their own, with no scope, because they must work when the original session is gone. Ending by reference works without a cookie, or with another session's cookie (`sso_route.dart:1821-1853`). Ending by bearer must succeed again on a retry (`sso_sessions.dart:846-852`).
    - The supplied reference or bearer digest is the only target. Each deletes exactly that session.
    - Each keeps today's origin checks and lock order, and gives the same confirmation whether a row was found or not.
    - Each returns no session data and authorizes nothing else.
    - Passing fixtures cover both transports, a missing cookie, a replacement cookie, an absent row and a native retry (`sso_session_end_test.dart:281-343`, `497-529`, `572-588`; `connected_sso_test.dart:2441-2465`).
  - **Replies that need the mutation's own snapshot.** A mutation callback returns `commit(outcome, reply: bound)`. `bound` is an assignment projection built inside the same transaction through `assignmentScope.project(open, ...)`, the only way to make one, and tied to that assignment scope. After commit, `Delivery.assignment` releases the outcome and the bound projection together as one `AccessMutation`, and only for that scope. The status, revision and insertion flag come from the outcome. The pinned person and the committed group receipt come from the projection. The model as a whole is not catalogued as an outcome. This covers:
    - Add and Check with the pinned person (`access_group_store.dart:620-650`);
    - rename, rights changes and removal with the group receipt (`access_group_store.dart:828-858`);
    - self-removal and archive, which omit the receipt as today.
  - **Work after commit.** Issuance and mutations can register a private post-commit action, which runs only if the transaction commits and is never sent to the requester. Sign-in and linking use it to queue the first-known affiliation lookup for a newly inserted identity, as today (`member_accounts.dart:124`, `214`, `280-283`; `sso_sessions.dart:650-675`, `841`). It doesn't run on rollback or for an existing identity, and a queueing failure is logged and doesn't fail the sign-in (`org-affiliation` "First-known character lookup"). Fixtures cover sign-in and linking (`affiliation_identity_hook_test.dart:241-345`).
  - **Token refresh during a character read.** A `CharacterRead` carries its admitted authority into the vault: `characterRead.refresh(...)` runs the pinned-identity, grant and vault reads (`server_sso.dart:117-127`, `server_sso_grants.dart:497-555`, `server_esi_vault.dart:169-213`, `259-273`) as its own entry point.
    - Each step runs in its own transaction, as today, with the pinned ownership and vault generations checked.
    - There is no EVE call inside a membership transaction.
    - If EVE reports a verified transfer after an unlink, the transfer is written inside that entry point with commit or abort. The caller gets only a usable bearer or a refusal about its own character.
    - A passing fixture needs a real token refresh.
    - **Vault admission** (amended after the tenth pre-ship review, owner option A, 2026-12-19). A refresh gets its right only from a vault operation an admitted read opened. A request's `CharacterRead` runs each vault call through `read.vault(() => ...)`, which takes only an operation that returns a `VaultResult`. That call marks the operation as admitted for that read's character. Inside it, and nowhere else, `PrivacyScopes.refreshOf(character)` makes the refresh read the vault store and the grant check use. Outside an admitted operation, or for another character, `refreshOf`, `refresh` and `write` throw. A request's read never refreshes, and a refresh read opens no vault operation.
      - Refresh results stay inside the vault: the refresh steps run only in the vault store (`server_esi_vault.dart`) and the grant check (`server_sso_grants.dart`). Only the vault's own `VaultResult` leaves the operation. The results are contained by where the steps may run, not by a `Sealed` wrapper.
      - The sign-in and character-management callers that take or park a vault token (`sso_handoff.dart`, `sso_skills.dart`) get their read from `OwnKey.ownCharacter`, which finds the character on the key's account.
      - Rule 12 of the bypass check fails on a vault take, inspect or park outside a `vault` call's operation, and on `refreshOf` outside those two files. Failing fixtures cover each; a runtime fixture covers each throw (`vault_admission_test.dart`).
  - **Assignment references.** The assignment admission entry point gives an opaque `ReferenceContext`, bound to the exact session, from the per-session secret (`group_references.dart:46-90`). It has no public member and is never opened for delivery.
    - Assignment projections use it to seal controls, removal references and paging cursors (`access_group_store.dart:1030-1095`).
    - Add selections keep the identity, account, character, ownership generation and membership revision (D13) inside the sealed reference (`access_group_store.dart:360-371`). Both search projections select `membershipRevision` in place of `authorityRevision` (`access_group_store.dart:280-285`, `307-311`), and so do the encoder and `_selectionIssue` (`654-718`).
    - Assignment commands use their own sequence, `AssignmentCommand.run(permit, context, selection, callback)`. The permit is the preliminary reference admission.
      1. Inside the protected operation, it decodes the selection with the context (`access_group_store.dart:679-784`).
      2. It takes the existing locks in today's order: character, then accounts, then the acting session and group (`access_group_store.dart:750-827`).
      3. It repeats the authoritative admission under those locks.
      4. Only then does it build the `AssignmentTarget` and the assignment scope that the callback and projection use.

      If the delegation or session is revoked while the command waits for locks, the final admission refuses. Fixtures cover Add, Remove and Check, including that revocation.

      The existing capability boundary check recognizes callback shapes, not just owner files: `_command` with six callback arguments, `_admit` with two, and the permit's position (`capability_boundary_test.dart:356-366`, `508-548`). Those checks move to the `AssignmentCommand.run` shape, and their negative fixtures stay.
    - The search's result snapshot is still authorized separately after charging (`access_group_store.dart:888-913`).
    - Passing fixtures cover a reference used from another session, a changed role, a moved character, and a revocation after charging (`group_search_limit_test.dart:188-216`).
  - **Receipt append.** The ESI scheduler's receipt sink (`server_esi_runtime.dart:30-38`, `scheduler.dart:161-194`) records under a `ReceiptAttribution` fixed at dispatch admission. It takes one of three forms. An attributed receipt holds the account, character, ownership generation and the account's exclusion stamp admitted then (`sso_skills.dart:79-89`, `137-155`). A public receipt has no owner. An unattributed authenticated receipt is a known authenticated operation refused without a principal (`scheduler.dart:175-190`, `214-233`). The stamp is not resolved again at append time (`character_receipts_test.dart:25-40`). Public receipts stay eligible for public totals. Unattributed authenticated receipts stay out of private totals and individual reads (`esi_call_log_test.dart:351-381`). `attribution.record(...)` is its own entry point. It writes the receipt as attributed (`esi_call_log_store.dart:70-117`), with no new scope check at append time, so a receipt delayed past an unlink or transfer still lands against its original attribution. It returns nothing. A fixture delays a receipt past a transfer.
  - **Session activity.** `SessionActivity.sample(digest)` is a best-effort entry point. It runs in its own transaction with the exact live-session predicate (`sso_sessions.dart:165-232`; `sso_route.dart:588-594`, `1807`). It returns nothing, and its failure is logged without changing authentication or the operation's result (`esi-sso`). A fixture fails the update after admission.
  - **Target checks before locks (a change to these paths).** Today main selection, unlink and Undo lock the characters and the account, check the actor, and only then look up the target (`member_accounts.dart:334-348`, `510-525`). `lockAccess` starts with `lockCharacters` before it finds the selected identity on the viewer's account (`sso_sessions.dart:548-579`). The callers pass the supplied character number straight in (`MemberAccountEndpoint._change`; Undo at `sso_route.dart:367-381`; permission removal at `sso_route.dart:507-537`).
    - The change: the scope's first lookup for these routes projects one more fact, `targetOwned` (`EXISTS` an identity with that character number on the viewer's account), from the live-session query it already runs. It is a projected column, never a `WHERE` condition, so the actor's row comes back whatever the target is. That is one column on an existing round trip, not a new lookup, so D6's budget holds.
    - The actor is resolved first, as `_live` does today: a missing session refuses, and an expired one has its exact row deleted and committed before expiry is reported (`sso_sessions.dart:415-445`, `467-489`; `esi-sso`). Only a live actor goes on to the target fact.
    - A foreign or missing target then gets the same refusal before any character lock is taken.
    - The authoritative checks stay under the locks: actor, target membership, blocked state and generation.
    - A contention fixture holds a foreign character's lock. For main selection, unlink, Undo and permission removal, including their supported older request forms, it asserts that the refusal doesn't wait for that lock, and that a foreign target and a missing target give the same result. Further cases use an expired actor with a foreign or missing target, then step the clock back: the session deletion is durable, no target lock is taken and nothing changes. The deletion-failure case stays.
  - The affiliation sweep keeps its boot-local owner: `AffiliationRuntime._latestSweep` (`affiliation_runtime.dart:145-152`, `189-218`), read by the administrator report (`install_admin_reads.dart:74-86`). The runtime sets `running` before the run starts. Inside the run, the issue callback becomes a counter local to the run, and the run returns a `SweepEnd` outcome: completed, completed with issues, or interrupted. `SweepEnd` is a catalogued operational enum, opened by `BackgroundWork` because it holds no personal field. A fault (`InternalRunFailed`) sets `failed`. The runtime assigns the terminal phase and timestamps outside the run, in its `finally` block as today. So the running state, the terminal update on failure or interruption, first-known isolation and the reset on restart all stay. Identities, observations and per-person failures never leave the run. The passing fixture runs the sweep through to the administrator's report reply.
  - Helpers called inside take the `Opener`. Examples are `_live`, `readExactProjection` and the affiliation store's identity reads. Rule 7 forbids function and collection parameters on them, so their signatures change, and the passing fixtures show the new shapes. `_live(open, digest, endpoint)` returns a `LiveRow` that carries the activity facts (`lastUsedAt`, `bucket`) in place of the `onActivity` callback. `readExactProjection(open, ExactProjectionQuery query)` takes one typed query value that holds the SQL choice and named parameters as fields, and returns typed rows in place of a decoder argument. Such a helper may return any type, because its caller is always another run callback or `Opener` holder, and the run's result is sealed.
  - A mutation whose reply depends on its write runs as `scope.mutate(reason, target, (open) => outcome)`. The target is one of:
    - `scope.own(...)`, checked through the scope's own tables in the same transaction;
    - `assignmentScope.target(...)`, checked through the assignment scope;
    - a `ProvenCharacter`, which the privacy module makes only from fresh EVE proof of that character.

    The result opens through `Delivery.outcome` only as an outcome type the catalogue lists. Its fields are enums, revision tokens and identifiers from the caller's own scope, never another account's values. This covers:
    - remote sign-out: absent, revoked or bulk done (`session_management.dart:174-235`);
    - main selection and unlink: refused, main required, main changed, unlinked or self-unlinked (`member_accounts.dart:324-410`);
    - assignment changes: inserted, replaced, last-administrator refusal or removed (`access_group_store.dart:590-650`);
    - link outcomes after fresh proof (`member_accounts.dart:174-285`, `sso_route.dart:1641-1654`). The target is a `ProvenCharacter`. It proves identity only: eligibility to move the character is still decided by today's rules inside the run. A character on an account with more than one character gives "on another account". The only character of an eligible standalone account is absorbed (`Linked(absorbed: true)`). The transfer, blocked-character and product-data refusals stay as they are. A caller naming a character without proof reaches none of these.
  - A mutation that answers with a person, such as Add and Check, also reads that person through the assignment scope in the same transaction.
  - Static-data import needs no run, because static tables are public.
- **Rejected:**
  - Exempting functions by file in an allowlist, because a list drifts from the code and the purity check rejected the same idea.
  - A typed token with safe return types (round-2 design), see D2.
- **Reversal cost:** medium
- **Important:** no
- **Chosen by:** agent

### D9: The assignment exception is a scope derived from the gate's permit

- **Choice:** `scope.forAssignment(permit, role)` returns an `AssignmentScope` only for an access-admin or group-management admission on the selected group. It offers the fragments and fields the current `groups-and-capabilities` requirements give each role, and no others:
  - a manager gets names, portraits, positions among equal names, own-row flags, controls and the group's member count;
  - an administrator additionally gets the main, member state and eligibility, plus the manager count of an ordinary group or the active-administrator count of the protected group, as today.
  `GroupMatch`, `GroupPerson`, `GroupAccount`, the index rows and the `AccessGroup` receipt are built only with it. That includes the pinned person in Add and Check results and the committed group receipt on rename, rights changes and removals (`access_group_store.dart:842-858`). The index without a selected group takes an `AssignmentScope` for the viewer's role, not one group: an administrator sees every group, and a delegate only the groups they manage, through the same management join (`access_group_store.dart:924-952`). There is no accessor for affiliation, account numbers or a whole-query total.
- **Rejected:** Treating group people as org records, because that would let any group reader see them.
- **Reversal cost:** medium
- **Important:** no (keeps ADR 0025 and the current replies unchanged)
- **Chosen by:** agent

### D10: The performance budget is measured by an opt-in benchmark

- **Choice:** `server/kaname_server/benchmark/privacy_scope_benchmark.dart` is run by hand against the test database. Its fixture is 100 accounts, 300 characters (3 per account) and 3,000 call-log receipts (10 per character). It times four reads: the access summary, the call log's own rows, route totals and the group index. Each run makes 30 warm-up calls and 300 timed calls per read, and reports the median and p90. The same file runs on origin/main and on the branch, 15 runs per tree in alternation, and each read is judged on the median of its 15 run medians. Budget: no added lookup (D6) and at most 5% on that median. The fragments are subqueries Postgres inlines; the benchmark confirms it. CI asserts lookup counts, never times. The result, with the spread of run medians, is recorded in the PR.
- **Amended:** The first version named 1,000 accounts, 5,000 characters, 100,000 rows, p95, and the roster reads, group people and search. The owner judged the run above and chose to record it as it ran, with no full-size rerun (owner, 2026-12-19).
- **Rejected:** A timed gate in CI, because AGENTS.md rule 7 forbids it.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent (the budget numbers were in the early report); the amended size and reads: user (owner, 2026-12-19)

### D11: Issued credentials are a named unseal case

- **Choice:** Sign-in runs inside the issuance entry point, and its result is a `Sealed<IssuedCredential>`. `Delivery.issue` opens it only for the request that started it, using the recipient checks each flow has today:
  - the new session bearer and its character, at sign-in (`sso_sessions.dart:801-838`);
  - the Undo proof, to the initiating session (`member_accounts.dart:54-62`);
  - held web outcomes collected by proof;
  - device handoff replies: the owner fingerprint, a digest of the character and the signed owner claim (`sso_handoff.dart:15-23`, `708-714`), and the assignment generation. They go only to the device that supplied its own proof, under the handoff's target checks, including when it reconciles an existing reservation.

  Server-held EVE tokens, session digests and stored proof verifiers are `internal` columns, and no `IssuedCredential` field holds one. The session reference (`esi_session.ref`, a truncated hash made at sign-in, `sso_sessions.dart:801-809`, `1111-1116`) is different. It is a recipient-bound reference that ADR 0023 lets the session hold. It goes out in that session's sign-in outcome and its viewer reply (`sso_route.dart:1216-1224`, `1733-1741`), and ends exactly that session (`sso_route.dart:1821-1853`). It never appears in a device-list entry. Fixtures cover both sides.
- **Rejected:** Treating every proof as a secret no reply may carry, because sign-in and Undo would stop working.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D12: Scoped streams qualify ADR 0014's send-time freshness

- **Choice:** ADR 0027 qualifies ADR 0014 for scoped streams. When a wake-up arrives late, an older read may go out just before the newer one, and the newer state always follows. Every message causes a fresh read, never a resend of a held value. The condition is that the scope is checked again just before every send. So a late older read never carries data the viewer lost the right to after the read began. A test removes the right between the read and the send and asserts nothing is sent.
- **Rejected:** Freshness at send time through a per-account change counter, because it needs a new table and one more query per delivery for a guarantee only a test topic uses now.
- **Reversal cost:** low (no table; a counter can be added with the first production scoped topic)
- **Important:** yes, qualifies an accepted ADR's guarantee
- **Chosen by:** user (owner, 2026-12-18, A with the send-time scope check as a condition)

### D13: Assignment selections use a membership revision

- **Choice:** A new column, `esi_identity.membershipRevision` (integer, default 0), in one small migration. It goes up by one only when the character's account changes: detach, transfer, absorption or relink. Every A3 writer bumps it in the same statement that changes `accountId`. Assignment selections seal it in place of `authorityRevision` (`access_group_store.dart:360-371`, `654-718`). `authorityRevision` keeps its ADR 0024 role for grants and reading assignments. New selections are sealed under a new purpose, `add.v2:<admin>:<group>:<role>`, so a selection's format says which revision it holds. References are keyed by a session key stored in Postgres, so they outlive a restart (`group_references.dart:46-90`, `94-126`). A selection sealed before the upgrade, under the old `add:` purpose, is never read as a membership revision. Add refuses it as `moved`. Check opens it only to find the identity and account, then returns the pinned current assignment when one exists, so an Add committed before the upgrade can still be recovered (`access_group_store.dart:620-649`; `group_check_test.dart:53-110`). With no assignment it returns `moved`, the same for every old selection, so the old revision is never compared or shown. So group Check says nothing about another pilot's permission or reading-assignment changes, and the leave-and-rejoin protection stays (`group_assignment_test.dart:102-125`). Paired tests use real manager and administrator selections: changing only the selected character's Skills grant or reading assignment between search and Check gives the same result as the unchanged case. The existing stale-selection and Check-before-Add tests stay. A per-writer test asserts each writer bumps the revision. An upgrade test keeps the same live manager session and reference key, takes an old selection whose authority revision equals the alt's membership revision after an unlink and relink, and asserts that it can't authorize Add. Another submits an old-format Check for an Add committed before the upgrade and gets the assignment back.
- **Rejected:** Keeping today's behaviour as an accepted gap until `member-consent`; dropping the revision from selections, which removes a tested protection.
- **Reversal cost:** medium (a column and a migration)
- **Important:** yes, changes the proposal's no-migration line
- **Chosen by:** user (owner, 2026-12-18, option A)

### D14: Reads of the caller's own account are a named case, and the proven-character key is made at verification

- **Choice:** A seventh named case, `OwnRead.run(session, key, (key) => ...)`, reads the caller's own account. Its result is a `Sealed<T>` that only `OwnRead.open(session, sealed)` opens, and only for the request whose `session` ran the read. It covers the reads that steer sign-in and character management: the identity row, the character's permission and the member consequence in character details, the identity and permission in the grant request, the identity rows in the approval check and the move, and the handoff's selected row and assignment in the take intent (`sso_route.dart` details, begin, approval and move; `sso_handoff.dart` take intent). Permission removal is a write: its lock, target read and erase run inside `scope.mutate` on `scope.own(character)` (D8), not through `OwnRead`. A character the request just proved is written, never read, through its key: link and grant completion run `PrivacyScopes.mutateProven` on it (D8).
  - **Read keys come only from a live session.** `OwnKey` is a privacy-module `final class` with a private constructor, separate from `MutationTarget`. Only `scope.readKey()` makes one, for the scope's account, and it carries that scope, so its session and transaction. `readKey()` appears only as the key argument of `OwnRead.run` (rule 15), so no key lives outside a run, and a request scope (`PrivacyScopes.ofRequest`) throws on it. `MutationTarget` keeps its D8 role and rule 14 unchanged: `scope.own(character)`, `assignmentScope.target(...)` and `ProvenCharacter`.
  - **The proven key is made at verification.** `ProvenCharacter.fromProof(identity, now:, source:)` is called only on the result of the EVE token verifier's `verify` call, in the function that made it: the argument is a `final` local that is never reassigned, which the existing code narrows with `is!` (rule 15). `source` is the account and session the attempt started from, a link attempt's `LinkSource` or the requested grant's, and `null` for a sign-in. The sign-in attempt stores the `ProvenCharacter`, not the verified identity, and link and grant completion take the stored key. Before `mutateProven`, each completion refuses a key whose `claims.expiresAt` has passed on the flow's `ProofAdmission` clock, so D8's after-write expiry checks stay. `mutateProven` hands its target to the callback as `(open, proven)`, and the callback and its helpers take the claims only from `proven.claims`: a `mutateProven` callback, or a function with a `ProvenCharacter` parameter, has no `CcpVerifiedIdentity` parameter and refers to no outer one, and it refers to an outer local only when that local has a declared type (rule 15). Helpers reached from `mutateProven` take the `ProvenCharacter`: a function with both an `Opener` and a `CcpVerifiedIdentity` parameter is a finding outside `SsoSessions`' sign-in issuance and transfer (`signIn`, `_signIn`, `transferRefresh`, `transferLocked`). The key is bound to its attempt: only a request that proves the attempt reads it back (rule 8's attempt exception), and `mutateProven(session, reason, proven, source, work)` takes the `LiveViewer` this request's fresh lookup of the source session found. It throws before any work for a sign-in key, a viewer of another account or session than the key's `source`, or a viewer another request found, so a route that pairs one attempt's key with another's source fails at run time. `CcpJwtVerifier` is built only in `server_sso.dart`, and the `verify` behind a `ProvenCharacter` runs on the injected verifier field (rule 15).
  - **The scope behind a key comes from a credential.** `LiveViewer` is a `final class` with a private constructor. Only `LiveSessions.found(credential, account:, session:)` makes one, from the session row a lookup read for that credential. `SessionCredential` is a sealed privacy-module type with private constructors:
    - `SessionCredential.ofRequest(session)`, from the account and session numbers Serverpod's authentication handler set on the request (`session.authenticated`), or `null` without them. Only `SsoSessions.authenticate` builds an `AuthenticationInfo`, and nothing in the server calls `updateAuthenticated` (rule 15), so these numbers come from a bearer the request presented;
    - `SessionCredential.bearer(bearer)` and `SessionCredential.key(sessionKey)`, a secret the lookup matches by digest in its statement. A `SessionKey` is made only in the file `sso_sessions.dart`, at the bearer-digest lookup, or in `sso_route.dart` from an attempt's `sourceSessionDigest`, which only the request proving that attempt reads (rule 15). The rule is per file, so `session_management.dart`, a part of the same library, makes none;
    - a `LiveViewer` an earlier lookup found, for a recheck.

    `found(open, credential, account:, session:)` stamps the viewer with the request's `Session` and the lookup's transaction. For a request or recheck credential it refuses an account or session number that differs from the credential's own, so a lookup can't swap in other numbers, and a recheck with a `LiveViewer` stamped by another `Session` throws. `PrivacyScopes.resolve`, `resolveTargeting`, `resolveWithFacts` and `authenticate` accept only a viewer stamped with their own transaction, so a stored or earlier viewer makes no scope. `SessionById`, `viewerById`, `readExactProjection` and the capability gate's `_evaluate` take only one of these credentials, never two integers; `CapabilityGate.authorize` and `summary` use `SessionCredential.ofRequest` on their own request. Static-data admin work runs its check in a pooled session the request opens, so its endpoint reads `SessionCredential.ofRequest` once and passes that `RequestCredential` to `CapabilityGate.authorizeRequest` for the one call (Chosen by: agent). `found` may be called only in the session-row readers `SsoSessions._live`, `SsoSessions._select`, `SsoSessions.readExactProjection` and `SessionManagement._pageActor`. The capability gate's grant projection and the stream's send-time check read through `readExactProjection`, so the grant summary gets its scope, and the send-time check gets the live session and every subject, from one statement (Chosen by: agent). `SsoViewer` carries the `LiveViewer` its lookup found, and every other lookup returns that value instead of building one. No attempt holds a `LiveViewer`: a link attempt stores its source numbers as a `LinkSource`, and completion builds its `MemberActor` from the fresh lookup of the source session in its own request. Outside `lib/src/privacy/`, rule 8 forbids a field or top-level variable whose declared type is or contains (through records, typedefs or type arguments) a `PrivacyScope`, `SessionCredential`, `LiveViewer`, `OwnKey` or `MutationTarget`, except the attempt class's `ProvenCharacter` field; a field with no declared type fails when its initializer names one. A value class (a `final` class with a `const` constructor and only `final` instance fields) may carry one of these types for a single call, such as `SessionById`'s credential; the check then treats the class, and a sealed class it extends, as one of these types, so a field that holds it fails the same way. Inside the privacy module the one long-lived holder is the `LiveViewer` a `ScopedDelivery` keeps (D4), which only the stream's own `Session` rechecks, as the stamp rule allows. In routes a request is one `_withSession` session, so `OwnRead.open` sits in the same closure as its run. A `forTest` constructor of these types fails under `lib/` and `bin/` (rule 15). Rule 11 reserves the names.
  - **A key binds its SQL.** `key.table(PersonalTable.x)` is the owner-filtered fragment of D1 for the key's account, bound to `@own_account`, which only `key.query` supplies. Besides the columns a scope fragment selects, it selects the catalogue's `steering` columns: `internal` columns that steer sign-in decisions about the account's own rows. They are `esi_identity.owner`, `wasDetached`, `transferRuntime` and `transferAttempt`, and on the holder assignment `takeClosures`, `lastTakeClosureAt` and `takeOwnershipGeneration`. The flows need them for the grant policy, the approval's proof check and the take intent's epoch. Every other `internal` column is `secret` and never in a fragment (rule 4). The holder's `proofDigest` stays secret (D11): the key's holder fragment projects `proofMatches`, `COALESCE("proofDigest" = @own_proof, false)`, which `key.query` binds from its `proof:` argument, as the vault fragment projects `credentialPresent`. The own-read holder row carries the caller's own digest as its `proofDigest` only when `proofMatches` is true, and `null` otherwise, so the take intent's later checks and its write compare the digest the caller sent. The SQL comparison is not constant-time; both sides are digests of a proof the caller presents, compared on the caller's own row, so its timing tells the caller nothing about another secret. The checker tells key fragments from scope fragments by their constants in `fragments.dart` (`ownFragment`). A steering value can reach only the account that owns the row; the response builders name their fields explicitly, so no reply rule is added for them. `key.query(sql, parameters:, proof:)` runs SQL holding such fragments in the key's transaction and binds `own_account` (and `own_proof`) itself. It throws on a parameter named `scope_` or `own_`, and `scope.query` throws on `own_`, so a key fragment fails at run time under any other runner. `OwnRead.run` throws when `session` is not the key's scope's session, and runs in the scope's transaction. The key is usable only while that run is open. A key holder is an `OwnRead` callback, or a function or method with an `OwnKey` parameter. The bypass check enforces these rules on it by declaration, with no call resolution:
    - it reaches the database only through `key.query`. A `.db` access, an `unsafe*`, `execute` or `query` call on anything else, or a reference to `Serverpod` is a finding;
    - it has no parameter, and refers to no field or outer variable, whose declared type is `Session`, `Transaction`, `Opener`, `DatabaseSession`, `Database` or `Serverpod`. It refers to an outer local only when that local has a declared type, so an inferred `final pod = s.serverpod` is a finding. An `OwnRead` callback also may not refer to an untyped parameter of an enclosing function literal, such as the `tx` of `db.transaction((tx) async ...)`;
    - its SQL names personal tables only through `key.table` (rules 2, 3 and 13).

    A helper that receives the key is itself a key holder and checked the same way. A helper that doesn't receive the key gets no database handle from a key holder. Mutation and issuance callers keep their `Opener` versions of the shared reads (`CharacterPermission.read`, the identity and assignment reads); the key versions are separate functions, and both count against the line limit. Integration tests also call each key helper with a foreign or missing character, and each must return nothing, the same for both.
  - **No copies.** An `OwnRead` callback follows rule 7's run rules: it writes nothing declared outside it and throws nothing of its own. The sealed result opens only for its request: `OwnRead.open` and an entry point's `Opener.call` both throw on an `OwnRead` result whose request is not their own `Session`. Rule 8 stops a function holding a scope, credential or key from keeping any of them.
  - **Sign-in attempts.** Code reads the `@AttemptSlot` maps only by key: indexing, `remove`, `containsKey` and `length`. `.values`, `.entries`, `.keys`, `forEach` and other iteration are findings outside `SsoRoute._sweepExpired`, the expiry sweep, which apply extracts from today's inline loop in begin. Rule 8's type list gains `ProvenCharacter` and `LinkSource` and loses `CcpVerifiedIdentity` and `MemberActor`.
  - **The other generic helpers.** `Admission.decide` stays only in the functions rule 15 names. `CapabilityGate.reading` takes the `AssignmentScope` it reads for (D9). `Opener.step` runs only inside background work (rule 15). `CharacterRead`, made only by `scope.ownCharacter`, keeps its D8 role for token refresh.

  Failing fixtures: a key holder that reads through `open.session.db`, through a generated `<Row>.db`, or with an outer `Session`; a key holder that names `esi_identity` in SQL; a helper with an `OwnKey` parameter that also takes an `Opener`; an `OwnRead` callback that captures the route's `tx`; a key fragment that selects `sealedCredential` or `proofDigest`; a key fragment run through `scope.query` (a runtime test); `Delivery.public` after `OwnRead.open`; a field that stores a `LiveViewer` or an `OwnKey`, directly or inside a record; a scope made from a stored `LiveViewer` and a recheck from another request (runtime tests); a `mutateProven` callback that uses an outer `CcpVerifiedIdentity`; `LiveSessions.found` in a route; `ProvenCharacter.fromProof` on an identity read from an attempt; iteration over `_attempts` in a route handler; `OwnRead.open` or an entry point's `Opener.call` with another request's session (runtime tests); a key holder that refers to an inferred outer local or a `Database`; a function outside `SsoSessions` that takes both an `Opener` and a `CcpVerifiedIdentity`; and `mutateProven` with a sign-in key, another attempt's source viewer or another request's viewer (a runtime test). Passing fixtures mirror the details, begin, approval, move and take-intent flows, and link and grant completion taking a `ProvenCharacter` with a `Session`.
- **Rejected:** Rebuilding each of the eleven flows around the viewer's scope queries, which would mean the same guarantee at about three times the size; leaving the reads on admission, which made admission a generic back door; checking only that helpers receive the key, which a helper that ignores it passes; making the mutation targets double as read keys, which put link and grant completion under the key-holder rules they can't meet; key fragments that project facts about the steering columns, which needs a projection per flow for the same owner-only exposure; reads through a proven key, which no flow needs.
- **Reversal cost:** medium
- **Important:** yes, adds a named case to D2
- **Chosen by:** user (owner, 2026-12-19, option A: "the check must enforce that the key comes only from the live session or from the sign-in proof"; owner, 2026-12-19, option A after the Claude review: credentials only authentication makes, `LiveViewer` as a class, keys that carry their transaction and bind their SQL, sealed results, and the proven key made at verification). The second Claude review's fixes are agent choices within that decision: the separate `OwnKey` type, the `steering` column class and no proven-key reads; the third review's fixes are agent choices too: the stamped `LiveViewer`, the `own_` parameters, `proofMatches`, and the attempt as the proven key's binding; and so are the fourth review's: the privacy-module exemption from rule 8's declaration check, `Opener.call`'s request check, declared types for outer locals, the source viewer `mutateProven` checks, and the own-read holder row's digest; the value-class carrier rule was added while building the check (Chosen by: agent).

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Pull request | One PR | Scope and check apart | low | no | agent |
| S2 | Data classes | Seven: five shareable, two own-only; secrets unclassed | One Account class; devices shareable | high | yes | user |
| S3 | Member for the threshold | Distinct account | Distinct character | medium | yes | user |
| S4 | Hidden aggregates in Admin | Absent, no new UI | A note under the table | low | yes | user |
| S5 | Scoped topics | Proved with a test topic | An account-changed topic now | low | yes | user |
| S6 | Workers (R56) | Never hold a scope or deliver | Leave R56 open | medium | yes | user |
| S7 | Out of scope | Policies, consent, store, sync later | A stub policy | low | no | agent |
| D1 | Enforcement | Typed scope and owner-filtered tables | Row-level security; one repository module | high | yes | user |
| D2 | Bypass test | One `Delivery` call at every exit; unscoped reads sealed; static check plus runtime tests | Safe return types; runtime only; text search; resolved analysis | high | yes | user |
| D3 | Threshold setting | One `KANAME_PRIVACY_MINIMUM_MEMBERS` | Per aggregate | medium | yes | user |
| D4 | Scope loss mid-stream | Close the stream; one delivery in flight, one pending | Drop silently; one delivery per message | low | yes | user |
| D5 | Class names | `kaname_core`; catalogue on server | Server only | medium | yes | user |
| D6 | Scope cost | From each path's existing lookup | Short cache | low | yes | user |
| D7 | Records | ADR 0027 | Amend ADR 0006 | low | yes | user |
| D8 | Unscoped work | Named entry points with sealed results, commit or abort; `scope.mutate` with a checked target and catalogued outcomes; generic runs only in background work | File allowlist; safe return types | medium | no | agent |
| D9 | Assignment exception | Scope from the gate's permit, current fields only | Org records | medium | no | agent |
| D10 | Performance | Opt-in benchmark, counts in CI | Timed CI gate | low | no | agent; size and reads amended by user |
| D11 | Issued credentials | Named unseal case with today's recipient checks, handoff replies included | Forbid all proofs | low | no | agent |
| D12 | Scoped stream freshness | Qualify ADR 0014 in ADR 0027; scope checked again before every send | Per-account change counter | low | yes | user |
| D13 | Assignment selection fence | `membershipRevision` column, bumped only on account changes | Accepted gap; dropping the fence | medium | yes | user |
| D14 | Own-account reads and the proven-character key | `OwnRead.run` with a read key from a credential-made scope; the key binds its SQL; sealed results opened for their request; the proven key made at verification | Rebuild eleven flows on the scope; reads on admission; key passing only | medium | yes | user |

## Assumptions

- **A1:** Sign-in, session, account, access-group and affiliation code can move inside internal runs and `Opener` helpers without changing a reply, because their outputs to people are scopes, admission decisions, issued credentials and proof-bound replies, released aggregates or catalogued mutation outcomes (D8 lists the existing ones). Not checked function by function, because there are about 120 database call sites. Depends on it: D2, D8, D11, task groups 4 to 7.
- **A3 (verified):** Every write that detaches, absorbs or transfers a character takes the account row `FOR UPDATE` through `lockAccountMains` before it changes the subject. The order is the current membership lock order (ADR 0020, which supersedes ADR 0019). Checked writers: ordinary unlink (`member_accounts.dart:334-348`, `406-440`); undo (`member_accounts.dart:510-538`); direct absorption of another account's sole character, including the previous account (`member_accounts.dart:140-150`, `217-248`); transfer found during linking (`member_accounts.dart:140-168`), sign-in (`sso_sessions.dart:714-727`), refresh (`sso_sessions.dart:901-937`) and grant approval (`server_sso_grants.dart:329-371` through `sso_sessions.dart:548-579`). The verified-transfer helper depends on its callers holding the lock. Task: a regression test per writer that the send-time check waits for it.
- **A2:** Postgres inlines the fragment subqueries with no measurable cost. Not checked because the fragments don't exist yet. Depends on it: D1, D10, task 8.2.

## Carried constraints

- **C1:** Without a sharing policy the scope allows personal data of the viewer's own account only; `signedInDevices` and `permissions` stay own-only even with a policy. Kind: invariant. Destination: ADR 0027
- **C2:** A scope is made only from a lookup the path already does, inside its transaction, and is never cached across reads. Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/privacy/privacy_scope.dart PrivacyScopes
- **C3:** Data read without a scope stays sealed. Only the privacy module opens it, for seven named cases: making a scope, an admission decision about the caller's own standing, an issued credential or proof-bound reply, a released aggregate, the catalogued outcome of the caller's own mutation on a target from their scope, assignment scope or fresh proof, a background job's operational end state, and an `OwnRead` result opened for the request whose session ran the read. Request code starts no generic run. Scoped wake-ups are published only after commit. Every exit to a person is a `Delivery` call. There is no allowlist of exempt files. Kind: invariant. Destination: ADR 0027
- **C4:** Aggregates over non-shared data are released only through `PrivacyThreshold`, count eligible distinct accounts, accept no caller filter and leave out a group below the threshold without a marker. Kind: invariant. Destination: ADR 0027
- **C5:** Worker isolates hold no scope, bus or session and send no reply (closes the privacy part of R56). Kind: invariant. Destination: ADR 0027
- **C6:** Bus messages on scoped topics are wake-ups that name a class and an account, never personal data. Kind: invariant. Destination: doc comment: packages/kaname_core/lib/src/realtime_bus.dart ScopedMessage
- **C7:** Row-level security and a per-session scope cache were rejected. Kind: rejected alternative. Destination: ADR 0027
- **C8:** The assignment exception is exactly the fields `groups-and-capabilities` gives each role; adding a field to an assignment reply needs a change to that spec and ADR 0025. Kind: invariant. Destination: ADR 0027
- **C9:** A scoped stream runs one delivery at a time with one pending bit. It discards a read that a later message interrupted, reads again after every committed change, is woken only by messages published after commit, sends nothing after it closed, and removes its bus listener on close or cancel. Before every send it takes the viewer's account row `FOR SHARE`, then the exact session row `FOR UPDATE`, in that order, and in a fresh read-committed statement after both are granted checks the session and re-verifies every subject in the result; it sends nothing the viewer lost the right to after the read began. An expired session found there is deleted and committed before the stream closes. A failed publication or an unconfirmed commit closes the affected streams, and an unconfirmed commit gates new streams for that account and class until every transaction older than its watermark has settled; the gate closes synchronously before any database work, and its watermark is a transaction id the gate assigns itself. After a restart, all scoped admission is gated until the transactions in flight at boot have settled. An older read may go out just before a newer one when a wake-up arrives late (D12, the owner's qualification of ADR 0014). Kind: invariant. Destination: doc comment: server/kaname_server/lib/src/privacy/scoped_delivery.dart ScopedDelivery
- **C11:** An assignment selection carries membership facts only (identity, account, character, ownership generation, membership revision), never the permission revision, so Check and Add show nothing about another pilot's permissions. A selection in the old format is never read as a membership revision. Kind: invariant. Destination: ADR 0027.
- **C10:** No client endpoint serves a scoped topic yet. The first one must add its own stream admission limits and keep streams bearer-only. Kind: deliberate gap. Destination: ADR 0027

## Diagrams (FULL)

Components (T1):

```mermaid
flowchart LR
  EP[Endpoints and routes] --> PS[PrivacyScopes]
  PS --> SS[Existing session lookups]
  EP --> ST[Stores: call log, roster, member state, sessions, skills, access groups]
  ST -->|scope.table fragments| DB[(Postgres)]
  ST -->|named entry points, sealed result| DB
  EP -->|every exit| DL[Delivery]
  ST --> PT[PrivacyThreshold]
  GATE[CapabilityGate] -->|permit| AS[AssignmentScope]
  AS -->|assignment fragments| DB
  BUS[RealtimeBus] --> SD[ScopedDelivery]
  SD --> PS
  W[Worker isolates] -->|typed replies| MAIN[Main isolate writes]
  CHK[privacy_bypass_test] -.parses.-> EP
  CHK -.parses.-> ST
  CHK -.parses.-> W
```

Scoped stream (T2, T3):

```mermaid
stateDiagram-v2
  [*] --> Refused: no live session, or pair gated (change unconfirmed, or boot settlement pending)
  [*] --> Delivering: scope made (initial read)
  Idle --> Delivering: allowed message
  Idle --> Idle: message not allowed (dropped)
  Delivering --> Delivering: message arrives (pending set)
  Delivering --> Idle: send-time check passed, sent
  Delivering --> Delivering: send-time check finds a subject gone (discard, read again)
  Delivering --> Closed: send-time check finds the session gone or expired
  Idle --> Closed: wake-up lost or change unconfirmed
  Delivering --> Closed: wake-up lost or change unconfirmed (nothing sent)
  Delivering --> Delivering: read finished with pending set (discard, read again)
  Delivering --> Closed: fresh scope missing
  Idle --> Closed: client cancels
  Delivering --> Closed: client cancels (result discarded)
  Closed --> [*]
```

Read path (T4):

```mermaid
sequenceDiagram
  participant App
  participant Endpoint
  participant Scopes as PrivacyScopes
  participant Store
  participant DB
  App->>Endpoint: read(cursor)
  Endpoint->>DB: begin transaction
  Endpoint->>Scopes: resolve(session, tx)
  Scopes->>DB: the path's existing live-session lookup
  Scopes-->>Endpoint: PrivacyScope or denied
  Endpoint->>Store: rows(scope, cursor, tx)
  Store->>DB: scope.query(SQL over scope.table(...)), scope binds scope_*
  Store-->>Endpoint: own rows
  Endpoint-->>App: reply built with the scope
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| `PrivacyScope` value | `PrivacyScopes` | One read or one stream delivery | Never reused across reads; made again per delivery | Postgres sessions and identities |
| Threshold | `serve` at start | Process | Restart | Environment |
| Scoped stream's `open`, in-flight and `pending` state, and its listener | `ScopedDelivery` | One stream | Closed on scope loss, cancel or error | In memory |
| Settlement gate: per gated pair a pending count and highest watermark, plus the boot entry; one attempt connection and timer | `SettlementGate` | Process | Gated synchronously on an unknown outcome; a pair clears when its pending count is zero and the snapshot xmin passes its highest watermark; restart starts fully gated | Postgres transaction status |
| Class catalogue and fragments | Source code | Build | Edited with the models; the check fails on drift | `lib/src/privacy/` |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Scope lookup | Database error inside the read | The read returns its existing `unavailable` result | Yes, reads only | Viewer sees the existing retry message; server log |
| Scope denied | No live session | Existing `denied` result, no rows | Yes | Viewer is sent to sign-in as today |
| ScopedDelivery re-check or re-read | Lookup or read throws | Close the stream, remove the listener, log the error | Client reconnects | Server log; client sees the stream end |
| Scoped wake-up publication | Publish fails after commit | Close that account's and class's open scoped streams; log "wake-up lost" | Client reconnects and reads fresh | Server log; client sees the stream end |
| Mutation with queued wake-ups | Commit outcome unknown | Close the pair's streams; gate the pair at once; assign a watermark transaction; reopen when the snapshot xmin passes it; publish nothing late | Client retries after the gate opens | Server log "change unconfirmed"; client sees the stream end or a refusal |
| Server restart | Transactions from the old process still in flight | Gate all scoped admission at a boot watermark until they settle | Client retries | Server log "waiting for earlier transactions" once per minute |
| Settlement poll | Database unavailable | Gated pairs stay closed, including before the first watermark; one attempt at a time on the retry schedule | Yes | Server log |
| Send-time check | Session expired | Delete the exact row and commit, then close as "no longer allowed"; if that commit fails, close as "unavailable" | Client reconnects | Server log |
| Threshold setting | Bad value | Start fails | After fixing the value | Operator, from the start error |
| `sqlIdentifier` | Name not catalogued public or org | Throws; the statement doesn't run | No | Server log; failing test |
| Bypass check | Finding | `mise run check` fails | n/a | Developer and CI |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Scope lookup per read | The path's existing lookups (D6) | n/a | The path's existing budget: 10 s for call log and roster, 5 s for sessions and capability admission | Same per read; no cache to grow |
| Scoped stream work | One delivery in flight, one pending bit | Further messages coalesce into the pending bit | Each delivery's two lookups and read use the 10 s budget | Outstanding work per stream stays at one read plus one pending bit. Each delivery makes two scope lookups, one before the read and one before the send. Total lookups grow with deliveries, at most two per read time under sustained publishing, not with messages |
| Settlement gate | One entry per gated pair (at most accounts × classes), one database attempt in flight (watermark acquisition or poll), one timer | A raised watermark replaces the old one | Each attempt, acquisition or poll, uses the 5 s lookup budget; a failed attempt of either kind retries on the injected schedule | State grows with distinct gated pairs, not with transactions or retries |
| Reads | Existing page sizes (100, 50, 6, 5) | Paging | Existing budgets | Unchanged |
| Bypass check | Files under `lib` and `bin` | n/a | Test hang guard only | Linear in source size |

## Flow & State Gaps (FULL)

- **Revoked between scope and query:** both run in the same transaction, so the read sees one snapshot. A revoke committed after the snapshot takes effect on the next read, as today. Preliminary refusals that depend on a target (Skills before the gate, handoff preparation, and the D8 target checks) take the target facts from the same statement as the viewer lookup. Event-barrier tests hold each path after its viewer lookup, revoke the session and link a previously unrelated character to the account, then release it. Neither path may tell that character from an absent one, enter its dispatch gate or show its revision. The authoritative checks after that stay.
- **Idle scoped stream and revocation:** an idle stream learns of a revoked session at its next delivery's checks. This change adds no separate revocation notice; `member-consent` owns immediate invalidation.
- **Revoked during a stream delivery:** the read in flight finishes, but the send-time scope check fails. Nothing is sent and the stream closes.
- **Character transferred mid-stream:** the next delivery's fresh scope no longer finds the identity on the account, so the stream closes.
- **Messages during a delivery:** they set the pending bit. The read in progress is discarded and one more read follows, so the stream never sends a state a later message replaced.
- **Message published before a stream subscribes:** lost, as today. The stream reads current state when it opens.
- **Restart mid-stream:** streams end with the process; clients reconnect and get a fresh scope.
- **Cursor from another viewer:** a call-log cursor is only a position in the scope's own rows. A roster cursor is signed with account and session (`member_roster_store.dart:74`), and the legacy roster cursor is a position within the own account. A borrowed cursor yields own rows or a denial, never the other viewer's rows.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Owner-filtered table fragments | yes | Removing one predicate otherwise leaks silently | none |
| Static bypass check | yes | New code would drift past runtime tests | none |
| `Delivery` exits and sealed internal runs | yes | Without them, a value read without a scope could reach a reply | none |
| Coalescing scoped delivery | yes | Without it, deliveries overlap or grow with publish rate | none |
| Settlement gate | yes | Without it, a replacement or post-restart stream stays on pre-commit state forever after an unconfirmed commit | A durable wake-up log in `sync-protocol` that makes it redundant |
| Scope cache | no | No harm without it: the lookup already happens | Benchmark showing scoped streams dominate database load |
| Row-level security | no | Fragments plus check catch the same leaks at build time | A bypass found in production that the check missed |
| Type-resolved analysis | no | The sealed type carries provenance; name matching plus rule 11 is unambiguous | A finding the parse-only check can't express |
| Real scoped topic and its endpoint | no | S5 | `member-consent` or `sync-protocol` |

## Risks / Trade-offs

- [Many signatures and some mutation flows change at once (A1)] → Work is grouped by store, each group with its own tests, and `mise run check` stays green after each group. If narrowing a holder would change a reply, apply stops under the drift rule and the case goes back to the owner.
- [Size grows past the estimate] → The estimate is 12,000 to 18,000 changed lines without generated code (owner, 2026-12-18), under GitHub's 20,000-line limit. Over 19,000 during apply stops for a split proposal to the owner. Apply reached 19,015 hand-written lines in group 8, and the limit for this change rose to 23,000 hand-written lines, generated migration snapshots not counted (owner item 523 and Ormy overnight under the owner's drive-to-merge-ready instruction, 2026-12-18). Fixing the Claude review of D14 raised it to 25,500 hand-written lines (owner, 2026-12-19, option A). The owner raised it to 26,000 for the seventh pre-ship review round if that round needs the room (2026-12-19, round-6 option A). The owner raised it to 26,500 for the tenth round's D8 vault-admission fix (2026-12-19, round-10 option A). The owner raised it to 27,000 for the fifteenth round's fixes (2026-12-19). Over 27,000 stops apply and goes back to the owner before crossing it.
- [Name-based matching could be fooled by a same-named type] → Rule 11 fails any such declaration outside the privacy module. Using `@AttemptSlot` is checked separately by rule 8: the map's value type must be the named class, declared in the map's own library, that class must be a `final class` that nothing extends or implements and that extends nothing, every field of it and of the two listed record typedefs must have a type from the rule's fixed list, and only the declaring class may write the map.
- [A future scoped topic with many streams and steady publishing adds a lookup per delivery] → D4 bounds outstanding work per stream and coalesces messages; that topic's change sets its stream limit (C10).

## ADRs

- **In force, constraining this change:** 0006 (privacy in the data access layer), 0008 (sync and realtime), 0009 (server process and isolates), 0012 (worker isolate access, R56), 0014 (realtime bus topics), 0021 (member state authority), 0022 (account capabilities), 0023 (identity-only sign-in and web session cookie), 0025 (group assignment privacy).
- **To record during apply:** 0027 "Privacy scope and data classes" (D7), carrying C1, C3, C4, C5, C7, C8, C10 and C11.
