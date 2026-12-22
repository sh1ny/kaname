# kaname_store_spike

A disposable spike that runs the same workload on [drift](https://pub.dev/packages/drift) and on Serverpod's client-side database. It is not product code. The `local-store-spike` OpenSpec change describes the steps, and the later `sync-protocol` change deletes this package and `kaname_store_spike_server`.

Git ignores the files that a tool can make again. After `mise run resolve`, run the commands you need in this folder.

| You want | Command |
|---|---|
| The platform folder of a target, such as `linux` | `mise exec -- flutter create --no-pub --platforms linux --project-name kaname_store_spike .` |
| Drift's generated code | `mise exec -- dart run build_runner build` |
| Serverpod's generated code and migrations | In `../kaname_store_spike_server`: `mise exec -- dart run serverpod_cli generate` |

| Run | Command |
|---|---|
| The tests, with the whole workload on this machine | `mise run store-spike:test` |
| The workload in plain Dart | `mise run store-spike:vm` |
| The workload in a Flutter app | `mise run store-spike:native -- --target linux --device linux` |

The runs write their result files to `results/`. `.github/workflows/store-spike.yml` does all of this for every target when a branch changes the spike.
