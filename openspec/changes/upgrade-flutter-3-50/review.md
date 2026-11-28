# Review

## Metadata

- **Round:** 3
- **Prior round:** Approved S1–S4 and D1–D2.
- **Reviewer:** cross-model CLI (Codex)
- **Reviewed:** `.openspec.yaml`, `proposal.md`, `design.md`, prior `review.md`, `tasks.md`, the Specwright schema and review template, the cited main specs and tracked source, and ADRs 0001, 0002, 0003 and 0010. Compared the clarification against the committed design and tasks. This review used repository reads only. Build and test results were outside its scope.

## Findings

### Critical (blocking)

None.

### Moderate

None.

### Suggestions

None.

## Verdict

Each rule under `Existing requirements unchanged` already appears in its cited main-spec range. The owner approved treating all five as baseline requirements and retaining their verification. A spec delta would duplicate those rules, so `skip_specs: true` remains appropriate.

| Baseline rule | Main-spec location | Verification retained |
|---|---|---|
| CI takes SDK pins from mise and declares no separate Flutter or Dart pin. | `continuous-integration/spec.md:19-24` | Task 1.1 verifies the sole pin, platform lock entries and SDK version under mise. |
| One Pub resolution produces one root lockfile for the workspace. | `workspace-layout/spec.md:9-14` | Task 1.2 requires a targeted workspace solve and an enforced-lockfile resolve. |
| Shared packages and tools stay pure Dart. | `workspace-layout/spec.md:46-59` | Task 1.3 retains `mise run purity` and confines tooling-only Flutter references to generator text and rejection fixtures. |
| Kaname's Ember tokens are generated from `brand/tokens.json`. | `ember-ui/spec.md:9-22` | Task 1.3 retains regeneration, `tokens:check`, and comparison of token values and CSS. |
| CI builds all six release targets and leaves iOS unsigned. | `continuous-integration/spec.md:53-66` | PR follow-up explicitly verifies all six release targets with iOS unsigned. |

C6 has a source comment at the `dart` declaration in `brand/tools/build.mjs` that identifies the standalone generator's ownership and the separate Kaname generator. C8 has a comment on `_KanameAppState.build` that records when the standalone delegate setup can be retired and cites Flutter #191072. C7 has a destination only if a matching Dart #64917 AOT crash implicates an editable first-party function. In that case, the function's comment records the issue and removal condition, and PR follow-up requires verifying the same release target and filing the removal issue. A matching crash with no authorized first-party fix goes to the owner.

The clarification changes how the five baseline requirements are recorded and makes unsigned iOS verification explicit in the task. The diff changes no design decision, product behavior, or verification gate. The existing localization assertions, Ember goldens, drift checks, and release verification remain in the plan.

VERDICT: APPROVE

## Required Changes

None.

CHANGES_APPLIED: n/a

## Rebuttals

None.