# Runs

All runs come from the workflow `store-spike.yml` in the public repository. Times are UTC. "Job time" is from start to end, builds included. The result files hold the full machine description, package versions and every step.

## The evidence run

[Run 51200170501](https://github.com/sh1ny/kaname/actions/runs/51200170501), commit `41662e7f20510b2dd947b69c3e268d6be0040dc9`, started on 2026-12-22. No spike code or package version changed after this commit. The files are in `results/`.

| Job | Machine | Job time | Result | Files |
|---|---|---|---|---|
| [windows](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199417355) | `windows-2025`, Windows Server 2025 | 5 min 54 s | passed | `drift-windows.json`, `serverpod-windows.json`, `build-windows.json` |
| [linux](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199360418) | `ubuntu-24.04` with xvfb | 3 min 23 s | passed | `drift-linux.json`, `serverpod-linux.json`, `drift-vm-linux.json`, `serverpod-vm-linux.json`, `build-linux.json` |
| [macos](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199362428) | `macos-15`, macOS 15.8.3 | 2 min 54 s | passed | `drift-macos.json`, `serverpod-macos.json`, `build-macos.json` |
| [android](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199448564) | `ubuntu-24.04` with an Android 15 (API 35) x86_64 emulator | 7 min 26 s | passed | `drift-android.json`, `serverpod-android.json`, `build-android.json` |
| [ios](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199359718) | `macos-15` with an iPhone SE (3rd generation) simulator, iOS 26.2 | 12 min 33 s | passed | `drift-ios.json`, `serverpod-ios.json`, `build-ios.json` |
| [web (chrome and firefox)](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199454530) | `ubuntu-24.04`, Chrome 158.0.8127.88 and Firefox 161.0 | 5 min 53 s | passed | `drift-web-chrome.json`, `serverpod-web-chrome.json`, `drift-web-firefox.json`, `serverpod-web-firefox.json`, `late-chrome.json`, `late-firefox.json` |
| [web (safari)](https://github.com/sh1ny/kaname/actions/runs/51200170501/job/158199361111) | `macos-15`, Safari 27.2 | 7 min 7 s | **failed**: W7, Serverpod's database | `drift-web-safari.json`, `serverpod-web-safari.json`, `late-safari.json` |

GitHub cancelled the macOS, iOS and Safari jobs in the first attempt after 15 minutes, because no machine was free ("The job was not acquired by Runner"). They had not started, so they were started again: Safari in attempt 2, macOS in attempt 3 and iOS in attempt 4. No job that had started was run again. The later attempts repeat the results of the finished jobs without running them.

The `late-*.json` files show an empty database for Serverpod in five cases. That check records what it finds and does not fail the job.

Commands, run in `spikes/kaname_store_spike`:

| Files | Command |
|---|---|
| `drift-<target>.json`, `serverpod-<target>.json` | `mise run store-spike:native -- --target <target> --device <device> --build "<platform> --release"`, which starts `flutter test integration_test/workload_test.dart` once. Both candidates run in that one app process, one after the other |
| `build-<target>.json` | The same command, which ends with `flutter build <platform> --release`. The iOS build adds `--no-codesign` |
| `drift-vm-linux.json`, `serverpod-vm-linux.json` | `mise run store-spike:vm`, which is `dart run bin/run_vm.dart` |
| `drift-web-<browser>.json`, `serverpod-web-<browser>.json` | `mise run store-spike:web:build`, then `mise run store-spike:web -- --browser <browser>` |
| `late-<browser>.json` | `dart run tool/slow_worker_check.dart --browser <browser>` |

## The earlier Safari run

[Run 51194807140](https://github.com/sh1ny/kaname/actions/runs/51194807140), commit `c23c61d`, on 2026-12-22. Its `web (safari)` job is red, because step W7 failed for Serverpod's database. Every other job and step passed. The two Safari files are in `earlier-safari/`.

They are kept because the fault depends on timing, so a later pass does not undo it. The commits after this run changed how the spike reloads the tabs and records a failure. They did not change how it opens Serverpod's database.

## A run that is not evidence

[Run 51198041053](https://github.com/sh1ny/kaname/actions/runs/51198041053), commit `c8915db`. A newer push replaced it and cancelled its macOS, iOS and Safari jobs. Its other jobs passed.
