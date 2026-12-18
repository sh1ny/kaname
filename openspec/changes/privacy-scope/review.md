# Review

## Metadata

- **Round:** 13 (re-check run)
- **Prior round:** Round 13 APPROVE_WITH_CHANGES. Two moderate findings concerned preliminary authorization snapshots and C11's destination.
- **Reviewer:** cross-model CLI (omp, openai-codex/gpt-6.3-astra)
- **Reviewed:** Both Required Changes against the current `design.md`, the proposal, both specification deltas, the requested current specifications, ADRs, architecture, M4 roadmap, project rules, named skills and cited source and test ranges. This re-check covers only the two required changes.

## Findings

### Critical (blocking)

None.

### Moderate

None outstanding. Both round-13 findings are resolved.

### Suggestions

None for this re-check.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

Both required design edits are present and satisfy the original findings.

## Required Changes

1. **Applied.** D6 now requires Skills membership and handoff target facts to come from the same statement as the initial live-viewer lookup. The authoritative admission checks remain in place without additional lookups. The "Revoked between scope and query" entry specifies event-barrier tests for revocation followed by linking a previously unrelated character. Neither path may distinguish that character from an absent target, enter its dispatch gate or expose its revision.
2. **Applied.** C11 now names ADR 0027 as its sole destination. The closing ADR list explicitly includes C11, consistent with D7 and D13.

CHANGES_APPLIED: yes

## Rebuttals

The author accepted both findings. The reviewer accepts both edits as resolving them.