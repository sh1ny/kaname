# Spike report: the local store

Kaname needs a database on the device for two things: the offline cache of change 13 (`sync-protocol`) and the solo store of M4b. This report compares [drift](https://pub.dev/packages/drift) with Serverpod's [client-side database](https://docs.serverpod.dev/concepts/data-and-the-database/database/client-side-database). Both keep their data in SQLite. The spike `spikes/kaname_store_spike` runs the same steps on both. The owner chose drift on 2026-12-23, and [ADR 0028](../adr/0028-local-store.md) records it.

## Result

- **drift met every hard requirement that was tested.** Finding out that the browser cannot save (H7) stays unproven in Safari.
- **Serverpod's database missed one, H6 in Safari.** After two tabs reopened the database, one of them got an empty one and could not see the saved data. This happened in both runs in which Safari started, and drift passed both. In Chrome and Firefox Serverpod's database passed the normal run. A separate check used one tab and slowed the browser's workers on purpose, and in that check it opened empty there too. The design says a candidate with a missed requirement cannot be recommended.

**Recommendation: drift.** The costs are a second code generator, and a version conflict with Serverpod that already holds drift back by one release. On the web, drift was also slower at small writes in Chrome and Safari.

## How to read this report

Every claim has one of these labels:

- **Run**: a machine ran it. [`evidence/runs.md`](../../openspec/changes/archive/2026-12-23-local-store-spike/evidence/runs.md) lists every run with its link, commit, machine, command and result file.
- **Built only**: a machine built it, and nobody started it.
- **Read about**: it comes from documentation or source code, with a link.

A label at the start of a section or table covers all of it unless a line says otherwise. "The evidence run" is [run 51200170501](https://github.com/sh1ny/kaname/actions/runs/51200170501) on commit `41662e7`. "The earlier run" is [run 51194807140](https://github.com/sh1ny/kaname/actions/runs/51194807140) on commit `c23c61d`.

A requirement is **met** or **missed** only on the evidence of a run. H2 and H9 may also rest on a check of the packages and imports. Everything else is **unproven**.

## Requirements

**Run**, except H2. "Both" means drift and Serverpod's database had the same result.

| # | Requirement | Chrome | Firefox | Safari | Windows | Linux | macOS | Android | iOS |
|---|---|---|---|---|---|---|---|---|---|
| H1 | Works on the target, and the data is there after reopening | drift met; Serverpod met in the normal run, **not with slowed workers** | drift met; Serverpod met in the normal run, **not with slowed workers** | drift met, **Serverpod missed** | both met | both met | both met | both met | both met |
| H3 | A schema upgrade keeps the rows | both met | both met | both met | both met | both met | both met | both met | both met |
| H4 | An edit and its outbox entry are saved together or not at all | both met | both met | both met | both met | both met | both met | both met | both met |
| H5 | A second isolate can write at the same time | not needed | not needed | not needed | both met | both met | both met | both met | both met |
| H6 | Two tabs lose nothing, and data survives a reload | drift met; Serverpod met in the normal run, **not with slowed workers** | drift met; Serverpod met in the normal run, **not with slowed workers** | drift met, **Serverpod missed** | not needed | not needed | not needed | not needed | not needed |
| H7 | The app can find out that the browser cannot save | both met | both met | both unproven | not needed | not needed | not needed | not needed | not needed |
| H8 | Works in the `--wasm` release output without isolation headers | both met | both met | both met | not needed | not needed | not needed | not needed | not needed |
| H10 | Switches the active static data in one step | both met | both met | both met | both met | both met | both met | both met | both met |

H10 is required only on desktop. The other columns are extra.

"Slowed workers" is a separate check with one tab that delays the browser's workers on purpose. With that delay, Serverpod's database opened empty after a reload in Chrome and Firefox, although the row had been saved. drift found its row. The table under [the fault in Safari](#the-fault-in-safari) has every case.

The two Serverpod misses in Safari are one fault, described below. It counts under H1 and H6 because the same step checks both. That row counts under H8 as met because the page loaded, ran in the build Safari gets, and passed every other step.

Two requirements do not depend on the target:

- **H2, licences: both met.** This is a check of the packages. Every Dart package that either candidate adds to the app is MIT or BSD-3-Clause, except `postgres` in Serverpod's case, which already has an owner-approved exception. `mise run notices:check` passes. The native code was looked up by hand: SQLite is in the public domain, and the Rust connection pool that Serverpod adds uses only the MIT-licensed `lru` crate.
- **H9, works without Flutter: both met.** **Run** with `dart run bin/run_vm.dart` on Linux, in the evidence run.

### What the browsers ran

**Run.** All three opened the release output of `flutter build web --wasm` with no isolation headers.

| Browser | Build | drift's storage | Serverpod's storage |
|---|---|---|---|
| Chrome 158 | wasm | IndexedDB in a shared worker | OPFS, the browser's private file system |
| Firefox 161 | JavaScript | OPFS in a shared worker | OPFS |
| Safari 27.2 | JavaScript | IndexedDB in a shared worker | OPFS and IndexedDB, see below |

drift reports its storage to the app. Serverpod's column comes from listing what the browser had stored.

## The fault in Safari

**Run.** Step W7 reopens the database in both tabs and compares everything in it with what was saved. It failed for Serverpod's database in both runs in which Safari started:

| Run | What happened |
|---|---|
| The earlier run | After both tabs reloaded, the first tab saw everything. The second reported 100,705 missing rows and no active build |
| The evidence run | Two reloads of both tabs went well. Then both tabs closed and reopened the database, and the first tab reported the same loss. The result does not say what the second tab saw |

In both runs Safari then held two databases of the same name, one in OPFS and one in IndexedDB. A tab that opens the wrong one cannot see the saved rows, and what it saves from then on goes to a different database. drift passed every step in both runs.

The spike only calls the public `createSession`, so the fault is not in the spike.

**The likely cause** is a time limit in the package that picks the storage. The runs do not prove it.

- **Read about.** [sqlite3_web 0.9.4](https://pub.dev/packages/sqlite3_web/versions/0.9.4) gives each browser worker one second to answer (`_workerInitializationTimeout` in `lib/src/client.dart`). Then it picks from the ones that did, without an error. If the worker that can reach the saved data is late, it starts an empty database in other storage.
- **Run.** `tool/slow_worker_check.dart` delays the workers' messages by three seconds, in the same way for both candidates, and reopens the database. drift always found its row. Serverpod's database opened empty in five of the six late cases:

| Late | drift, all three browsers | Serverpod, Chrome | Serverpod, Firefox | Serverpod, Safari |
|---|---|---|---|---|
| Nothing | found | found | found | found |
| The dedicated worker | found | **empty** | found | **empty** |
| All workers | found | **empty** | **empty** | **empty** |

The delay is artificial. It leaves the same two databases behind as the failed runs, and it shows that the fault is possible in Chrome and Firefox too. It does not show how often that happens.

**The fix exists but cannot be used yet.** **Read about**: [sqlite3_web 0.9.7](https://pub.dev/packages/sqlite3_web/changelog) of 2026-11-22 removed the time limit. serverpod_database 4.2.0, the newest release, accepts only `>=0.9.4 <0.9.5`. Kaname could override that, but would then run a combination that Serverpod does not publish. Nobody ran it.

## The candidates on 2026-12-23

**Read about**, from pub.dev, [OSV](https://osv.dev) and GitHub on that day.

| | drift | Serverpod's database |
|---|---|---|
| Version in the spike | [drift 2.35.4](https://pub.dev/packages/drift/versions/2.35.4), [drift_dev 2.35.3](https://pub.dev/packages/drift_dev/versions/2.35.3) | [serverpod_database 4.2.0](https://pub.dev/packages/serverpod_database/versions/4.2.0) with [sqlite_async 0.14.5](https://pub.dev/packages/sqlite_async/versions/0.14.5) |
| Newest version | 2.36.0 for both, 2026-12-09 | serverpod_database 4.2.0, 2026-12-05. sqlite_async 0.14.8, 2026-11-06 |
| Stability | Stable, Flutter Favorite | The [package page](https://pub.dev/packages/serverpod_database) calls it internal and subject to change without notice. Apps use it through generated code. [sqlite_async](https://pub.dev/packages/sqlite_async/versions/0.14.5) calls its web support beta |
| Platforms on pub.dev | All six, wasm-ready | Windows only. The Serverpod docs do cover the web |
| Licence | MIT | BSD-3-Clause |
| Known vulnerabilities | None | None that affect 4.2.0. [GHSA-868m-gf4j-xr8g](https://github.com/serverpod/serverpod/security/advisories/GHSA-868m-gf4j-xr8g), a critical SQL injection in the same ORM, was fixed before 4.0.0 |

## Preferences

None of these rules a candidate out.

| # | Preference | drift | Serverpod's database |
|---|---|---|---|
| P1 | Reports changes, also from another isolate or tab | Yes. **Run**, every target | Yes. **Run**, every target |
| P2 | No second code generator | No. It needs build_runner and drift_dev | Yes. Serverpod's own generator |
| P3 | Usable inside `packages/` | Yes. **Read about**: the [purity check](../../tools/kaname_tools/lib/src/purity.dart) refuses Flutter and package names that start with `serverpod` | No, for the same reason. The store would live in `app/` behind an interface |
| P4 | Few added bytes | About the same. See Sizes | About the same, plus a small Rust library |
| P5 | Speed | Mixed. See Timings | Mixed |
| P6 | Upgrades that do not wait for another package | One release behind. drift_dev 2.36.0 needs `sqlparser ^0.46.0` and serverpod_database 4.2.0 needs `^0.45.1` | Behind on three packages, among them the fix above. See below |
| P7 | A stable public API | Yes | Partly. The generated API is documented. The package under it is marked internal |

Serverpod's web files add to P6. **Read about**, in the released files: `sqlite3.wasm` [3.8.0](https://github.com/simolus3/sqlite3.dart/releases/tag/sqlite3-3.8.0) and [3.9.3](https://github.com/simolus3/sqlite3.dart/releases/tag/sqlite3-3.9.3) import a function named `xFileSize64`. Serverpod's `db_worker.js` from [sqlite_async 0.14.5](https://github.com/powersync-ja/sqlite_async.dart/releases/tag/sqlite_async-v0.14.5) does not contain that name. It has only the older `xFileSize`, which 3.7.0 imports. A browser refuses to start a wasm file when an import is missing. The [docs](https://docs.serverpod.dev/concepts/data-and-the-database/database/client-side-database) say to take the file that matches the lockfile, which is 3.9.3 here. The spike therefore uses 3.7.0 for Serverpod and 3.9.3 for drift, and no result file covers Serverpod's database with 3.9.3.

Smaller differences that showed up while building the spike:

- **Run.** A read that started halfway through an import got the old static data from Serverpod's database on every native target, and the new data from drift. On the web both returned the new data. The results record which data the read returned, not when it finished. drift has an option for separate readers (`readPool`, **read about** in its [API docs](https://pub.dev/documentation/drift/latest/native/NativeDatabase/createInBackground.html)), which the spike did not use.
- Serverpod also creates about 20 of its own server tables in the device's database.
- Serverpod's generated classes match only the newest schema, so older rows and queries that join tables without a relation needed SQL written by hand.
- drift stores times as whole seconds unless an option in `build.yaml` changes it. The spike sets that option.
- drift tells the app which storage it got. With Serverpod's database the app has to try IndexedDB itself.

### Sizes

**Built only** for the native files, which come from the release builds. The web files are the ones the browsers loaded.

| File, in bytes | drift | Serverpod's database |
|---|---|---|
| Web worker | 363,283 | 227,086 |
| Web SQLite | 758,836 | 750,007 |
| Extra native library beside SQLite: Windows | none | 33,280 |
| Linux | none | 51,312 |
| macOS | none | 169,712 |
| Android, arm64 | none | 46,208 |
| iOS | none | 104,768 |

Both use the same native SQLite library, which the app already ships. Its size is between 1.7 and 3.5 MB, depending on the target.

### Generated code

Counted at commit `41662e7`, for four small tables in two schema versions.

| Bytes | drift | Serverpod's database |
|---|---|---|
| Generated Dart in the repository | 103,097 | 151,234 |
| Of which only for tests of the old schema | 24,488 | none |
| Written by hand: schema and store | 8,935 | 8,100 |

A product would also commit Serverpod's JSON and SQL migration files, which the spike leaves out.

### Timings

**Run**, in the evidence run. Milliseconds, median of five runs after a warm-up, with the range in brackets. Compare the two candidates on one target only. The machines are shared and differ, and the native apps are debug builds, so these numbers do not predict the speed of a released app.

| Target | Candidate | Import 50,000 rows | Read one page of 100 | 100 single-row writes |
|---|---|---|---|---|
| Chrome, release, wasm | drift | 449.6 (429.6-456.1) | 1.7 (1.4-2.0) | 369.9 (335.0-406.4) |
| | Serverpod | 439.5 (435.7-444.0) | 2.2 (2.1-2.5) | 216.2 (213.6-227.5) |
| Firefox, release, JavaScript | drift | 584.0 (563.0-608.0) | 2.0 (2.0-3.0) | 611.0 (592.0-646.0) |
| | Serverpod | 747.0 (734.0-894.0) | 3.0 (3.0-4.0) | 639.0 (617.0-676.0) |
| Safari, release, JavaScript | drift | 407.0 (329.0-461.0) | 2.0 (1.0-2.0) | 354.0 (306.0-418.0) |
| | Serverpod | 420.0 (406.0-436.0) | 3.0 (2.0-3.0) | 302.0 (253.0-327.0) |
| Windows, debug | drift | 526.1 (309.8-763.4) | 1.3 (1.0-1.8) | 104.4 (91.5-223.6) |
| | Serverpod | 539.9 (316.7-617.2) | 1.8 (1.8-2.7) | 120.6 (115.6-237.7) |
| Linux, debug | drift | 209.6 (202.3-213.8) | 2.0 (1.7-4.2) | 381.0 (375.9-394.9) |
| | Serverpod | 460.8 (454.6-472.2) | 3.6 (3.6-3.8) | 511.2 (499.7-512.8) |
| Linux, plain `dart run` | drift | 169.0 (165.2-189.5) | 0.6 (0.6-0.8) | 21.1 (17.8-21.7) |
| | Serverpod | 123.7 (120.4-130.8) | 0.9 (0.8-1.0) | 25.1 (22.3-47.7) |
| macOS, debug | drift | 236.4 (204.1-313.2) | 0.7 (0.6-0.9) | 45.6 (39.3-63.4) |
| | Serverpod | 217.7 (197.4-230.6) | 1.5 (1.1-1.8) | 73.9 (52.8-80.6) |
| Android emulator, debug | drift | 255.9 (245.9-282.5) | 0.8 (0.7-1.1) | 112.2 (79.5-125.7) |
| | Serverpod | 255.3 (244.6-261.6) | 1.9 (1.7-2.1) | 122.6 (121.9-181.7) |
| iOS simulator, debug | drift | 260.9 (223.5-294.3) | 1.1 (0.6-1.5) | 74.6 (50.9-149.1) |
| | Serverpod | 387.8 (358.4-465.6) | 2.2 (1.7-3.2) | 87.3 (78.7-113.9) |

Neither candidate is faster everywhere. Speed does not decide this choice.

## What stays unproven

For both candidates, unless a line names one:

- **H7 in Safari.** Safari has no setting that a test can use to block site data. **Read about**: drift's [web docs](https://drift.simonbinder.eu/platforms/web/) say it reports a fallback to memory.
- **Web:** browsers on phones, private windows, and a browser that clears data after weeks. **Read about**: the same page lists Chrome on Android as limited, without support for several tabs. The app can detect that from the storage mode.
- **Windows and Linux:** the installed release app. Release builds are **built only**.
- **macOS:** a signed and notarised app.
- **Android:** real phones, ARM processors, and the system stopping the app.
- **iOS:** real iPhones, signed builds, and the system stopping the app.
- **The app stopping in the middle of a write.** Nobody ran it. **Read about**: SQLite [undoes an unfinished transaction](https://www.sqlite.org/atomiccommit.html) when the database is next opened. That page describes files on a disk, not browser storage.
- **Two tabs open during a schema upgrade.** Nobody ran it. The drift [web](https://drift.simonbinder.eu/platforms/web/) and [migration](https://drift.simonbinder.eu/migrations/) pages and the Serverpod [client-side database](https://docs.serverpod.dev/concepts/data-and-the-database/database/client-side-database) page do not say what happens. Change 13 has to handle it.
- **Other timings of two writers.** W6 tests one overlap of 100 entries each. In the Linux app, drift's two writers alternated only 8 times.
- **Larger data.** The spike stops at 50,000 rows for each build.

## Two weak spots in the test code

The last code review found these. Both are still in the spike, and no recorded result depends on either.

- **The H7 check is too generous in one case.** It would count as passed when, in the profile that blocks site data, a saved row is missing after one reload and back after the next. In the recorded runs with that profile, drift's row was missing after both reloads, and Serverpod's database refused to open both times.
- **A failed step can spoil the next one.** After a failed step the spike fills a new database with the expected data. If that also fails, the next step could start from a half-filled database. In the evidence run one step failed, W7 for Serverpod's database in Safari, and every step after it passed.

## What the choice means

**For change 13, the offline cache.** drift gives storage, transactions and change reports, and Kaname writes the sync itself. Serverpod also offers a [ready-made sync](https://docs.serverpod.dev/concepts/data-and-the-database/database/offline-sync). **Read about**: it merges column by column, the last writer wins, and the losing value is gone. ADR 0008 wants the losing value kept in the history, and a change log that respects privacy scopes. So that sync does not replace the work of change 13, and choosing drift does not give up a shortcut.

**For the solo engine.** Both work in plain Dart and let a background isolate write. drift can live in a package under `packages/`. Serverpod's database would need an implementation outside it, or a change to the purity check.

**If drift is chosen,** three things follow:

- drift, drift_dev and Serverpod share `sqlparser`, so they have to be upgraded together.
- build_runner is used for the store only. ADR 0010 still rules it out for app state.
- On the web, the app checks which storage drift got and warns the user when it is not safe or not saved.

**If Serverpod's database is chosen anyway,** Kaname needs a serverpod_database release that accepts sqlite3_web 0.9.7 or later, and then a new run in Safari, before the web app stores anything that exists only on the device.
