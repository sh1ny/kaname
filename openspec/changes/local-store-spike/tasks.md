# Tasks

## Test map

The change has no specs (`skip_specs: true`), so there are no scenarios to map. The workload steps W1 to W9 in design D2 are the checks, and tasks 2.1 to 4.4 name where each one runs.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| none | none | none | none | n/a: no spec scenarios |

## Rules for every task

- Read `AGENTS.md`, `proposal.md` and `design.md` first. The owner's design approval and a separate build OK must both exist before task 1.1.
- Tests follow the "Windows CI tests" rules in `AGENTS.md` and the coordinator's `windows-ci-tests.md`: assert results and order, wait for events, and use time limits only to stop a hang.
- Tests follow the coordinator's `test-inputs.md`: a test reads its own fixtures and shipped files, never a README, a report or an ADR.
- Code review follows the coordinator's `review-scope.md` and stops after three rounds. The reviewer looks first for wrong or unsupported claims in the comparison. Generated Dart files are named in the review request as generated.
- Before heavy local work (builds, full test suites, analysis), run the machine-load check from the coordinator's brief. If it says the machine is in use, wait, or use the spike workflow when it runs the same check. Run one heavy job at a time, use your own ports, and stop only processes you started, by PID.
- Load the matching skills that `AGENTS.md` names before writing Dart. Look up both candidates' APIs in their current documentation, and never copy code from their repositories.
- If both candidates miss a hard requirement, or the diff grows to half again the size in the design, stop and tell the coordinator.
- Run macOS and iOS work only on GitHub's hosted machines.

## 1. Packages and models

- [x] 1.1 Add `spikes/kaname_store_spike` and `spikes/kaname_store_spike_server` with their `pubspec.yaml` files, pinning drift 2.35.4, drift_dev 2.35.3 and Serverpod 4.2.0. Add both to the root `pubspec.yaml`, `deploy/server.Dockerfile`, `deploy/server.Dockerfile.dockerignore` and the list in `tools/kaname_tools/test/workspace_test.dart`, one line each, and change nothing else in `deploy/`. Regenerate the lockfile and notices. Verify: `mise run resolve`, `mise run workspace`, `mise run licences`, `mise run notices:check` and `mise run test:tools` pass, and the lockfile diff only adds packages.
- [x] 1.2 Write the version 1 and version 2 models for both candidates: records with ADR 0008's columns, static rows and an active-build marker, then in version 2 the `note` column and the outbox. Generate the code and both migrations, and add the ignore rules from D7. Verify: `mise run analyze` and `mise run format:check` pass, and `git status --ignored` shows the JSON, SQL and generated server files as ignored.
- [x] 1.3 Verify A1: create a version 1 database with each candidate, add a row, and open it as version 2. Verify: a scratch run prints the row for both. If it fails, stop under the drift rule.
- [x] 1.4 Write the download script with the three SHA-256 values in D7. Verify: it fetches all three files, and a test with a small local fixture and a wrong hash leaves no file behind.

## 2. The shared workload

- [x] 2.1 Write the `SpikeStore` interface, the fixed data and steps W1 to W5 with their expected contents. Start each step as a failing test against an empty store. Verify: each test fails because of its own check.
- [x] 2.2 Write the drift store. Verify: W1 to W5 pass on Linux with `flutter test`.
- [x] 2.3 Write the Serverpod store. Verify: W1 to W5 pass on Linux with `flutter test`. If a step fails, find out whether the adapter or the candidate is at fault, and keep a real candidate failure as a result.
- [x] 2.4 Add W6 with a second isolate and the first-entry handshake, W7, and W8 as a test of its own. Verify: W6 and W7 compare every row with the expected contents for both candidates, and removing one earlier row by hand makes W6 fail.
- [x] 2.5 Add the result file from D5 and the timings from D6. Verify: one run writes a file per candidate with every field D5 lists, and a forced step failure still produces the file and lists the later steps.
- [x] 2.6 Add `bin/run_vm.dart` for the run without Flutter, and check that neither store file imports Flutter, directly or through its packages. Verify: `dart run bin/run_vm.dart` completes W1 to W8 for both candidates and writes their result files.

