# Proposal

## Why

ADR 0006 requires every outbound path for character-derived data to pass one privacy scope for the delivering viewer, with an architecture test that fails on any bypass. Today each read checks its viewer in its own way: the call log, the account roster, member states, the account web routes and the assignment search each carry their own filter. No shared rule says what a viewer may see, and nothing stops new code from skipping a check. Scoped bus topics are still refused, so no realtime feature can carry personal data. The next changes, `sharing-policies`, `member-consent` and `sync-protocol`, all assume the scope exists.

This is M4 change 9 (`privacy-scope`). It advances M4's exit criterion: "Every privacy-classed read, stream delivery and bus topic goes through one privacy scope for the delivering viewer, and an architecture test fails on any bypass. With no sharing policy, a viewer sees only their own data and org records. Aggregates over non-shared data need at least 5 members and allow no drill-down." That criterion is agent-checked, and the tests in this change check it. The owner's walkthrough steps 5 and 6 (policy, consent, revoke) need `sharing-policies` and `member-consent` and are judged at the milestone close.

## What Changes

- Name the **data classes** of character-derived data. Every column of every server table gets a class, is marked an org record, or is marked internal (secrets, operational data).
- Add one **privacy scope** for the delivering viewer, made only from the live signed-in session. Every read of personal data, every reply that carries it and every stream delivery goes through it.
- Without a sharing policy, the scope allows the viewer's **own data and org records only**. The narrow assignment-search exception (ADR 0025) becomes a named rule of the scope, and it isn't widened.
- Move the existing privacy-classed reads onto the scope: the ESI call log, the account roster with its affiliation and member states, account data (viewer, signed-in devices, permissions, skills) and the group people list and assignment search.
- Apply the **5-member aggregate rule** to every aggregate over non-shared data. A member is a distinct account. A group below the threshold is left out without a marker or count, and aggregates carry no filters or per-person fields. One server setting raises the threshold. It can't go below 5, and it replaces the call log's own constructor value.
- **Enable scoped bus topics.** A client stream on a scoped topic is accepted through the viewer's scope. Each delivery is checked against it, and the stream ends when the viewer loses the right mid-stream.
- Add a **bypass check** as an architecture test that `mise run check` and CI run. It reads the server's code, including SQL text, and fails on any read, reply or subscription that skips the scope, and on any unclassified column. Each rule has a deliberate-bypass fixture that must fail.
- Record the design in ADR 0027 and close the privacy part of R56: worker isolates never hold a scope and never deliver data to anyone.

No app screen changes. Replies keep their current shapes.

## Capabilities

### New Capabilities

- `privacy-scope`: data classes, the viewer's privacy scope on every read, reply and stream delivery, the default own-data-and-org-records rule, the aggregate threshold (route totals included), and the bypass check. The call log's existing requirements keep their wording; the shared threshold setting is stated here.

### Modified Capabilities

- `realtime-bus`: scoped topics are accepted for client streams through the viewer's scope, and a stream ends when the viewer loses the right.

## Impact

- Server: a new privacy module, plus a scope parameter on the reads in the call log, roster, member-state, account, session, skills and access-group stores and their endpoints and routes. No new tables. One small migration adds `esi_identity.membershipRevision`, so assignment selections stop carrying the permission revision (owner, 2026-12-18; design D13). No change to the generated client or the wire format.
- `kaname_core`: the data class names and scoped delivery resolution.
- `kaname_tools`: a new privacy bypass architecture test, run by `mise run check` and CI, using the analyzer package the repo already depends on. No new dependency. The Compose configuration test covers the new setting.
- Operators: a new optional setting, `KANAME_PRIVACY_MINIMUM_MEMBERS`. The server refuses to start when it is below 5 or not a whole number. `deploy/compose.yaml` forwards it to the server, `deploy/.env.example` lists it, and `deploy/README.md` documents it.
- Docs: ADR 0027, the architecture table entries for ADRs 0006, 0012 and 0014, and R56.

Branch gate: the workspace already had `feat/privacy-scope`. The gate stops on "not on main" in a worktree, so this ran as its "resume the existing branch" case. The tree was clean, HEAD equalled freshly fetched `origin/main` at `b422303`, and no active or archived change of this name exists. The workspace-local Specwright binary is the pinned 0.39.1 (interface 3), the same file as in the main checkout.

### Review scope

The review covers the behaviour this change adds or changes for real users and callers. That is every privacy-classed read, reply, stream and bus delivery, the 5-member rule and the bypass check, including a member trying to see another member's data through any address, stream or search.

### Follow-up: bypass-check hardening

The second pre-ship review found seven ways the bypass check could miss our own code misusing an internal API. The owner moved them to the next change (2026-12-19); this change does not build them, and design D2 and the bypass requirement say so:

