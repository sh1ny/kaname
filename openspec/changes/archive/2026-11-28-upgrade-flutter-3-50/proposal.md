# Proposal

## Why

Flutter 3.50.1 deprecates the SDK Material import and pins `test_api` 0.7.14, which lets this workspace run `test` 1.32.0. Upgrade the SDK and migrate the imports together so analysis can keep treating infos as fatal.

This is the next toolchain change in M3 (Identity and access). It keeps the checks for M3 behavior running on the supported targets. It does not satisfy or replace the owner's live M3 exit check.

## What Changes

- Set the shared mise pin to Flutter 3.50.1, which bundles Dart 3.14.0. Regenerate the platform checksums and update the active documentation and OpenSpec context. CI and the server image already consume the mise pin; neither gets a second SDK pin.
- Update the Android Gradle Plugin from 9.1.0 to Flutter 3.50.1's required minimum, 9.1.1. Keep the Gradle 9.3.1 wrapper and JDK 17. Flutter warns that the wrapper will need a future upgrade but still supports it.
- Resolve `test` 1.32.0 for the existing test consumers. Keep `test` 1.33.0 out because it requires `test_api` 0.7.15. Do not add `build_runner`: Kaname does not use it, and the pinned Serverpod CLI requires `analyzer` below 14.0.0.
- Use `material_ui` 1.11.1 directly in Flutter workspace members that import Material. Align the vendored Ember kit with [its upstream Material migration](https://github.com/sh1ny/ember-brand-kit/pull/1). Update both token generators and regenerate their respective outputs. Leave the token values, CSS and widget expectations unchanged.
- Register the app's generated string delegate alongside the standalone Material delegates, including in the widget tests that construct the same app. Apply Flutter's documented, generated-file-only workaround for [Flutter #191072](https://github.com/flutter/flutter/issues/191072) only if the pinned generator's unused legacy delegates trigger deprecation diagnostics.
- Verify the existing gates and release targets. If a release build hits [Dart SDK #64917](https://github.com/dart-lang/sdk/issues/64917), reword only an editable first-party function implicated by the trace, without changing its behavior. Do not hand-edit generated code or patch dependencies. If no authorized first-party edit can address the crash, stop for the owner's decision. Cite the issue and removal condition in the source comment and file a `p1`, `risk:high` issue to remove the workaround once the Flutter pin bundles Dart 3.14.1 or later and the affected target builds without it.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. The existing `continuous-integration`, `workspace-layout` and `ember-ui` requirements still apply. No change to product behavior, layout, stored data, public API, or CI gates is planned.

## Impact

The app, Ember UI package and grid spike already resolve `material_ui` transitively at 1.11.1. Each needs to declare it directly for its own imports. `kaname_tools` emits an import as text but does not import or depend on the package. The vendored kit is not a pub workspace member. Add `brand/README.md` and update the Flutter setup in `brand/BRAND.md` and `DESIGN.md` so consumers know to declare `material_ui: 1.11.1` before copying the helpers. The workspace retains one locked dependency graph.

### Dependency vetting

| Version | Released (UTC) | Role |
|---|---|---|
| [Flutter 3.50.1](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json) | 2026-11-20 | SDK pin for local work, CI and the server image |
| [Dart 3.14.0](https://storage.googleapis.com/dart-archive/channels/stable/release/3.14.0/VERSION) | 2026-11-04 | Dart archive version bundled with Flutter |
| [`material_ui` 1.11.1](https://pub.dev/packages/material_ui/versions/1.11.1) | 2026-11-16 | Direct dependency at the version already locked |
| [`test` 1.32.0](https://pub.dev/packages/test/versions/1.32.0) | 2026-09-02 | Test runner compatible with the new Flutter pin |
| [`test_api` 0.7.14](https://pub.dev/packages/test_api/versions/0.7.14) | 2026-09-02 | Pinned by `flutter_test` |
| [`test_core` 0.6.20](https://pub.dev/packages/test_core/versions/0.6.20) | 2026-09-02 | Pinned by `test` |
| [`matcher` 0.12.20](https://pub.dev/packages/matcher/versions/0.12.20) | 2026-04-27 | Pinned by `flutter_test` |
| [Android Gradle Plugin 9.1.1](https://developer.android.com/build/releases/agp-9-1-0-release-notes) | 2026-04-13 (Google Maven artifact timestamp) | Flutter 3.50.1's minimum for Android builds |

No applicable advisory surfaced in the Flutter and Dart GitHub advisory lists, the pub.dev advisory feeds or the OSV Pub queries for these candidates. The Dart [TLS](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp) and [archive extraction](https://github.com/dart-lang/sdk/security/advisories/GHSA-q739-79rh-vmvp) advisories exclude these SDK versions. Check the actual resolution before accepting it. Record release dates and advisory results for every changed hosted version in the proposal. The owner's npm release-age hold does not apply to Flutter or pub packages.

The GitHub Advisory Database and OSV returned no result for Maven coordinate `com.android.tools.build:gradle` at 9.1.1. Android's compatibility table confirms Gradle 9.3.1 and JDK 17.

### Branch gate

The planning and code roots are in the same worktree. Specwright 0.39.1 reported a clean `feat/upgrade-flutter-3-50`, precreated by Orca. The manual gate confirmed HEAD and fetched `origin/main` were both `aad2ef3aaeed54b5abc8b8a7209a3570b1c9a014`, local `main` lagged, and neither main ref held an archive with this name. OpenSpec listed no active change with this name. The pinned `sw` binary was bootstrapped only in this worktree.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: Upgrade the SDK and test toolchain in M3

- **Choice:** Use Flutter 3.50.1, Dart 3.14.0 and `test` 1.32.0. Upgrade only components Kaname uses. Keep the existing build and test gates.
- **Rejected:** Add Blackgrid's generator or override Flutter's `test_api` pin for `test` 1.33.0. Neither is needed for Kaname.
- **Reversal cost:** Medium. The mise and pub pins must revert together.
- **Important:** Yes. The SDK ships code for all supported targets and feeds the server build.
- **Chosen by:** user

### S2: Migrate Material and the Ember kit in the same change

- **Choice:** Use the official standalone Material library in app, test and generated source. Update the kit's generated imports from its own generator.
- **Rejected:** Delay the migration or silence the analyzer. That leaves the deprecated library in use.
- **Reversal cost:** Medium. The import migration and its direct dependency must revert together.
- **Important:** Yes. Material supplies the widget and theme types that the app ships.
- **Chosen by:** user

### S3: Work around the known AOT crash only if it occurs

- **Choice:** Keep Flutter 3.50.1. For the #64917 signature, reword only an editable first-party function implicated by the trace, verify the same release target and file the removal issue with both labels.
- **Rejected:** Disable the release build or move to an unapproved SDK. These change the gate or the pin.
- **Reversal cost:** Low. Remove the narrow workaround after upgrading to an SDK with the compiler fix.
- **Important:** Yes. The workaround may touch a production function.
- **Chosen by:** user

### S4: Preserve localizations on Flutter 3.50.1

- **Choice:** Register `AppLocalizations.delegate` and `GlobalMaterialLocalizations.delegates` from `material_ui`. Apply Flutter's generated-file-only annotation only if analysis reports the unused legacy delegates that gen-l10n still emits. Keep the analyzer and generated-code checks in place.
- **Rejected:** Hold this upgrade until a stable SDK includes the generator fix. That leaves the agreed toolchain and import upgrade pending upstream.
- **Reversal cost:** low. After a pinned SDK generates standalone delegates, remove the temporary setup and rerun analysis, drift checks and widget tests.
- **Important:** yes. The delegate set controls Material labels and other localized behavior.
- **Chosen by:** user. On item 93, the owner said, "Work around it (recommended)".
