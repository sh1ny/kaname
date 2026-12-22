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

- A package under `spikes/` must be a member of the root workspace with `resolution: workspace` (`tools/kaname_tools/lib/src/workspace.dart:78-85`, `:126-130`). The spike therefore shares the one lockfile, and both candidates must resolve beside Serverpod 4.2.0.
- Packages under `packages/` and `tools/` may not depend on Flutter or on any package whose name starts with `serverpod` (`tools/kaname_tools/lib/src/purity.dart:12-17`, `:48`). `spikes/` is outside that rule.
- The server image resolves the whole workspace, so its Dockerfile and ignore file must list every member's `pubspec.yaml` (`deploy/server.Dockerfile:43-59`). Two tool tests check this and the exact member list (`tools/kaname_tools/test/dockerfile_test.dart:186-201`, `tools/kaname_tools/test/workspace_test.dart:80-97`). Adding the spike therefore changes the Dockerfile, its ignore file and the workspace test, one line per package in each (S6).
- The app already ships SQLite: it depends on sqlite3 3.9.3 (`app/pubspec.yaml:37`) and opens a database on native targets (`app/lib/esi_sso/data/native_session_store.dart:47`).
- In the product's web build, Chromium browsers run the wasm code, and Firefox and Safari get the JavaScript build (`app/web/flutter_bootstrap.js:16-18`).
- CI builds the app for all six targets, and the web build uses `--wasm` (`.github/workflows/ci.yml:77-82`). It starts only for pull requests to `main` and pushes to `main` (`.github/workflows/ci.yml:25-29`).
- The server's web host sends no cross-origin isolation headers (COOP and COEP). `deploy/Caddyfile` contains neither name. The spike's web runs therefore send none, which `kaname_tools serve --no-isolation` supports (`tools/kaname_tools/lib/src/serve.dart:169-170`).

### The candidates

Checked on 2026-12-22, for the exact versions below. "Scratch probe" means a throwaway workspace on WSL Ubuntu that was deleted afterwards. The report repeats the check and dates it.