## 3. Native targets

- [x] 3.1 Write the integration test that runs the workload in a Flutter app and hands the result file to the job. Verify A2 at the same time: run `flutter create` for one platform in a clean clone and check that `git status` shows no changed committed file.
- [x] 3.2 Write `.github/workflows/store-spike.yml` as D3, D5 and D8 describe, with read-only permissions, every action pinned to a full commit (`ReactiveCircus/android-emulator-runner` v2.38.0 is `a421e43855164a8197daf9d8d40fe71c6996bb0d`), a 45-minute limit per job, and results uploaded even when a step fails. Add the mise tasks and a short README with the commands. Verify: `ci.yml` is unchanged, and the push trigger leaves out `main`.
- [x] 3.3 Check for open pull requests that touch the two deployment files, then push the branch with the fenced KintsugiBot credential. Do not open a pull request. Verify: the workflow starts for this branch.
- [x] 3.4 Get the Windows, Linux, macOS, Android and iOS jobs to finish with result files for both candidates. Fix faults in the spike, and never rerun a job to get green. Verify: each job has two result files, or a written reason why the target is built only.

## 4. Web

- [x] 4.1 Write the web page that runs one named step at a time, and `tool/run_web.dart`, which serves the release build without isolation headers and drives a browser through WebDriver. Verify: W1 to W5 and W8 run in Chrome for both candidates, and the result says whether the wasm or the JavaScript build ran.
- [x] 4.2 Add W6 with a second tab and W7 with a reload of both tabs. Verify: both tabs check the full contents in Chrome and Firefox.
- [x] 4.3 Verify A3: run the same steps in Safari on `macos-15`. Verify: the result files exist. If two tabs cannot be driven, record H6 in Safari as unproven with the reason, and tell the coordinator.
- [x] 4.4 Verify A4, then run W9 in Chrome and Firefox with a normal profile and a blocked one. Verify: the result shows the answer the page gave and whether the row survived, for each profile and candidate.

## 5. Evidence and comparison

- [x] 5.1 [evidence] Run the whole workflow on one commit after the last code change, and save a list of every run with its link, commit, machine, command and job time, next to the result files it names → evidence/runs.md
- [x] 5.2 Write `docs/spikes/local-store.md`: the dated candidate facts checked again, the requirement table with met, missed or unproven per target, the evidence label on every claim, timings with their conditions, file sizes, the amount of generated code, and what each target leaves unproven. Say in a short section what each candidate means for change 13, the solo engine and the P1 to P7 preferences. Verify: every claim has a label, every "run" claim matches a file in `evidence/`, and `ce-noslop` in edit mode has been applied.
- [x] 5.3 Send the comparison, the unproven requirements by name and one recommendation to the coordinator for the owner. Do not write the ADR yet. Verify: the message was sent, and work on group 6 has not started.

## 6. The owner's choice

- [x] 6.1 [user] Choose the local store for the offline cache and the solo store, after reading the comparison.
- [x] 6.2 After 6.1 is ticked, write `docs/adr/0028-local-store.md` with the owner's choice and reasons, the rejected candidate, what stays unproven, and carried constraints C1 and C2. Verify: it quotes the owner's answer, names both constraints, and 0028 is still the next free number.
- [x] 6.3 Settle R32 in `openspec/strategy.md`, add ADR 0028 to the index in `openspec/architecture.md`, and add to change 13 in `openspec/roadmap.md` that it first deletes the spike as ADR 0028 lists. Verify: `mise run spec:validate` passes and all three files link to or name ADR 0028.
- [x] 6.4 Run the final checks: `mise run check`, `mise run spec:validate`, and the server image build or its test from task 1.1. Delete the build's temporary files. Verify: everything passes, no spike code changed after the runs in 5.1, and `git diff main --stat` touches only the files the proposal names.
