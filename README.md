# Kaname (要)

Kaname ("linchpin") is an open-source EVE Online corporation and alliance suite: one Flutter app for web, desktop and mobile, backed by Serverpod, with a personal console for every pilot.

**Status:** M0 (walking skeleton) and M1 (static data pipeline) are complete;
M2 (ESI platform and SSO) is in progress. The app has a responsive shell,
static-data settings and offline type/system search, backed by the
[self-host stack](deploy/README.md). The generated ESI client, shared request
scheduler, scoped call history, encrypted token vault, EVE sign-in, skills
reads and server/device holder handoff are implemented. The live CCP
acceptance check is pending. See the [roadmap](openspec/roadmap.md).

## Development

Use mise to install Flutter 3.50.3, which bundles Dart 3.14.3. Development is WSL-first; a separate Windows clone builds and runs the Windows desktop app.

```sh
mise install          # install the pinned Flutter, Dart, Node and OpenSpec
mise run resolve      # resolve the pub workspace into the root pubspec.lock
mise run check        # analysis, format, tests, workspace, purity and notices checks
```

`mise tasks` lists the individual tasks (`analyze`, `format:check`, `test`, `notices`, `build:web`, `spec:validate` and others).

The repository is one pub workspace:

| Path | Package | Kind |
|---|---|---|
| `app/` | `kaname_app` | Flutter app for web, Windows, Linux, macOS, Android and iOS |
| `packages/kaname_<name>/` | `kaname_core`, … | Pure-Dart shared packages: no Flutter or Serverpod |
| `app_packages/kaname_<name>/` | `kaname_ember_ui` | Shared Flutter UI and Ember themes |
| `server/kaname_server/` | `kaname_server` | Serverpod server, ESI runtime and static-data workers |
| `server/kaname_client/` | `kaname_client` | Generated Serverpod client and client-side stack tests |
| `tools/kaname_<name>/` | `kaname_tools` | Repository checks and the notices generator |
| `spikes/kaname_<name>/` | `kaname_grid_spike` | Disposable harnesses outside the product (not purity-checked) |

Read [CONTRIBUTING.md](CONTRIBUTING.md) before contributing (no-copy rule, EULA boundary, DCO sign-off) and report vulnerabilities as [SECURITY.md](SECURITY.md) describes. Agent instructions are in [AGENTS.md](AGENTS.md); UI guidance is in [DESIGN.md](DESIGN.md).

For ESI work, use the generated client from the server's `ServerEsiRuntime` or
`NativeEsiRuntime.solo`; product modules do not open ESI connections directly.
Bind the caller's priority and validated authorization, and pass an ETag only
while retaining its matching representation. Scheduler refusals are not ESI
responses. The scheduler does not replay application calls.

`mise run test:esi_scheduler` covers solo policy and loopback HTTP;
`mise run test:server` also exercises the scheduler with real development
Redis and independent isolates. Neither needs EVE credentials.
For one server test file, run `mise run test:server:server -- test/path_test.dart`.
Files tagged `settlement-gate` run in `mise run test:server:settlement` instead,
on a cluster of their own, one file at a time.
That task and the browser check create a fresh embedded Postgres cluster and
turn off `fsync` and `full_page_writes` for that cluster only. The live SDE
import benchmark and direct `dart test` runs keep the default settings.

## Licence and attribution

Kaname is licensed under [AGPL-3.0](LICENSE). Vendored tooling skills retain their own licences, recorded in [.claude/skills/UPSTREAM.json](.claude/skills/UPSTREAM.json). In particular, the unmodified Serverpod skills are a separate SSPL-licensed aggregate, not AGPL; their package licence and repository copyright notice are included. Bundled fonts retain their [SIL OFL notices](brand/fonts/OFL-NOTICE.md). [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES) lists every bundled asset and pub dependency with its licence.

Kaname is not affiliated with or endorsed by CCP Games. EVE Online and its assets are the property of CCP Games and are used under CCP's developer licence.