| | drift | Serverpod client-side database |
|---|---|---|
| Version for the spike | [drift 2.35.4](https://pub.dev/packages/drift/versions/2.35.4) and [drift_dev 2.35.3](https://pub.dev/packages/drift_dev/versions/2.35.3), both 2026-11-08 | [serverpod_database 4.2.0](https://pub.dev/packages/serverpod_database/versions/4.2.0), 2026-12-05 |
| Newest version | 2.36.0, 2026-12-09. drift 2.36.0 with drift_dev 2.36.0 does not resolve here: drift_dev 2.36.0 needs `sqlparser ^0.46.0` and serverpod_database 4.2.0 needs `^0.45.1` | 4.2.0 |
| Stability label | Stable release, Flutter Favorite | The 4.2.0 docs call client-side `sync` ready for production. The [package README](https://pub.dev/packages/serverpod_database) says the package is internal and can change without notice, and that apps use it through generated code. On the web it relies on sqlite_async, whose [README](https://pub.dev/packages/sqlite_async/versions/0.14.5) calls web support beta |
| Platforms in the docs | All six and wasm ([pub.dev](https://pub.dev/packages/drift)) | The [docs](https://docs.serverpod.dev/concepts/data-and-the-database/database/client-side-database) include web. pub.dev does not tag the package for web or wasm |
| Web storage | The [docs](https://drift.simonbinder.eu/platforms/web/) list five modes, from the browser's private file system (OPFS) to memory only. The app can read which one was chosen | SQLite in a worker through sqlite3_web 0.9.4. `ClientDatabaseSession.open` does not return the chosen mode, and sqlite3_web falls back to memory without an error (`connectToRecommended` in the [0.9.4 source](https://pub.dev/packages/sqlite3_web/versions/0.9.4), `lib/src/client.dart:750`) |
| Extra web files | `drift_worker.js`, 363,283 bytes, and `sqlite3.wasm` 3.9.3, 758,836 bytes | `db_worker.js`, 227,086 bytes, and `sqlite3.wasm` 3.7.0, 750,007 bytes. The build found that this worker does not open 3.8.0 or later (D7) |
| Native code | SQLite, through sqlite3 3.9.3's build hook | The same, plus a Rust connection pool from sqlite3_connection_pool 0.2.17 |
| New to the lockfile | drift, drift_dev, build_runner, build, build_config, build_daemon and source_gen. Only drift ends up in the app | None |
| New to the app's own dependencies | drift | serverpod_database and what it needs, including sqlite_async, sqlite3_web, sqlite3_connection_pool and postgres. Today only the server uses them |
| Code generation | build_runner with drift_dev | Serverpod's own generator, already in use |
| Licences | MIT (drift, drift_dev, sqlite3, sqlparser); BSD-3-Clause (build_runner, build, build_config, build_daemon, source_gen) | BSD-3-Clause (serverpod_database, serverpod_client and their shared packages); MIT (sqlite_async, sqlite3, sqlite3_web, sqlite3_connection_pool, sqlparser). It also pulls in postgres 3.7.1, which already has an owner-approved exception |
| Advisories | None in OSV or on GitHub | [GHSA-868m-gf4j-xr8g](https://github.com/serverpod/serverpod/security/advisories/GHSA-868m-gf4j-xr8g), critical SQL injection, fixed in 4.0.0-beta.2, so 4.2.0 is not affected. It comes from the ORM building SQL as text. No others for these versions |

`licence-policy.yaml:13-19` allows MIT and BSD-3-Clause, so every Dart package here can ship in the AGPL-3.0 app under ADR 0002. That check does not cover native code (`licence-policy.yaml:11-12`), so it was looked up by hand. SQLite is in the public domain. The Rust pool's only dependency is the `lru` crate 0.16.3, which is MIT. The SSPL-licensed `serverpod` package is needed only by the models-only package and the generator, not by the app. The spike's browser runner and device tests also add webdriver (Apache-2.0), sync_http (BSD-3-Clause) and three packages from the Flutter SDK.

The scratch probes also showed the following. The report may not cite them as runs, because they were not run on a commit.

- Both candidates resolve together in this workspace, with twelve added packages and no changed version.
- Both build with `flutter build web --wasm --release`.
- Serverpod's generator can write its client straight into the Flutter spike package. It needs no running server.
- On Linux, both ran from plain `dart run` without Flutter, and both let a second isolate write to the database. With Serverpod, a watched query in the first isolate saw those rows.

### Requirements

The report gives each candidate one result per hard requirement and target: **met**, **missed** or **unproven**. A result is met or missed only on the evidence of a run, or for H2 and H9 also on a check of the packages and imports. Anything else is unproven, including a target that was only built. A candidate with a missed result cannot be recommended. Unproven results go to the owner by name with the recommendation, and the report never counts them as met.

| # | Hard requirement | Where it comes from |
|---|---|---|
| H1 | Works on all six targets. The offline cache needs all six; the solo store needs all except web | ADR 0001, ADR 0005 |
| H2 | Every package it brings into the app has a licence that ADR 0002 allows | ADR 0002 |
| H3 | A schema upgrade keeps the rows already on the device | Unsent edits exist only on the device (ADR 0008, change 13). Solo data has no server copy (ADR 0005) |
| H4 | An edit and its outbox entry are saved together or not at all | Change 13 |
| H5 | On native targets, a background isolate can write while the first isolate uses the database, and no rows are lost or damaged. Any route the candidate documents counts, including one that sends the writes through a single owner | Owner, S5. The solo engine fetches and imports in the background (ADR 0009, M4b) |
| H6 | On the web, two tabs never lose or damage saved data, and data survives a reload, in current Chrome, Firefox and Safari | Owner, S4 |
| H7 | On the web, the app can find out that the browser cannot save | Owner, S4 |
| H8 | Works in the `flutter build web --wasm` release output without cross-origin isolation headers, in the build each browser really runs | The app's CI build and web host |
| H9 | Works in Dart code that does not import Flutter | The solo engine uses plain Dart code (ADR 0003, ADR 0009) |
| H10 | On desktop, switches the active static-data build in one step. A reader sees the old build or the new one, never a mix, and a failed import leaves the active build as it was | ADR 0004, ADR 0012, M4b. Web has no solo mode, and the mobile source of static data is still open (R57) |

| # | Preference | Why it is not hard |
|---|---|---|
| P1 | The database reports changes to a query, including changes from another isolate or tab | The sync layer could send its own change messages |
| P2 | No second code generator | Owner, S3 |
| P3 | Usable inside `packages/` | Owner, S3. ADR 0012 already puts stores behind an interface |
| P4 | Few added bytes in native and web files | No ADR sets a limit |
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

- **Choice:** eight steps, run in this order by the same code for both candidates. Every ID, name and time comes from the row number, so the full expected contents are known before each check.

| Step | What it does | What it checks | Requirement |
|---|---|---|---|
| W1 | Creates a version 1 database with 500 records, closes it and opens it with version 2, which adds a `note` column and the outbox table | All 500 records and their values are intact | H3 |
| W2 | Edits a record and adds an outbox entry in one transaction, then repeats with an error thrown after both writes | The first pair is saved and the second leaves no trace | H4 |
| W3 | Saves text with quotes and emoji, an empty string and a null | Each value comes back unchanged | Basic use |
| W4 | Reads one page of 100 records, filtered by owner, not deleted, newest first | The exact IDs in order | Basic use |
| W5 | Seed and activate build 1 with 50,000 rows. Import and activate build 2 in one transaction. Import build 3 and throw halfway. Start a read of the active build and its rows before, halfway through and after each replacement | Before replacing build 1, the reader sees complete build 1. During replacement it sees complete build 1 or 2. After commit it sees complete build 2. Before, during and after the failed build 3 import it sees complete build 2. Inactive builds may stay | H10 |
| W6 | Two writers each add 100 outbox entries. Each writes one entry, waits until the other has too, and then continues. The second writer is an isolate on native targets and a second tab on the web | The whole database equals the expected contents: everything saved before, plus all 200 entries once each. On the web both tabs check this | H5, H6 |
| W7 | Closes and reopens the database. On the web, both tabs reload | The whole database again equals the expected contents | H1, H6 |
| W8 | Watches the outbox while an entry is added. It runs last, as a test of its own | The watch reports the new entry | P1 |

The steps do not depend on each other's success. If W1 fails, the later steps use a new version 2 database, so one fault does not look like eight. A failed W8 is a negative result for P1 and rules nothing out. W6 shows that this one overlap of writers is safe. It does not prove every possible timing, and the report says so.

The records carry ADR 0008's columns: a UUIDv7-shaped ID, owner, version, `updated_at` and `deleted_at`.

W9 covers H7 and runs on the web only, once in a normal profile and once in a profile that blocks site data, in Chrome and in Firefox. The page first asks whether the browser can save, through the candidate's public API or else a plain browser check. Then it writes a row and reloads. H7 is met in a browser only if the answer was "yes" where the row survived and "no" where it was gone. If the blocked profile still saves, the result is unproven. Safari has no such setting that a test can switch on, so H7 in Safari stays unproven unless the build finds a way to run it, and the report cites what the documentation says. A confirmed storage refusal on open or write in the blocked profile also establishes that saving was unavailable. It is an expected observation, not a failed step. H7 still requires detection before relying on the write and a successful persistent control run.

- **Rejected:** separate tests for each candidate, because differences in the tests would look like differences in the databases. Real static data was also rejected, because it adds a download and proves nothing more.
- **Reversal cost:** low
- **Important:** yes. The store choice rests on these checks.
- **Chosen by:** agent

### D3: How each target is run

- **Choice:** a new workflow, `.github/workflows/store-spike.yml`, with one job per target and a second web job for Safari. It runs on a push to any branch except `main` that changes the spike or the workflow, and by hand. Native targets use `flutter test integration_test` on a device. Each native job also makes a release build. The Linux job also runs the workload with plain `dart run`, which gives the evidence for H9. The minutes are estimates based on CI run 50499911601, where the app's builds took 2.6 to 4.4 minutes.

| Target | Machine | What the run proves | What stays unproven | Estimate |
|---|---|---|---|---|
| Web | `ubuntu-24.04` with the installed Chrome and Firefox; `macos-15` with the installed Safari | W1 to W8 in all three browsers and W9 in Chrome and Firefox, in the release output of `flutter build web --wasm`, with two tabs and no isolation headers. Each result records whether the wasm or the JavaScript build ran | Browsers on phones, private windows, and the browser clearing data after weeks | 15 min, plus 10 for Safari |
| Windows | `windows-2025` | W1 to W8 in a debug app | Installed release app | 15 min |
| Linux | `ubuntu-24.04` with `xvfb`; also WSL Ubuntu during the build | W1 to W8 in a debug app | Installed release app | 10 min |
| macOS | `macos-15` | W1 to W8 in a debug app | Signed and notarised app | 15 min |
| Android | An x86_64 emulator with KVM on `ubuntu-24.04` | W1 to W8 in a debug app | Real phones, ARM processors, the system stopping the app | 25 min |
| iOS | An iPhone simulator on `macos-15` | W1 to W8 in a debug app | Real iPhones, signed builds, the system stopping the app | 25 min |

Native release builds are reported as built only. The iOS release build has no code signature. If a target cannot be run after an honest attempt, the report marks it as built only and says why. GitHub lists [iOS simulators and Safari](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md) on the macOS image and documents [hardware acceleration for the Android emulator](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) on Linux runners. Standard runners are free for public repositories. One full run should use about two hours of runner time and finish in 25 to 40 minutes if no job waits for a machine. It uses three of the five macOS jobs the account can run at once.

- **Rejected:** adding the runs to `ci.yml`, because every pull request would then wait for them. Running only on local machines was also rejected, because there is no local Mac to use.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent, within the owner's S2

### D4: One browser runner for all three browsers

- **Choice:** `tool/run_web.dart` drives Chrome, Firefox and Safari through their WebDriver programs with the `webdriver` package. The page exposes a function that runs one named step and returns its result. The runner opens the second tab, starts W6 in both and reloads them.
- **Rejected:** puppeteer, which the grid spike uses, because it does not cover Safari. `flutter drive` was rejected because it controls one tab.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent

### D5: Every claim carries its evidence

- **Choice:** each run writes one JSON file per candidate and target, and per browser on the web, with the machine, OS or browser version, package versions, build mode, commit, step results and timings. The report's table gives every claim one label:
  - **Run**, with the command, the machine, the commit and a link to the workflow run.
  - **Built only**, with the same details for the build.
  - **Read about**, with a link.

  A commit that changes spike code or package versions after the runs makes them stale, and the workflow runs again before the report is finished. The result files are committed under this change's `evidence/` folder, because GitHub deletes workflow files after a while.
- **Rejected:** citing workflow logs only, because the links expire.
- **Reversal cost:** low
- **Important:** yes. A claim without evidence is the main risk of this change.
- **Chosen by:** agent

### D6: Timings are measured, never tested

- **Choice:** the runs time the W5 import, the W4 query and 100 single-row transactions, five times each after one warm-up. The report gives the median and the range with the machine and build mode. Tests assert results and order only. A failed step does not stop the later ones, and the job uploads its results even when a step fails.

  Native timings come from debug builds on shared machines. The report compares the two candidates within one job, and does not compare targets or predict release speed. For size, the report lists the native and web files that each candidate needs, with their bytes. It gives no figure for the whole app, because the app already ships SQLite and the spike holds both candidates.
- **Rejected:** a separate release build per candidate to measure app size, because size is a preference and those builds would double the build time. A speed limit as a pass or fail test was also rejected, because shared machines vary too much and no ADR sets a limit.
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
| `drift_sqlite3.wasm`, for drift | `simolus3/sqlite3.dart`, `sqlite3-3.9.3`, `sqlite3.wasm` | `e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9` |
| `sqlite3.wasm`, for Serverpod | `simolus3/sqlite3.dart`, `sqlite3-3.7.0` | `fbcd2e8214f9231ea961e1b7706a22dd1194cfbfe6f26f13841b5aa7a0be1a1f` |
| `drift_worker.js` | `simolus3/drift`, `drift-2.35.4` | `48c950cd8e3bc3cddb34816c860e228be8832bef07a297c27e9907c057ff8162` |
| `db_worker.js` | `powersync-ja/sqlite_async.dart`, `sqlite_async-v0.14.5` | `c28b6a65e7d62fc5da157a82da1506cf856d81613ea0cf385fdfe24e6827313e` |

  The plan had one `sqlite3.wasm`, release 3.9.3, for both. The build showed that `db_worker.js` 0.14.5 cannot load it, because every release from 3.8.0 on imports a function (`xFileSize64`) that this worker does not have. Each candidate therefore gets the newest release that its worker loads. The report counts this as a fact about Serverpod's upkeep (P6). The worker chose this during the build.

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
| S5 | Background writes on desktop and phones | A hard requirement; any route the candidate supports counts | A preference | medium | yes | user |
| S6 | Lines in `deploy/` | One line per spike package in the server Dockerfile and its ignore file | A home for the spike outside `spikes/` | low | no | agent (Ormy, the coordinator) |
| D1 | Package layout | One Flutter package and one models-only package | One app per candidate | low | no | agent |
| D2 | Workload | Eight shared steps and one web check, on fixed data | Separate tests; real static data | low | yes | agent |
| D3 | How each target is run | A separate workflow, one job per target and a second web job for Safari | `ci.yml`; local machines only | low | no | agent |
| D4 | Browser runner | WebDriver for all three browsers | puppeteer; `flutter drive` | low | no | agent |
| D5 | Evidence | Run, built only or read about, with committed result files | Workflow logs only | low | yes | agent |
| D6 | Timings and size | Measured and reported, never tested | Separate builds to measure size; a speed limit | low | no | agent |
| D7 | Generated and downloaded files | Commit only the generated Dart code the spike compiles | Commit everything | low | no | agent |
| D8 | Android emulator | A pinned action | Our own script | low | no | agent |
| D9 | When the ADR is written | After the owner chooses | A draft with a likely winner | low | yes | user |

## Assumptions

- **A1:** Serverpod can create a version 1 database by passing only the first migration to `ClientDatabaseSession.open`, and drift can do it with the version 1 helper that `drift_dev schema generate` writes. Not checked because the probe generated only one migration. Depends on it: D2 (W1).
- **A2:** `flutter create` can add the platform folders to the existing spike package in a job without changing its committed files. Not checked because the probe did not need platform folders. Depends on it: D3, D7.
- **A3:** WebDriver can open a second tab in Safari on the `macos-15` machine and run steps in both tabs. Not checked because there is no local Mac to use. Depends on it: D4 (W6 in Safari).
- **A4:** Chrome and Firefox each have a profile setting that blocks site data, and it also blocks OPFS and IndexedDB inside workers. Not checked because WSL has neither browser. Depends on it: D2 (W9).

## Carried constraints

- **C1:** `sync-protocol` deletes both spike packages, both of their entries in the root `pubspec.yaml`, their mise tasks, `store-spike.yml` and their entries in the server Dockerfile, its ignore file and the workspace test, and regenerates the lockfile and notices. Kind: deliberate gap. Destination: ADR 0028. The roadmap entry for change 13 repeats it, because the owner asked for it there.
- **C2:** What the chosen store requires of the code that uses it: where that code may live, how schema versions are made, and which packages must be upgraded together. If the choice is drift, `build_runner` is allowed for the store only, and ADR 0010's rule for app state stays. Kind: invariant. Destination: ADR 0028.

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

T2 and T3, two writers in step W6:

```mermaid
sequenceDiagram
  participant T as Test or runner
  participant A as First writer
  participant B as Second isolate or tab
  participant D as Database
  T->>B: open the database
  B-->>T: ready
  par
    A->>D: first entry
    A-->>T: started
  and
    B->>D: first entry
    B-->>T: started
  end
  T->>A: continue
  T->>B: continue
  par
    A->>D: 99 more entries
  and
    B->>D: 99 more entries
  end
  A-->>T: done
  B-->>T: done
  T->>D: compare everything with the expected contents
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Spike database | The workload run that created it. W6 adds a second writer on purpose, because that is what it tests | One run | Each run starts with a new name | The database |
| Result JSON | The test or runner of one job | Kept in `evidence/` after the final run | Replaced when spike code or versions change | The committed file |
| Downloaded web files | The download script | Until the pins change | The SHA-256 check fails on any other content | The pinned release |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| A workload step | Recorded as failed with its error; later steps still run | Find out whether the spike's adapter or the candidate is at fault before calling it a result | Yes, with a new database | The job is red and the report lists it |
| A job that never finishes | The workflow's time limit stops it | Fix the cause; never rerun to get green | Yes | The job is red. A missing result file is never read as a pass |
| Emulator, simulator or browser driver | No result for that target | Fix it, or report the target as built only with the reason | Yes | The report |
| Download with a wrong checksum | The script stops and keeps nothing | Check the pin | Yes | The job is red |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Workload rows | 500 records, 50,000 static rows for each build, 200 parallel entries | Fixed | 10 minutes for each test, only to stop a hang | Not run. The report does not predict larger sizes |
| Workflow jobs | One run per branch; a newer push cancels the older one | The older run stops | 45 minutes for each job | Not applicable |
| Result files | One per candidate and target, and per browser on the web | Fixed | None | Not applicable |

## Flow & State Gaps (FULL)

- **The app stops during a write.** Not run. W2 covers a transaction that throws, and the report cites SQLite's documentation for crashes.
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

- [A mistake in one adapter looks like a fault in the candidate] → before a failed step counts as a result, check the adapter against the candidate's documentation, and give the cause in the report.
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
| Planning files | 90 KB |
| Whole diff | about 480 KB |
| Pre-ship review prompt | about 140,000 tokens |

It is one pull request and stays under every size limit for a plan.

## ADRs

- **In force, constraining this change:** 0001, 0002, 0003, 0004, 0005, 0006, 0008, 0009, 0010, 0012, 0013.
- **To record during apply:** 0028, local store for the offline cache and solo, after the owner chooses (D9).
