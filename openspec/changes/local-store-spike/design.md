# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | yes | A new spike app, a models-only package, a browser runner and a workflow |
| T2 State (persistent state, caches, 3+ state machine) | yes | Each run writes a throwaway SQLite database |
| T3 Concurrency (background work, workers/isolates, async, retries) | yes | A second isolate and a second browser tab write to the same database |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | yes | A schema upgrade, and result files that the report cites |
| T5 Volume (grows without a fixed bound) | no | Every row count in the workload is fixed (D2) |
| T6 Risk (security, money, data loss, unrecoverable user data) | no | The data is made up and nothing ships. A wrong claim is the risk (D5) |

TIER: FULL

## Context

The proposal says why the comparison is needed and what is out of scope. These facts shape the approach.

- A package under `spikes/` must be a member of the root workspace with `resolution: workspace` (`tools/kaname_tools/lib/src/workspace.dart:129-130`). The spike therefore shares the one lockfile, and both candidates must resolve beside Serverpod 4.2.0.
- Packages under `packages/` and `tools/` may not depend on Flutter or on any package whose name starts with `serverpod` (`tools/kaname_tools/lib/src/purity.dart:16-17`, `:48`). `spikes/` is outside that rule.
- CI builds the app for all six targets, and the web build uses `--wasm` (`.github/workflows/ci.yml:77-82`). It starts only for pull requests to `main` and pushes to `main` (`.github/workflows/ci.yml:25-29`).
- The server's web host sends no cross-origin isolation headers (COOP and COEP). `deploy/Caddyfile` contains neither name. The spike's web runs therefore send none, which `kaname_tools serve --no-isolation` supports (`tools/kaname_tools/lib/src/serve.dart:169-170`).

### The candidates

Checked on 2026-12-22. "Scratch probe" means a throwaway workspace on WSL Ubuntu that was deleted afterwards. The report repeats the check and dates it.

