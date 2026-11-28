# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Mise installs the SDK. The SDK resolves the workspace and runs the release build matrix and the server image build (`.github/workflows/ci.yml:69-109`, `deploy/server.Dockerfile:38-59,71-76`). |
| T2 State | No | The upgrade changes generated build inputs, not product state. The server image builds from the same server and package source paths (`deploy/server.Dockerfile:61-76`). |
| T3 Concurrency | No | The existing CI matrix and superseded-run cancellation stay unchanged (`.github/workflows/ci.yml:31-34,69-82`). |
| T4 Boundaries | Yes | The app and its shared theme package will consume Material types from a hosted package; the app passes the theme package's `ThemeData` to `MaterialApp.router` (`app/lib/app.dart:1-4,55-63`). |
| T5 Volume | No | The upgrade adds no workload or data collection to the build matrix or the app (`.github/workflows/ci.yml:69-82`, `app/lib/app.dart:50-65`). |
| T6 Risk | Yes | The SDK runs during CI and builds the binaries that are distributed or deployed (`.github/workflows/ci.yml:75-89,104-109`, `deploy/server.Dockerfile:71-78`). |

TIER: FULL

## Context

`mise.toml:13-17` pins SDK tools. Mise records the Flutter archive URLs and checksums for all three CI hosts (`mise.lock:5-20`). CI consumes that lock rather than carrying another pin (`.github/workflows/ci.yml:18-21,50-67`); the server image uses locked install and enforces the pub lockfile (`deploy/server.Dockerfile:38-59`).