- assignment reads take a plain admission callback, not an `AssignmentScope`;
- the SQL rule skips the whole privacy directory, not only `fragments.dart`;
- `OwnRead` callbacks skip the no-copy and no-throw checks of other sealed runs;
- `OwnKey` holders and `OwnRead.open` results are not tracked as holders, so they can reach `Delivery.public`;
- stream sends inside endpoint callbacks are not checked;
- the public-stream fixture does not test removing the scope check;
- the admission fixtures accept generic reads anywhere in their two trusted files.

The eleventh pre-ship review found two more, deferred under the rule below:

- rule 12 finds a vault call only when the receiver's name contains `vault`;
- rule 7 misses a run that copies rows into an outer list with `insertAll`.

The thirteenth review found six more, deferred the same way:

- SQL resolution falls back to a same-named constant when a parameter or mutable local shadows it;
- rule 7 treats a write through a local alias of an outer collection as local;
- the route-exit check misses a `Response` built through an import prefix;
- the throw rule misses a serializable exception stored in a local before it is thrown;
- rule 15 misses explicit `const` or `new` calls of test-only constructors other than `Opener`'s;
- the subscription checks find `session.messages` only by the receiver's name, and the finding omits the topic.

The fourteenth review found six more, deferred the same way: SQL resolution that joins conditional alternatives into one buffer, so a table named in a later branch can drop out; generated ORM reads through an import prefix; rule 7 treating a name declared in any nested block as local at every write; rule 15 not treating a helper that takes a plain `Session` from request code as request code; bus subscriptions through a bound `subscribe` reference; and fragment conditions that are present only inside SQL comments.

The sixteenth review found one more, deferred the same way: rule 5 checks only classes whose direct superclass is `Endpoint`, so an endpoint that extends an intermediate endpoint base has its exits unchecked. The seventeenth review found three more: SQL text whose interpolated constant is joined after a placeholder marker, so a table name split across the interpolation drops out; a delivering helper that throws a serializable exception, since only the endpoint's own throws are checked; and stream sends written as a cascade (`controller..add(value)`), which the send check does not see. The eighteenth review found three more: rule 7 treating a parameter's object as local storage, so a helper can write a personal row into an output object its caller passed in; a stream sink held in a local inferred from `controller.sink`; and SQL run through a database method stored in a local, such as a bound `unsafeQuery`. The owner also deferred one runtime gap the eighteenth review found (owner, 2026-12-20): unguarded lookup facts. `PrivacyScopes.resolveWithFacts` hands the route its lookup's facts unsealed, and nothing checks that they come from the caller's own rows. The 13 current lookups read only the caller's own rows; until the next change guards them, a new or changed lookup needs manual review against this rule. The twentieth review found four more checker gaps: rule 7 missing destructuring assignments (`(a, b) = ...`) to outer variables; rule 4 accepting a fragment whose required condition text is present but no longer joined by `AND`; the attempt-slot check looking for subclasses only in the declaring file, not its part files; and a `StreamController.broadcast` controller held in an inferred local, whose sends the send check does not see.

From the tenth pre-ship review on, a new P1 that is only a gap in the bypass check itself (under `tools/kaname_tools`) joins this list without a fix round, and the design and the bypass requirement name it (owner, 2026-12-19). Every other must-fix finding is still fixed in this change.

### Open follow-ups: non-blocking review findings

Under the owner's rule of 2026-12-20, non-blocking pre-ship findings (P2) are not fixed in this change. These stay open for a follow-up:

- The 15 s admission deadline the first pre-ship review raised.
- The benchmark records a failed read as a timing sample (eighth review).
- An admitted scoped stream that is never listened to keeps its settlement-gate place and bus registration until its life ends (ninth and sixteenth reviews).
- A device take reads the target's ownership twice: once for the identity and once for `key.ownCharacter` (nineteenth review).
- A device reservation is issued in a transaction of its own after the one that confirmed it, so a failure there turns a confirmed reservation into a 503 and a later reconciliation (nineteenth review).
- `scope.mutate` sets `SET CONSTRAINTS ALL IMMEDIATE` for the whole enclosing transaction, so a caller's deferred constraints are checked early and stay immediate after the mutation (twentieth and twenty-first reviews).

The first PR review (KintsugiReview, on `362c02c`) found nothing blocking. Its findings stay open for a follow-up too:

