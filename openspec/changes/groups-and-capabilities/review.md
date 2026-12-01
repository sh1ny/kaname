# Review

## Metadata

- **Round:** 2, required-changes recheck
- **Prior round:** Round 1 returned `REVISE`. Round 2 recorded all nine findings as resolved and identified the two required changes rechecked here.
- **Reviewer:** cross-model CLI (Codex)
- **Reviewed:** Round 2 Required Changes, revised D7 and resource table, `static-data-admin` and `esi-call-log` delta specs, and the tracked static-data and ESI admission paths. Implementation and tasks have yet to start.

## Findings

### Critical (blocking)

None.

### Moderate

Both round 2 findings are resolved in the revised design and specs.

### Suggestions

None.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **Static-data reservation cleanup. Applied.** Update now and Roll back both call the tracked admission helper, where reserving a slot sets the active operation ID and `_inMemory` can supply replay responses. D7 now keeps that reservation provisional and requires both replay paths to withhold admitted-job evidence until the final check allows the request and the insert starts. The refusal scenario holds the provisional slot at the final check and covers grant revocation and unavailable authority. It requires slot release, no operation row or worker dispatch, and successful reservation by a later authorized request. D7 also requires clearing matching provisional state and limits uncertain-insert settlement to inserts already dispatched. [D7](openspec/changes/groups-and-capabilities/design.md#L86) · [Replay behavior](openspec/changes/groups-and-capabilities/design.md#L236) · [Delta scenario](openspec/changes/groups-and-capabilities/specs/static-data-admin/spec.md#L38) · [Endpoint callers](server/kaname_server/lib/src/static_data/static_data_admin_endpoint.dart#L22) · [Admission helper](server/kaname_server/lib/src/static_data/admin_admission.dart#L126) · [Settlement and cleanup](server/kaname_server/lib/src/static_data/admin_admission.dart#L194)
2. **ESI totals sublimit. Applied.** The tracked `own` and `totals` paths share one per-server reader and the same account slot set. D7 and the resource table keep one read per account and four per server, with at most three totals requests, including those still at capability evaluation. The delta holds three totals requests at that check, requires a fourth totals request to return `busy` before a capability query, seal read or cache access, and requires another account to be able to read its own history while the three slots remain held. [D7](openspec/changes/groups-and-capabilities/design.md#L86) · [Resource table](openspec/changes/groups-and-capabilities/design.md#L227) · [Delta scenarios](openspec/changes/groups-and-capabilities/specs/esi-call-log/spec.md#L84) · [Shared reader](server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart#L10) · [Own-history admission](server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart#L48) · [Totals admission](server/kaname_server/lib/src/esi/esi_call_log_endpoint.dart#L98)

CHANGES_APPLIED: yes

## Rebuttals

Round 2 recorded fixes for all nine round 1 findings: auto-update authorization after the writer lock, enforcement of successful admission, same-viewer invalidation, target existence disclosure, bootstrap race and rollback, concurrent last-admin removal, archived assignments and account retirement, bounded ingress and ESI admission order, and transfer and receipt citations.