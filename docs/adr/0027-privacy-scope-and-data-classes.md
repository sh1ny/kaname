# 0027. Privacy scope and data classes

- Status: accepted (owner approved `privacy-scope`, 2026-12-18).
- Implements [ADR 0006](0006-privacy-in-the-data-access-layer.md). Qualifies [ADR 0014](0014-realtime-bus-topics.md) for scoped streams only. Closes the privacy part of R56 in [ADR 0012](0012-worker-isolate-access.md).
- Chosen by: owner for the data classes, the member count, the worker rule, the enforcement and check approach, the threshold setting, scoped stream freshness and the membership revision. Agent for the entry-point shapes, the assignment scope and issued credentials, within those choices.

## Decision

### Data classes

Every column the server stores about a character or account has exactly one of three labels: a data class, an org record or internal. A catalogue on the server names them, and a check fails when a table column has no label or a label names no column.

There are seven classes. Five can be shared later by a policy: Characters and alts; Corporation and alliance; Member state and groups; EVE request history; Skills. Each later ESI module adds its own class. Two are own-only: Signed-in devices and Permissions. EVE tokens, session digests and stored proof verifiers never leave the server and have no class. Org records are not personal: groups, capabilities, the installed tree and rules, static data and released totals.

The class names live in `kaname_core`, so the app and the server use the same names. The column catalogue stays on the server.

### One scope for each delivering viewer

Every read that returns personal data takes a `PrivacyScope` for the viewer it delivers to. The scope is made inside the read's transaction, from the live-session lookup the path already does, and is never cached across reads. Reads name personal tables only through the scope's filtered tables, which carry the full visibility rule: the owner account, and for call-log receipts the link, blocked and ownership-generation conditions. A filtered table exposes no internal column. Where a reader needs a fact about one, it gets the derived fact, such as whether a credential is present.

Without a sharing policy, the scope allows personal data of the viewer's own account only. Signed-in devices and Permissions stay own-only even with a policy.

### Data read without a scope stays sealed

Code that reads without a scope gets a `Sealed` value back. It has no members, a constant `toString` and identity equality. Only the privacy module opens it, for seven named cases:

1. making a scope;
2. an admission decision about the caller's own standing;
3. an issued credential, or a reply bound to the proof that started it;
4. a released aggregate;
5. the catalogued outcome of the caller's own mutation, on a target from their scope, their assignment scope or fresh EVE proof;
6. a background job's operational end state;
7. an `OwnRead` result: a read of the caller's own account with the key their live-session lookup made, opened only for the request that ran it.

Request code starts no generic unscoped run. Every exit to a person, whether an endpoint reply, a route response or a stream send, is one `Delivery` call. No file is exempt.

### Aggregates

An aggregate over data that isn't shared is released only through `PrivacyThreshold`. It counts eligible distinct accounts: alts count once, and accounts that share a character in the window don't count. It accepts no caller filter, and it leaves out a group below the threshold without a marker. The threshold is 5 by default. One setting, `KANAME_PRIVACY_MINIMUM_MEMBERS`, raises it. A value below 5, or one that is not a whole number, stops the server from starting.

### Assignment reads

The assignment exception from ADR 0025 is a scope made from the access gate's permit and its exact projection. It is exactly the fields `groups-and-capabilities` gives each role. Adding a field to an assignment reply needs a change to that spec and to ADR 0025.

An assignment selection carries membership facts only: identity, account, character, ownership generation and the character's membership revision. It never carries the permission revision, so Check and Add show nothing about another pilot's permission or reading-assignment changes. The membership revision goes up only when the character's account changes: detach, transfer, absorption or relink. A selection sealed in the older format is never read as a membership revision.

### Scoped bus topics

Messages on scoped topics are wake-ups that name a class and an account, never personal data. They are published only after their change commits. A scoped stream reads again through a fresh scope for each wake-up, runs one read at a time with one pending bit, and discards a read that a later message interrupted.

Before every send, the stream checks the scope again under the viewer's account and session locks, and re-checks each character in the result. It sends nothing the viewer lost the right to after the read began. If the commit outcome of a change with queued wake-ups is unknown, or the server has just started, new scoped streams for the affected accounts wait until every older transaction has settled.

This qualifies ADR 0014 for scoped streams. When a wake-up arrives late, an older read may go out just before the newer one, and the newer state always follows. A message always causes a fresh read and never a resend of a held value.

### Workers

Worker isolates hold no scope, bus or session, and send no reply. Their results reach people only through main-isolate reads and bus deliveries, which pass the scope.

### Enforcement

A static check in `tools/kaname_tools` reads the server source and fails on these bypasses: a personal table named outside a filtered table or a named entry point, a missing filter condition, an exit without a `Delivery` call, an unscoped run that copies data out, a direct bus subscription, or SQL text it cannot read. Runtime tests cover each delivery path.

The check does not yet cover thirty-three known gaps, listed under "Follow-up: bypass-check hardening" in the `privacy-scope` proposal. Among them are SQL inside the privacy directory and stream sends inside endpoint callbacks. Until the next change closes them, code on those paths needs a manual review against this ADR.

## Rejected

Row-level security in Postgres was rejected: the filtered tables and the check catch the same leaks at build time. A per-session scope cache was rejected: each path already does the lookup the scope needs, so a cache would save no query.

## Consequences

Without a sharing policy, nobody sees another account's personal data except through the assignment exception and released aggregates. Sharing policies (`sharing-policies`), consent and the view audit (`member-consent`) build on these classes.

No client endpoint serves a scoped topic yet. The first one must add its own stream admission limits and keep streams bearer-only.

Every new read, reply or stream must go through the scope and `Delivery`. Outside the known gaps the check fails the build when it does not. Each path needs that extra code, and a dropped owner filter fails the build instead of leaking data.
