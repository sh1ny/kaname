# 0028. Local store

- Status: accepted (2026-12-23)
- Date: 2026-12-23
- Supersedes: none
- Qualifies [ADR 0010](0010-flutter-app-state.md): build_runner is allowed for the local store only. App state still has no code generation.
- Chosen by: owner. Asked "Which database should Kaname use for the offline cache and the solo store?", the owner answered "drift for both (recommended)".

## Context

Two parts of Kaname need a database on the device: the offline cache and outbox of `sync-protocol` (ADR 0008), and the local store of solo and solo-lite (ADR 0005). Strategy item R32 left the choice to a spike. The spike ran one workload on [drift](https://pub.dev/packages/drift) and on Serverpod's client-side database, on Windows, Linux, macOS, an Android emulator, an iPhone simulator, Chrome, Firefox and Safari. The [report](../spikes/local-store.md) has the results, the evidence for each claim and the timings.

## Decision

Use drift for the offline cache and for the solo store.

- drift met every hard requirement that was tested. H7 in Safari was not tested.
- Serverpod's client-side database missed one. In Safari, after two tabs reopened the database, one of them got an empty one and could not see the saved data. This happened in both runs in which Safari started. In Chrome and Firefox the same test with two tabs passed. A separate check used one tab and slowed the browser's workers on purpose, and in that check Serverpod's database opened empty in Chrome and Firefox too. The likely cause is a one-second time limit in sqlite3_web 0.9.4. sqlite3_web 0.9.7 removed it, but serverpod_database 4.2.0 does not accept that version.

## Rules for the code that uses it

- **Where it lives.** drift itself works without Flutter, so the store may live in a package under `packages/`. Opening it with a Flutter plugin or in the browser belongs in `app/`. Modules and the solo engine reach it through Kaname interfaces, as ADR 0012 already requires of job code.
- **Schema versions.** Every change to a table raises drift's schema version and gets an upgrade step, written against the generated copy of the schema version it upgrades to. A test creates a database from the generated copy of the older version, fills it with rows and upgrades it. Unsent edits and solo data exist nowhere else.
- **Code generation.** build_runner and drift_dev generate the store and nothing else.
- **Upgrades.** drift, drift_dev and Serverpod share the package `sqlparser`, so upgrade them together. On 2026-12-23 this holds drift at 2.35.4, because drift_dev 2.36.0 needs a newer `sqlparser` than serverpod_database 4.2.0 accepts.
- **Web files.** `drift_worker.js` must come from the drift release in the lockfile and `sqlite3.wasm` from the sqlite3 release in it. Check their SHA-256 values.
- **Web storage.** The app reads which storage drift chose. It warns the pilot when drift keeps data in memory only, or uses a mode that is unsafe with several tabs.
- **Times.** Store times as text. By default drift keeps whole seconds only.

## What stays unproven

The spike did not test these. The change that depends on one has to test it or accept the risk.

- Whether the app can find out that Safari cannot save (H7).
- Two tabs open during a schema upgrade.
- Browsers on phones. drift's [web documentation](https://drift.simonbinder.eu/platforms/web/) lists Chrome on Android as limited, without support for several tabs.
- Private windows, and a browser that clears data after weeks.
- The app stopping in the middle of a write, and the system stopping the app on Android and iOS.
- Real phones and ARM Android.
- Installed release apps on Windows and Linux, a signed and notarised macOS app, and signed iOS builds.
- Other timings of two writers than the one overlap in the spike.
- More than 50,000 rows for each static-data build.

## Consequences

- `sync-protocol` first deletes the spike, before it adds drift to the product:
  - `spikes/kaname_store_spike` and `spikes/kaname_store_spike_server`, and their two entries in the root `pubspec.yaml`;
  - the `store-spike` tasks in `mise.toml` and `.github/workflows/store-spike.yml`;
  - their lines in `deploy/server.Dockerfile`, `deploy/server.Dockerfile.dockerignore` and `tools/kaname_tools/test/workspace_test.dart`;
  - then it regenerates `pubspec.lock` and `THIRD_PARTY_NOTICES`.
- `sync-protocol` also corrects the [state guide](../guides/riverpod.md), which says Serverpod is the only code generator in the repository.
- Kaname writes its own sync on top of drift. Serverpod's ready-made sync drops the losing value of a conflict, and ADR 0008 keeps it in the history.
- ADR 0016 asked to look again at saving solo's rate-limit state once the store was chosen. That stays open for the solo engine.
- **Rejected:** Serverpod's client-side database, for the Safari fault above. It would have avoided a second generator and a new package. Reconsider it only after a Serverpod release takes the sqlite3_web fix and the workload passes in Safari.
- **Reversal cost:** low until clients hold data. After that, high: every device needs a migration that keeps unsent edits and solo data.