- The send-time check compares a subject's character and ownership generation but not its membership revision, so an alt unlinked and relinked to the same account within one wake could pass a read taken before the unlink. No production topic is scoped yet.
- `Opener.call` refuses only own-account reads, so a new caller could open a sealed aggregate and see groups below the threshold. The one caller today does not.
- In the savepoint path of `scope.mutate`, an issued credential is attached when the savepoint is released, before the outer transaction commits. The one `open.issue` caller today runs under `mutateProven`, which owns its transaction.
- A COMMIT that fails with a serialization failure or a deferred constraint error is treated as commit-unknown, though the database rolled back: streams close and the gate waits for a new watermark.
- For a legacy grant, sign-in begin takes consent from `CharacterPermission.readOwn`, which requires the opt-in's stored owner to match the current owner; activation does not, so the two can disagree on such a row.
- An authenticated call-log receipt with an account but no character now stores no member, so it no longer counts toward a private route's totals, as it did on `main`.
- `Issuance.run` drops a credential issued inside it without an error.
- `SessionActivity.sample` catches only `Exception`, so an `Error` escapes.
- Sign-out and revocation queue no wake, so a scoped stream on a quiet account stays registered until the next wake or disconnect.
- An administrator's people page runs one assignment query per row, up to 50, where `main` ran one.

The owner accepted one missed performance budget for this change only (owner, 2026-12-22). The call log's own rows read is 5.1% slower than `origin/main`, against design D10's 5% limit, and the numbers are in PR 91. The limit is unchanged for later changes.

Pre-ship review stopped after the twenty-first round under the same rule: its blocking findings were fixed, and no further round ran.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: One pull request

- **Choice:** Ship the classes, the scope, the moved reads, the 5-member rule, scoped topics and the bypass check in one PR. The estimate is 12,000 to 18,000 changed lines without generated code, under GitHub's 20,000-line limit. During apply the limit rose to 23,000 hand-written lines, generated migration snapshots not counted (owner item 523 and Ormy overnight, 2026-12-18), then to 25,500 for the D14 fixes (owner, 2026-12-19), then to 26,000 for the seventh pre-ship review round if it needs the room (owner, 2026-12-19), then to 26,500 for the tenth round's D8 vault-admission fix, then to 27,000 for the fifteenth round's fixes (owner, 2026-12-19). Spec lines that the archive step copies into the main specs do not count toward the limit, in any Kaname PR (owner, 2026-12-22).
- **Rejected:** Splitting the scope and the bypass check apart: a check with no scope has nothing to enforce, and a scope with no check is the drift ADR 0006 rejects.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### S2: The data classes

- **Choice:** Seven classes. Five can be shared later by a policy: Characters and alts; Corporation and alliance; Member state and groups; EVE request history; Skills. Each later ESI module adds its own class. Two are own-only and can never be shared: Signed-in devices; Permissions. Tokens and secrets never leave the server and get no class. Org records (groups, capabilities, the installed tree and rules, static data, released totals) are not personal.
- **Rejected:** One coarse Account class plus one per ESI data type: a policy could not share alts without devices. Making devices and permissions shareable: no org needs them, and they describe account security.
- **Reversal cost:** high (sharing policies and consent store choices per class)
- **Important:** yes, binds future changes
- **Chosen by:** user (owner, 2026-12-18, Q1 A)

### S3: Who counts as a member for the 5-member rule

- **Choice:** A distinct account; alts count once. Unattributed rows and accounts that share a character in the window don't count, as the call log already does.
- **Rejected:** Distinct characters: one pilot with five alts would pass.
- **Reversal cost:** medium
- **Important:** yes, changes what users see
- **Chosen by:** user (owner, 2026-12-18, Q2 A)

### S4: No UI for hidden aggregates

- **Choice:** Routes below the threshold stay absent from Admin's totals, as today. No new text or screen.
- **Rejected:** A note under the table: clearer, but a UI change this server-side change doesn't need.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (owner, 2026-12-18, Q3 A)

### S5: Scoped topics proved with a test topic

- **Choice:** Turn scoped delivery on and prove it with a test-only topic. The first real scoped topic comes with `member-consent` or `sync-protocol`.
- **Rejected:** An "account changed" topic now, so the account page refreshes live: it adds app work outside this change's goal.
- **Reversal cost:** low
- **Important:** yes, binds future changes
- **Chosen by:** user (owner, 2026-12-18, Q4 A)

### S6: Workers and the scope (R56)

- **Choice:** Worker isolates never hold a scope and never deliver data to anyone. Their results reach people only through main-isolate reads and bus deliveries, which pass the scope. ADR 0027 records this and closes the privacy part of R56.
- **Rejected:** Leaving R56 open until a worker needs to deliver: the rule is simple now and harder to retrofit later.
- **Reversal cost:** medium
- **Important:** yes, binds future changes
- **Chosen by:** user (owner, 2026-12-18, Q5 A)

### S7: Out of scope

- **Choice:** Sharing policies (change 10), consent, re-consent, revoke and the view audit (change 11), and the local store and sync (changes 12 and 13) stay out. Discord, push, exports and the API don't exist yet. The bypass check covers their future code paths by folder.
- **Rejected:** A stub sharing policy now: change 10 owns its format.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent (the roadmap sets the order)