| | drift | Serverpod client-side database |
|---|---|---|
| Version for the spike | [drift 2.35.4](https://pub.dev/packages/drift/versions/2.35.4) and [drift_dev 2.35.3](https://pub.dev/packages/drift_dev/versions/2.35.3), both 2026-11-08 | [serverpod_database 4.2.0](https://pub.dev/packages/serverpod_database/versions/4.2.0), 2026-12-05 |
| Newest version | 2.36.0, 2026-12-09. It cannot be used yet: drift_dev 2.36.0 needs `sqlparser ^0.46.0` and serverpod_database 4.2.0 needs `^0.45.1` | 4.2.0 |
| Stability label | Stable release, Flutter Favorite | The 4.2.0 docs call client-side `sync` ready for production. The [package README](https://pub.dev/packages/serverpod_database) says the package is internal and can change without notice, and that apps use it through generated code. On the web it relies on sqlite_async, whose [README](https://pub.dev/packages/sqlite_async/versions/0.14.5) calls web support beta |
| Platforms in the docs | All six and wasm ([pub.dev](https://pub.dev/packages/drift)) | The [docs](https://docs.serverpod.dev/concepts/data-and-the-database/database/client-side-database) include web. pub.dev does not tag the package for web or wasm |
| Web storage | The [docs](https://drift.simonbinder.eu/platforms/web/) list five modes, from the browser's private file system (OPFS) to memory only. The app can read which one was chosen | SQLite in a worker through sqlite3_web 0.9.4. `ClientDatabaseSession.open` does not return the chosen mode, and sqlite3_web falls back to memory without an error (read in the package source) |
| Extra web files | `drift_worker.js`, 363,283 bytes, and `sqlite3.wasm`, 758,836 bytes | `db_worker.js`, 227,086 bytes, and the same `sqlite3.wasm` |
| Native code | SQLite, through sqlite3 3.9.3's build hook | The same, plus a Rust connection pool from sqlite3_connection_pool 0.2.17 |
| New packages for the app | drift; drift_dev, build_runner, build, build_config, build_daemon and source_gen at build time | None in the lockfile. All of them are already there for the server |
| Code generation | build_runner with drift_dev | Serverpod's own generator, already in use |
| Licences | MIT (drift, drift_dev, sqlite3, sqlparser); BSD-3-Clause (build_runner, build, build_config, build_daemon, source_gen) | BSD-3-Clause (serverpod_database, serverpod_client and their shared packages); MIT (sqlite_async, sqlite3, sqlite3_web, sqlite3_connection_pool, sqlparser). It also pulls in postgres 3.7.1, which already has an owner-approved exception |
| Advisories | None in OSV or on GitHub | [GHSA-868m-gf4j-xr8g](https://github.com/serverpod/serverpod/security/advisories/GHSA-868m-gf4j-xr8g), critical SQL injection, fixed in 4.0.0-beta.2, so 4.2.0 is not affected. It comes from the ORM building SQL as text. No others for these versions |

`licence-policy.yaml:13-19` allows MIT and BSD-3-Clause, so every runtime package here can ship in the AGPL-3.0 app under ADR 0002. SQLite itself is in the public domain. The SSPL-licensed `serverpod` package is needed only by the models-only package and the generator, not by the app. The spike's browser runner and device tests also add webdriver (Apache-2.0), sync_http (BSD-3-Clause) and three packages from the Flutter SDK.

The scratch probes also showed the following. The report may not cite them as runs, because they were not run on a commit.

- Both candidates resolve together in this workspace, with twelve added packages and no changed version.
- Both build with `flutter build web --wasm --release`. `main.dart.wasm` grew by 226,167 bytes with drift and 380,098 bytes with Serverpod, over an empty app of 809,048 bytes.
- Serverpod's generator can write its client straight into the Flutter spike package. It needs no running server.
- On Linux, a second isolate opened the same Serverpod database, and a watched query in the first isolate saw its rows.

### Requirements

A candidate that misses a hard requirement on any target it applies to cannot be recommended.

| # | Hard requirement | Where it comes from |
|---|---|---|
| H1 | Works on all six targets. The offline cache needs all six; the solo store needs all except web | ADR 0001, ADR 0005 |
| H2 | Every package it brings into the app has a licence that ADR 0002 allows | ADR 0002 |
| H3 | A schema upgrade keeps the rows already on the device | Unsent edits exist only on the device (ADR 0008, change 13). Solo data has no server copy (ADR 0005) |
| H4 | An edit and its outbox entry are saved together or not at all | Change 13 |
| H5 | On native targets, a second isolate can use the same database without losing or damaging rows | The solo engine runs jobs in process (ADR 0009, M4b), and a static-data import should not block the screen |
| H6 | On the web, two tabs never lose or damage saved data, and data survives a reload, in current Chrome, Firefox and Safari | Owner, S4 |
| H7 | On the web, the app can find out that the browser cannot save | Owner, S4 |
| H8 | Works in the `--wasm` release build without cross-origin isolation headers | The app's CI build and web host |
| H9 | Works in Dart code that does not import Flutter | The solo engine uses plain Dart code (ADR 0003, ADR 0009) |
| H10 | Replaces a full static-data build in one step, and a failed import leaves the old build in place | ADR 0012, M4b |

| # | Preference | Why it is not hard |
|---|---|---|
| P1 | The database reports changes to a query, including changes from another isolate or tab | The sync layer could send its own change messages |
| P2 | No second code generator | Owner, S3 |
| P3 | Usable inside `packages/` | Owner, S3. ADR 0012 already puts stores behind an interface |
| P4 | Small addition to the app's size | No ADR sets a limit |
| P5 | Fast import, query and small writes | No ADR sets a limit |
| P6 | Upgrades that do not wait for another package | The lockfile conflict above shows the cost |
| P7 | A stable public API | Affects upkeep, not whether it works |

No candidate is known to miss a hard requirement. Serverpod is most at risk on H6 and H7, because its web support is labelled beta and it does not report its storage mode.

## Decisions

### D1: One Flutter package holds both candidates

- **Choice:** `spikes/kaname_store_spike` holds the workload, one small `SpikeStore` interface and an implementation for each candidate. `spikes/kaname_store_spike_server` holds only `pubspec.yaml`, `config/generator.yaml` and the `.spy.yaml` models, with the generator's client output pointed at the Flutter package.
- **Rejected:** one app per candidate, because two copies of the workload could drift apart and the comparison would then measure different things.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D2: The shared workload

- **Choice:** eight steps, run in this order by the same code for both candidates. Every ID, name and time comes from the row number, so every run has the same data.

| Step | What it does | What it checks | Requirement |
|---|---|---|---|
| W1 | Creates a version 1 database with 500 records, closes it and opens it with version 2, which adds a `note` column and the outbox table | All 500 records and their values are intact | H3 |
| W2 | Edits a record and adds an outbox entry in one transaction, then repeats with an error thrown after both writes | The first pair is saved and the second leaves no trace | H4 |
| W3 | Watches the outbox while an entry is added | The watch reports the new entry after the write | P1 |
| W4 | Saves text with quotes, emoji, an empty string, a null, and text shaped like the advisory's `decode('...', 'base64')` | Each value comes back unchanged | H3 |
| W5 | Imports 50,000 static rows as build 1, replaces them with build 2, then starts build 3 and throws halfway | Build 2 is complete and no row of build 1 or 3 is left | H10 |
| W6 | Reads one page of 100 records, filtered by owner, not deleted, newest first | The exact IDs in order | Basic use |
| W7 | Two writers each add 100 outbox entries at the same time. The second writer is an isolate on native targets and a second tab on the web | All 200 entries are there once each. Whether the first writer's watch saw the other's rows is recorded, not asserted | H5, H6, P1 |
| W8 | Closes and reopens the database. On the web, both tabs reload | A digest of every row equals the digest from before | H1, H6 |

The records carry ADR 0008's columns: ID, owner, version, `updated_at` and `deleted_at`. On the web, a ninth check, W9, opens each candidate in a Chrome profile that blocks site data. It records what the candidate reports and whether rows are gone after a reload. H7 passes if the app can learn this from the candidate's public API, or from a plain browser check whose answer matches what the run showed.

- **Rejected:** separate tests for each candidate, because differences in the tests would look like differences in the databases. Real static data was also rejected, because it adds a download and proves nothing more.
- **Reversal cost:** low
- **Important:** yes. The store choice rests on these checks.
- **Chosen by:** agent

### D3: How each target is run

- **Choice:** a new workflow, `.github/workflows/store-spike.yml`, with one job per row. It runs on a push to any branch except `main` that changes the spike or the workflow, and by hand. Native targets use `flutter test integration_test` on a device. Each job also makes a release build. The minutes are estimates based on CI run 50499911601, where the app's builds took 2.6 to 4.4 minutes.

| Target | Machine | What the run proves | What stays unproven | Estimate |
|---|---|---|---|---|
| Web | `ubuntu-24.04` with the installed Chrome and Firefox; `macos-15` with the installed Safari | W1 to W9 in the wasm release build, with two tabs and no isolation headers. W9 in Chrome only | Browsers on phones, private windows, and the browser clearing data after weeks | 15 min, plus 10 for Safari |
| Windows | `windows-2025` | W1 to W8 in a debug app | Installed release app | 15 min |
| Linux | `ubuntu-24.04` with `xvfb`; also WSL Ubuntu during the build | W1 to W8 in a debug app | Installed release app | 10 min |
| macOS | `macos-15` | W1 to W8 in a debug app | Signed and notarised app | 15 min |
| Android | An x86_64 emulator with KVM on `ubuntu-24.04` | W1 to W8 in a debug app | Real phones, ARM processors, the system stopping the app | 25 min |
| iOS | An iPhone simulator on `macos-15` | W1 to W8 in a debug app | Real iPhones, signed builds, the system stopping the app | 25 min |

Release builds are reported as built only. The iOS release build has no code signature. If a target cannot be run after an honest attempt, the report marks it as built only and says why. GitHub lists [iOS simulators and Safari](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md) on the macOS image and documents [hardware acceleration for the Android emulator](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) on Linux runners. Standard runners are free for public repositories. One full run uses about two hours of runner time and finishes in 15 to 30 minutes. It uses three of the five macOS jobs the account can run at once.

- **Rejected:** adding the runs to `ci.yml`, because every pull request would then wait for them. Running only on local machines was also rejected, because there is no local Mac to use.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent, within the owner's S2

### D4: One browser runner for all three browsers

- **Choice:** `tool/run_web.dart` drives Chrome, Firefox and Safari through their WebDriver programs with the `webdriver` package. The page exposes a function that runs one named step and returns its result. The runner opens the second tab, starts W7 in both and reloads them.
- **Rejected:** puppeteer, which the grid spike uses, because it does not cover Safari. `flutter drive` was rejected because it controls one tab.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D5: Every claim carries its evidence

- **Choice:** each run writes a JSON file with the candidate, target, machine, OS or browser version, package versions, build mode, commit, step results and timings. The report's table gives every claim one label:
  - **Run**, with the command, the machine, the commit and a link to the workflow run.
  - **Built only**, with the same details for the build.
  - **Read about**, with a link.

  A commit that changes spike code or package versions after the runs makes them stale, and the workflow runs again before the report is finished. The result files are committed under this change's `evidence/` folder, because GitHub deletes workflow files after a while.
- **Rejected:** citing workflow logs only, because the links expire.
- **Reversal cost:** low
- **Important:** yes. A claim without evidence is the main risk of this change.
- **Chosen by:** agent

### D6: Timings are measured, never tested

- **Choice:** the runs time the W5 import, the W6 query and 100 single-row transactions, five times each after one warm-up. The report gives the median and the range with the machine and build mode. Tests assert results and order only. A failed step does not stop the later ones, and the job uploads its results even when a step fails.

  Native timings come from debug builds on shared machines. The report compares the two candidates within one job, and does not compare targets or predict release speed. App size comes from three release builds for web and for Linux: an empty app, one with drift and one with Serverpod. Both candidates' native files land in every build, so the report lists each file's size under the package that owns it.
- **Rejected:** a speed limit as a pass or fail test, because shared machines vary too much and no ADR sets a limit.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D7: Generated and downloaded files

- **Choice:** commit the generated Dart code that the spike compiles. Ignore these, and have the README and tasks recreate them:
  - The platform folders. `flutter create` makes them in each job.
  - The web files. A script downloads them and checks the SHA-256 values below.
  - Serverpod's JSON and SQL migration files and its generated server code. The spike does not read them when it runs.

| File | Release | SHA-256 |
|---|---|---|
| `sqlite3.wasm` | `simolus3/sqlite3.dart`, `sqlite3-3.9.3` | `e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9` |
| `drift_worker.js` | `simolus3/drift`, `drift-2.35.4` | `48c950cd8e3bc3cddb34816c860e228be8832bef07a297c27e9907c057ff8162` |
| `db_worker.js` | `powersync-ja/sqlite_async.dart`, `sqlite_async-v0.14.5` | `c28b6a65e7d62fc5da157a82da1506cf856d81613ea0cf385fdfe24e6827313e` |

- **Rejected:** committing everything. It would add over 100 platform files and several hundred kilobytes of JSON that nobody reviews. The report still states how much each candidate generates, because a product would commit it.
- **Reversal cost:** low
- **Important:** no. Adding a third schema version would mean generating the migrations again from version 1, and the spike needs only two.
- **Chosen by:** agent

### D8: The Android emulator comes from a pinned action

- **Choice:** `ReactiveCircus/android-emulator-runner` v2.38.0 (Apache-2.0), pinned to its full commit. The workflow has read-only access and no secrets.
- **Rejected:** starting the emulator with our own script, because it would need its own download, start and wait code for a throwaway spike.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D9: The ADR waits for the owner

- **Choice:** the build worker sends the comparison and a recommendation to the owner through the coordinator. Only the owner's answer unblocks writing ADR 0028 and settling R32. If the owner has not answered, the change waits. The schema normally puts ADRs in the first task group; here the ADR comes last because its decision does not exist before the runs.
- **Rejected:** drafting the ADR with a likely winner, because the draft would steer the comparison.
- **Reversal cost:** low before the choice. The store choice itself is expensive to reverse once clients hold data.
- **Important:** yes. The ADR binds change 13 and M4b.
- **Chosen by:** user, in the brief for this change

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | What happens to the spike code | Merge it; change 13 deletes it | Merge only the report and ADR | low | yes | user |
| S2 | How the targets are run | Push the branch before the pull request; emulator and simulator; no real phones | The owner's phone; no early push | low | yes | user |
| S3 | Code generation and the shared packages | Both count against a candidate, neither rules it out | Ruling a candidate out | low | yes | user |
| S4 | What the web must guarantee | Two tabs and reload are safe in Chrome, Firefox and Safari; the app can tell when saving is impossible | Chrome only; a preference | medium | yes | user |
| D1 | Package layout | One Flutter package and one models-only package | One app per candidate | low | no | agent |
| D2 | Workload | Eight shared steps and one web check, on fixed data | Separate tests; real static data | low | yes | agent |
| D3 | How each target is run | A separate workflow, one job per target | `ci.yml`; local machines only | low | no | agent |
| D4 | Browser runner | WebDriver for all three browsers | puppeteer; `flutter drive` | low | no | agent |
| D5 | Evidence | Run, built only or read about, with committed result files | Workflow logs only | low | yes | agent |
| D6 | Timings and size | Measured and reported, never tested | A speed limit | low | no | agent |
| D7 | Generated and downloaded files | Commit only the generated Dart code the spike compiles | Commit everything | low | no | agent |
| D8 | Android emulator | A pinned action | Our own script | low | no | agent |
| D9 | When the ADR is written | After the owner chooses | A draft with a likely winner | low | yes | user |

## Assumptions

- **A1:** Serverpod can create a version 1 database by passing only the first migration to `ClientDatabaseSession.open`, and drift can do it with the version 1 helper that `drift_dev schema generate` writes. Not checked because only one migration was generated in the probe. Depends on it: D2 (W1).
- **A2:** `flutter create` can add the platform folders to the existing spike package in a job without changing its committed files. Not checked because the probe did not need platform folders. Depends on it: D3, D7.
- **A3:** WebDriver can open a second tab in Safari on the `macos-15` machine and run steps in both tabs. Not checked because there is no local Mac to use. Depends on it: D4 (W7 in Safari).
- **A4:** A Chrome profile that blocks site data also blocks OPFS and IndexedDB inside workers. Not checked because WSL has no Chrome. Depends on it: D2 (W9).

## Carried constraints

- **C1:** `sync-protocol` deletes both spike packages, their mise tasks and `store-spike.yml`, and regenerates the lockfile and notices. Kind: deliberate gap. Destination: ADR 0028. The roadmap entry for change 13 repeats it, because the owner asked for it there.
- **C2:** What the chosen store requires of the code that uses it: where that code may live, how schema versions are made, and which packages must be upgraded together. Kind: invariant. Destination: ADR 0028.

## Diagrams (FULL)

T1 and T4, the parts and the files between them:

```mermaid
flowchart LR
  Models[kaname_store_spike_server<br/>.spy.yaml models] -->|serverpod generate| SP[Serverpod store]
  Tables[drift tables] -->|build_runner| DR[drift store]
  W[Workload W1 to W8] --> I[SpikeStore interface]
  I --> SP
  I --> DR
  Test[integration test on a device] --> W
  Page[wasm page] --> W
  Runner[WebDriver runner<br/>two tabs] --> Page
  Test --> J[result JSON]
  Runner --> J
  J --> R[docs/spikes/local-store.md]
  R --> O{Owner chooses}
  O --> A[ADR 0028, R32]
```

T2 and T3, two writers in step W7:

```mermaid
sequenceDiagram
  participant T as Test or runner
  participant A as First writer
  participant B as Second isolate or tab
  participant D as Database
  T->>B: open the database
  B-->>T: ready
  par
    T->>A: write 100 entries
    A->>D: 100 transactions
  and
    T->>B: write 100 entries
    B->>D: 100 transactions
  end
  A-->>T: done
  B-->>T: done
  T->>A: read all entries
  A-->>T: 200, once each
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Spike database | The workload run that created it. W7 adds a second writer on purpose, because that is what it tests | One run | Each run starts with a new name | The database |
| Result JSON | The test or runner of one job | Kept in `evidence/` after the final run | Replaced when spike code or versions change | The committed file |
| Downloaded web files | The download script | Until the pins change | The SHA-256 check fails on any other content | The pinned release |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| A workload step | Recorded as failed with its error; later steps still run | Find out whether the spike or the candidate is at fault before calling it a result | Yes, with a new database | The job is red and the report lists it |
| A job that never finishes | The workflow's time limit stops it | Fix the cause; never rerun to get green | Yes | The job is red. A missing result file is never read as a pass |
| Emulator, simulator or browser driver | No result for that target | Fix it, or report the target as built only with the reason | Yes | The report |
| Download with a wrong checksum | The script stops and keeps nothing | Check the pin | Yes | The job is red |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Workload rows | 500 records, 50,000 static rows for each build, 200 parallel entries | Fixed | 10 minutes for each test, only to stop a hang | Not run. The report does not predict larger sizes |
| Workflow jobs | One run per branch; a newer push cancels the older one | The older run stops | 45 minutes for each job | Not applicable |
| Result files | One per candidate and target | Fixed | None | Not applicable |

## Flow & State Gaps (FULL)

- **The app stops during a write.** Not run. W2 covers a failed transaction, and the report cites SQLite's documentation for crashes.
- **Two tabs open during a schema upgrade.** Not run. The report notes what each candidate's documentation says, because change 13 has to handle it.
- **A candidate releases a new version during the build.** The spike keeps the pinned versions. The report names newer ones with the date.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| `SpikeStore` interface | yes | Both candidates must run the same steps | None. It is deleted with the spike |
| SHA-256 check on downloaded files | yes | A changed worker file would change results without notice | None |
| Runs with isolation headers | no | The server does not send them | A candidate that fails H6 without them |
| Spike tests in `mise run check` | no | They would slow every pull request | The spike staying past change 13 |
| Automatic retries | no | They would hide a real failure | None |

## Risks / Trade-offs

- [A mistake in one adapter looks like a fault in the candidate] → before a failed step counts as a result, reproduce it with the candidate's own documented example, and say so in the report.
- [The emulator, the simulator and debug builds differ from real devices] → the report lists what each target leaves unproven, and the ADR repeats it.
- [Drift stays in the lockfile until change 13] → accepted by the owner (S1). A Serverpod upgrade that conflicts can delete the spike early, with the owner's agreement.
- [Serverpod's database reaches the app through internal packages] → the report counts it under P7.

### Size

| Part | Estimate |
|---|---|
| Tasks and groups | 25 tasks in 6 groups |
| Capabilities | 0 new, 0 changed |
| Hand-written code, tests and workflow | 65 KB, about 1,600 lines |
| Generated Dart code | 230 KB |
| Lockfile and notices | 15 KB |
| Report, ADR and result files | 80 KB |
| Planning files | 75 KB |
| Whole diff | about 465 KB |
| Pre-ship review prompt | about 140,000 tokens |

It is one pull request and stays under every size limit for a plan.

## ADRs

- **In force, constraining this change:** 0001, 0002, 0003, 0005, 0006, 0008, 0009, 0010, 0012, 0013.
- **To record during apply:** 0028, local store for the offline cache and solo, after the owner chooses (D9).
