# Review

## Metadata

- **Round:** 2
- **Prior round:** Approved with five required changes. The owner then approved S4 on localization, prompting a full review.
- **Reviewer:** cross-model CLI (Codex)
- **Reviewed:** `.openspec.yaml`, `proposal.md`, `design.md`, Round 1 `review.md`, the Specwright rubric and template, ADRs 0001, 0002, 0003 and 0010, and the `continuous-integration`, `workspace-layout`, `ember-ui`, `app-shell`, `web-build`, `third-party-notices` and `dependency-licences` specs. Checked the cited tracked sources, the localization drift checker and widget harnesses, and the supplied Flutter 3.50.1 generator evidence.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

None.

## Verdict

`skip_specs: true` remains appropriate. The existing requirements cover the locked toolchain, the single Pub resolution, pure-Dart packages, Ember generation and UI behavior, dependency notices, and all six release builds. S4 changes delegate registration while retaining the app's generated English strings and its fallback for unsupported locales. The existing `en-GB` and `ja-JP` widget tests exercise that behavior through the app. [App shell spec](../../specs/app-shell/spec.md#L85) · [Localization widget tests](../../../app/test/shell/localisation_test.dart#L8)

The pinned generator still emits the legacy delegate list. S4 gives the app and the affected widget harnesses an explicit delegate list and makes the generated-file annotation conditional on analyzer diagnostics. The drift checker copies `app/l10n.yaml` into its temporary generation directory and compares the regenerated files against the committed output, so the inline header can flow through the existing check. Build, analysis, drift and widget results remain to be verified during apply. [Generated delegate list](../../../app/lib/l10n/generated/app_localizations.dart#L73) · [Localization drift checker](../../../tools/kaname_tools/lib/src/l10n.dart#L184)

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals

1. **Dependency notices.** Accepted by reviewer. State & Ownership requires `mise run notices` after the accepted Pub solve and before `mise run check`. The licence and SBOM gates are retained.
2. **Standalone Ember setup.** Accepted by reviewer. The proposal calls for adding `brand/README.md` and updating the Flutter setup in both `brand/BRAND.md` and `DESIGN.md` to require a direct `material_ui: 1.11.1` dependency before consumers copy the helpers.
3. **SDK floors.** Accepted by reviewer. A1 requires comparing the resolved SDK requirements and newly used APIs with the affected packages' declared minima. D1 records the owner's decision to retain compatible floors and routes any necessary increase back to the owner.
4. **Token generator ownership.** Accepted by reviewer. C4 covers the Kaname package's generated tokens. C6 assigns the standalone output to the Node generator with a source-comment destination. The renderer citation now includes the formatter call.
5. **AOT fallback.** Accepted by reviewer. S3 and the release failure row restrict a matching workaround to editable first-party source and require an owner decision if that route is unavailable. The proposal and C7 require the source comment to cite the SDK issue and tie removal to a successful build of the affected target on a fixed pin.