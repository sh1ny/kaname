# Tasks

## Test map

No delta specs. The map includes the existing scenarios and implementation assumption checked by this upgrade. Server paths are relative to `server/kaname_server/test/integration/static_data/`.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| A13 and C1 | Clean cancellation | `postgres_connection_probe_test.dart` | A13: next borrower sees clean state after a clean cancellation | red (discovery: the old replacement assertion) |
| A13 and C1 | Hard timeout with replies held | `postgres_connection_probe_test.dart` | A13: next borrower sees clean state after a lost reply | green with the old check; verify with final pin |
| Status reads are shared and time-limited | Repeated lost replies | `status_cache_test.dart` | two reads holding both tokens start no third read and an unrelated query completes | green |
| Status waiters are capped server-wide | Waiting calls during a stall | `status_cache_test.dart` | a stalled read admits at most 256 waiters, the rest fail at once, and health still answers | green |
| Status waiters are capped server-wide | Join while both tokens are held | `status_cache_test.dart` | a call joins the current-generation read while both tokens are held | rerun with final pin |
| The change report answer is bounded | Repeated connection losses | `report_route_test.dart` | two report reads lose their connections and retain their own work tokens until statement grace ends | green with the old test; verify with fault barriers |

## 1. Pin the proven driver

- [ ] 1.1 [evidence] Verify A13 before pinning 3.7.0. Record the clean and hard timeout results, the expected failure of the old replacement assertion, and the existing public-read bounds results in evidence/a13-probe.md.
- [ ] 1.2 Carry C1 into `_probePooledTimeout`. Verify the actual lock wait and cancellation on both paths, then assert clean borrower state and independent release of the session advisory lock. Do not assert backend identity.
- [ ] 1.3 Repair the existing report test under decision e4239. Use real sockets and an explicit lock/cleanup barrier in place of the short SQL deadline and query retries. Verify the same work counts, report outcomes, missing reply and payload bound.
- [ ] 1.4 Pin 3.7.0 and resolve the workspace lockfile without changing #58's versions. Regenerate and check the licence notices. Run both A13 cases and the public-read checks in the map. Also run the setting invalidation, operation token and admin token scenarios for D3, D9 and D19.

## Workflow follow-up

- Run the pre-ship review, ship and watch the PR, and archive on the PR branch before handing it to the owner for merge.
