# Review

## Metadata

- **Round:** 4
- **Prior round:** Approved the five baseline requirements and their existing verification after rounds 1 and 2 approved S1–S4 and D1–D2.
- **Reviewer:** cross-model CLI (Codex CLI)
- **Reviewed:** `.openspec.yaml`, `proposal.md`, `design.md`, `review.md`, `tasks.md`, the Specwright schema and template, cited tracked sources and evidence, ADRs 0001, 0002, 0003 and 0010, and the worktree diff against `6209a04614`. Used repository reads and the supplied upstream compatibility facts.

## Findings

### Critical (blocking)

None.

### Moderate

1. **The localization context describes the pre-upgrade wiring as current.** The cited range stops before the active delegate list. The app now registers `AppLocalizations.delegate` and spreads the standalone `GlobalMaterialLocalizations.delegates`, while the generated legacy list remains in the source. This obscures whether S4 and C8 have already been applied and could send a maintainer to the generated list to change active localization behavior. [Design context](openspec/changes/upgrade-flutter-3-50/design.md#L28) · [Active delegate registration](app/lib/app.dart#L64) · [Generated legacy list](app/lib/l10n/generated/app_localizations.dart#L86)

### Suggestions

None.

## Verdict

AGP 9.1.1 meets Flutter 3.50.1's hard minimum and addresses the dependency-validation failure reported on `6209a04614`. The existing Gradle 9.3.1 wrapper meets Flutter's hard minimum and Google's compatibility requirement for AGP 9.1.1 with JDK 17. Flutter's Gradle 9.5.0 threshold is a warning. The proposal records the Google Maven artifact date and the advisory checks for the exact Maven coordinate and version. The existing Android release job keeps dependency validation enabled. A pass on the patched PR head is still required to confirm the fix through release compilation.

S1–S4 and D1–D2 still hold. The existing verification covers the single mise SDK pin, the single workspace resolution and root lockfile, pure-Dart package boundaries, Ember token generation, and all six release targets with unsigned iOS. The Android patch fits the existing release verification, so the unchanged tasks and `skip_specs: true` remain appropriate.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. In `design.md`, identify `AppLocalizations.localizationsDelegates` as the pre-upgrade wiring. Cite `app/lib/app.dart:64-68` for the current standalone registration and keep the generated legacy list documented separately. Preserve S4, C8, and the conditional generated-file diagnostic workaround.

CHANGES_APPLIED: yes

## Rebuttals

None.