The first PR Android release job rejected AGP 9.1.0 at Flutter's dependency validation step. Update the plugin pin in `app/android/settings.gradle.kts:20-24` to Flutter 3.50.1's hard minimum of 9.1.1. [Android's compatibility table](https://developer.android.com/build/releases/agp-9-1-0-release-notes) lists the existing Gradle 9.3.1 wrapper (`app/android/gradle/wrapper/gradle-wrapper.properties:5`) and JDK 17 (`mise.toml:15`). The [pinned Flutter checker](https://github.com/flutter/flutter/blob/3.50.1/packages/flutter_tools/gradle/src/main/kotlin/DependencyVersionChecker.kt#L88-L99) permits the wrapper but warns about future support. Keep Android dependency validation enabled and verify the same release job.

One root workspace covers app, Flutter packages, pure Dart, server and tooling (`pubspec.yaml:5-21`). The Material, Cupertino, `listen` and `vector_math` versions carried forward without a version change (`pubspec.lock:236-243,609-616,657-664,1438-1445`). The [Flutter 3.50.1 manifest for `flutter_test`](https://github.com/flutter/flutter/blob/3.50.1/packages/flutter_test/pubspec.yaml) pins `test_api` 0.7.14 and `matcher` 0.12.20. See [the workspace solve](evidence/1.2.md) for the original and resolved test versions. `kaname_tools` uses `analyzer` ^13.3.0 and the server pins Serverpod CLI 4.1.2 (`tools/kaname_tools/pubspec.yaml:19-21`, `server/kaname_server/pubspec.yaml:41-44`). [That Serverpod CLI version's manifest](https://pub.dev/api/packages/serverpod_cli/versions/4.1.2) caps analyzer below 14.0.0. The app-state ADR rules out adding `build_runner` for app state (`docs/adr/0010-flutter-app-state.md:11-18`).

The standalone kit writes `brand/flutter/ember_tokens.dart` from its Node generator (`brand/tools/build.mjs:83-92,151-153`). Kaname's pure-Dart tool emits the package tokens with bundled font references and formats the output (`tools/kaname_tools/lib/src/tokens_render.dart:1-21,46-48`; generator and drift tasks in `mise.toml:143-149`). These are separate outputs from one token input. The Kaname theme identifies itself as adapted from the kit (`app_packages/kaname_ember_ui/lib/src/ember_theme.dart:1-10`), and `openspec/specs/ember-ui/spec.md:9-22` governs the package's generated tokens. Do not replace that output with a copy of the standalone file.

The existing Linux golden checks both themes and reads the SDK's Material icon font (`app_packages/kaname_ember_ui/test/golden_test.dart:16-29,33-64`). The existing checks also verify localisation regeneration (`app/l10n.yaml:1-7`, `mise.toml:163-165,351-364`) and Serverpod generation (`.github/workflows/ci.yml:143-146`).

Before the upgrade, the app passed `AppLocalizations.localizationsDelegates` into `MaterialApp.router`. It now registers `AppLocalizations.delegate` and the standalone `GlobalMaterialLocalizations.delegates` (`app/lib/app.dart:64-68`). The generated legacy list still includes the SDK Material and Cupertino classes (`app/lib/l10n/generated/app_localizations.dart:73-95`). The [3.50.1 generator template](https://github.com/flutter/flutter/blob/3.50.1/packages/flutter_tools/lib/src/localizations/gen_l10n_templates.dart#L6-L15) still emits that import, and [Flutter #191072](https://github.com/flutter/flutter/issues/191072) explains why the legacy delegates cannot satisfy standalone Material. S4 applies to the app and the widget harnesses that used the old list. The ARBs, supported English locales and strings are unchanged. If the generated unused declarations trigger a deprecation diagnostic, add Flutter's documented header in `app/l10n.yaml`, not by hand in the output. Document #191072 and the header's removal condition next to the configuration.

## Decisions

### D1: Keep compatible package SDK minimums

- **Choice:** Keep the existing Dart and Flutter package minimums where the upgraded graph permits them. Move the actual toolchain pin in mise. Leave the Dart language version unchanged in those packages.
- **Rejected:** Raise every package floor to the installed SDK. That drops support for older SDKs even where no dependency requires it and can change formatter output unrelated to the migration.
- **Reversal cost:** low. Raise an individual minimum later when a dependency or language feature requires it.
- **Important:** yes. Package SDK floors are compatibility constraints.
- **Chosen by:** user. On item 93, the owner said, "Keep them (recommended)".

### D2: Apply the requested upgrade through existing tooling

- **Choice:** Use mise as the only SDK pin and Pub as the only workspace resolver. Preserve the existing lock as the baseline, pin `test` to 1.32.0 where already declared, and vet required additions or changes before accepting them. Add `material_ui: 1.11.1` to each of the three importing Flutter manifests. Change the generator sources, not just their outputs. Keep the analyzer, widget checks, and release builds as they are.
- **Rejected:** Upgrade the full graph, override SDK-pinned test support packages, add a Material forwarding library, or change the CI gates. These make the lock harder to audit or hide incompatibility with the new SDK.
- **Reversal cost:** medium. Restore the pin, the lock and the imports together.
- **Important:** yes. Both the resolved SDK and direct Material dependency enter shipped builds.
- **Chosen by:** user. The dispatch specifies the exact pins, a direct import migration and regeneration, and the unchanged existing gates.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | SDK and test scope | Upgrade Flutter, Dart and `test` in M3 | Add unused `build_runner` or force `test` 1.33.0 | Medium | Yes | user |
| S2 | Material migration timing | Migrate active imports and Ember in this change | Delay or suppress the deprecation | Medium | Yes | user |
| S3 | AOT fallback | Reword only a function named in a matching crash | Change the SDK or skip the release build | Low | Yes | user |
| S4 | Localization delegates | Use the standalone delegates with generated Kaname strings | Wait for a stable Flutter generator fix | Low | Yes | user |
| D1 | SDK minimums | Keep compatible floors | Raise all floors to the installed SDK | Low | Yes | user |
| D2 | Toolchain and import implementation | Keep one pin, one workspace lock and existing generators and gates | Broad solve, forwarding layer, or weaker gates | Medium | Yes | user |

## Assumptions

- **A1:** The upgraded SDK will resolve with a scoped lockfile change. A solve on Flutter 3.50.1 and Dart 3.14.0 does not prove compatibility with the retained package floors. Compare the resolved SDK requirements and any newly used APIs with the affected packages' declared minima, and take a necessary floor increase to the owner. Only the actual solve establishes the full graph. Depends on D1 and D2.
- **A2:** The new SDK and Material library leave current widget behavior and goldens unchanged, including the localization change's preservation of existing labels and messages. Only compiling and running the migrated consumers can establish this. Depends on S2, S4 and D2.
- **A3:** No Kaname release target is known to trigger Dart SDK #64917. Only release compilation can settle it. Depends on S3.

## Carried constraints

- **C6:** Only the Node generator writes the standalone `brand/flutter/ember_tokens.dart`; do not hand-edit it or copy it into the Kaname package. Kind: invariant. Destination: `doc comment: brand/tools/build.mjs dart`.
- **C7:** If an AOT workaround is needed, remove it only when the pinned SDK includes the fix and the affected release target builds without it. Kind: deliberate gap. Destination: the doc comment at the editable first-party function named by the compiler trace, with `dart-lang/sdk#64917`. No destination needs writing if no matching crash occurs.
- **C8:** Keep generated legacy localization delegates out of the app's active delegate list until Flutter's generator emits standalone delegates. Kind: deliberate gap. Destination: `doc comment: app/lib/app.dart _KanameAppState.build`.

## Existing requirements unchanged

These requirements are already in the main specs. This upgrade verifies them without changing their text or adding a delta.

- CI uses mise for SDK pins and does not declare a second Flutter or Dart pin (`openspec/specs/continuous-integration/spec.md:19-24`).
- All workspace packages share one Pub resolution and one root lockfile (`openspec/specs/workspace-layout/spec.md:9-14`).
- Shared packages and tools stay pure Dart (`openspec/specs/workspace-layout/spec.md:46-59`).
- The Kaname Ember package generates its tokens from `brand/tokens.json` (`openspec/specs/ember-ui/spec.md:9-22`).
- CI builds all six app release targets and keeps iOS unsigned (`openspec/specs/continuous-integration/spec.md:53-66`).

## Diagrams (FULL)

T1. One pinned SDK for development, CI and the server image:

```mermaid
flowchart LR
  Pin["mise.toml + mise.lock"] --> SDK["Flutter + Dart"]
  SDK --> Pub["Workspace resolve"]
  Pub --> Checks["Analysis, tests and drift checks"]
  Pub --> Apps["Six release targets"]
  Pub --> Stack["Server AOT image"]
```

T4. Material consumers and independent generation:

```mermaid
flowchart LR
  Brand["brand/tokens.json"] --> Node["Node kit generator"] --> Kit["Standalone Ember tokens"]
  Brand --> Dart["Kaname token generator"] --> Ember["kaname_ember_ui"]
  Material["material_ui"] --> Kit
  Material --> Ember
  Material --> App["App and grid spike"]
  Ember --> App
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| SDK tool lock | `mise lock` | Until pin changes | Re-lock all existing platforms and install in locked mode | `mise.toml` plus checked-in lock |
| Pub resolution | Workspace Pub resolver | Until SDK or manifest constraints change | Re-resolve against the existing lock and prove enforced resolution | Root manifests and `pubspec.lock` |
| Ember kit/app tokens | Each output's own generator | Until JSON or generator changes | Regenerate both sets, compare CSS and token values and run `tokens:check` | `brand/tokens.json` and generator source |
| Localisation and Serverpod output | Existing respective generators | Until inputs or generator output change | Drift checks; regenerate instead of editing output | ARBs, `app/l10n.yaml`, Serverpod sources |
| `THIRD_PARTY_NOTICES` pub section | `mise run notices` | Until the workspace resolution changes | Regenerate after the accepted solve and before `mise run check`; keep licence and SBOM checks | `pubspec.lock` plus resolved licence texts (`openspec/specs/third-party-notices/spec.md:28-41`) |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Mise install | Lock lacks a platform or checksum differs | Correct the lock with the published archive data; do not substitute a different SDK | Only after diagnosing the setup failure; download retry allowed | Developer and CI setup log |
| Pub solve | Conflicting constraints, advisory or unrelated graph change | Keep the baseline lock; stop for an owner decision if the scoped solve is not possible | After correcting the constraint | Developer; enforced image build rejects mismatch |
| Generators and compile checks | Stale source, missing Flutter exports or new diagnostics | Regenerate; fix only mechanical differences. Ask before changes to behavior or policy | Yes after the fix | Developer and CI drift or analyzer log |
| Widget or release check | Visual change, test failure, or compiler crash | Preserve assertions. Use S3 only for a matching trace that identifies an editable first-party function. If generated or external code fails and no authorized first-party edit can address it, stop for the owner. | A failing test is never retried to get green | Developer and test/build log |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| SDK and pub downloads | One locked SDK archive per host and one workspace graph. Existing Pub cache keyed by lock hash (`.github/workflows/ci.yml:58-66,91-105`). | No change to downloads or caching policy | CI job limits: checks 30m, app release builds 45m, server 20m, stack 45m (`.github/workflows/ci.yml:39-42,69-72,111-114,148-151`) | Matrix size does not vary with user data. Larger build work still fails at existing job limits; no new retry or cache. |
| Runtime work or storage | None added | Not applicable | Not applicable | No change to product load or state. |

## Flow & State Gaps (FULL)

A half-updated tool lock fails locked install, and a half-updated pub lock fails the server image's enforced resolve. Regenerate both token outputs in the worktree before committing, and do not accept a hand-edited or stale output. CI checks each PR head independently and cancels superseded runs (`.github/workflows/ci.yml:31-34`). A local result never substitutes for a release target that could not run locally. Run the gaming check before heavy local work and use the existing hosted jobs for equivalent checks when the owner is gaming.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Extra CI SDK pin, test override or analyzer relaxation | No | Existing install, resolve and analyzer gates already expose failures | Owner approves a scoped plan after an incompatibility is demonstrated |
| Material compatibility bridge | No | The plan switches Kaname's imports, not its theme or widget inheritance | An existing third-party Material widget cannot consume the migrated app theme and no mechanical import correction resolves it; return to the owner |
| Local AOT workaround | Conditional under S3 | Only a matching compiler crash justifies changing a function | Release trace identifies the affected function; remove after a pinned SDK with the compiler fix builds the target |

## Risks / Trade-offs

- A Flutter widget engine change can pass compilation and alter the rendered result. Run the existing layout and golden tests. Do not replace a golden to accept a difference without the owner's decision.
- Generated localisation or Serverpod output may differ on the new toolchain. Regenerate a stale output only when the change is attributable to the upgrade; stop if the difference changes behavior.
- Native Flutter and server AOT may not fail on the same function or the same platform. Preserve each CI target, capture the exact failing target and trace, and verify that target against the workaround if one is needed.

## ADRs

- **In force, constraining this change:** [0001](../../../docs/adr/0001-stack-platforms-and-deployment.md), [0002](../../../docs/adr/0002-licence-clean-room-and-eula-boundary.md), [0003](../../../docs/adr/0003-pub-workspace-and-vertical-modules.md), [0010](../../../docs/adr/0010-flutter-app-state.md).
- **To record during apply:** None. The existing workspace, application boundary, and deployment policy stay in place.
