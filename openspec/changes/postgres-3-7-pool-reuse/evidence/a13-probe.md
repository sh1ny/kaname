# A13 discovery run

The run used Serverpod 4.1.2, Dart 3.14.0, embedded Postgres on WSL and a temporary dependency override for `postgres` 3.7.0. It ran before #58 merged, on base `de895771acdadd073fff5a4e23f25f34be16094b`. The server manifest still pinned 3.6.0. The Serverpod pool held up to 16 connections through `TcpProxy`, with test-harness rollback disabled. A separate Postgres connection held the advisory lock that blocked the query and observed the interrupted backend before the next pool checkout.

Inside each interrupted transaction the probe confirmed read-only mode, a `SET LOCAL kaname.probe` marker and a session-level advisory lock. The advisory lock survives transaction rollback, so its absence on the reused backend shows that rollback alone did not clean the session. In the hard-timeout case the proxy withheld replies through the failing session future, then released them before checkout.

| Driver path | Cancel connection accepted | Session future ended | Interrupted backend (PID, start UTC) | Observer before checkout | Next borrower (PID, start UTC) |
|---|---:|---:|---|---|---|
| Replies flow | 60.002757 s | 60.030744 s, `DatabaseQueryException`, SQLSTATE `57014` | `112296`, `2026-11-28 23:51:24.804289Z` | `idle`, last query `DISCARD ALL` | `112296`, `2026-11-28 23:51:24.804289Z` |
| Replies withheld | 60.003374 s | 75.003620 s, `TimeoutException` with a 75 s budget | `112651`, `2026-11-28 23:52:30.410371Z` | No matching backend in `pg_stat_activity` | `112652`, `2026-11-28 23:52:30.415499Z` |

Both next borrowers reported `transaction_read_only = off`, no local marker and no advisory lock. The hard-timeout borrower used a different backend, which was already open; the interrupted backend was gone by the observation. These timings describe the run, not test pass criteria or overall session deadlines.

```sh
mise exec -- dart test --no-color --no-retry --reporter expanded \
  --name 'A13:|two reads holding both tokens|a stalled read admits at most 256 waiters|two report reads lose their connections' \
  test/integration/static_data/{postgres_connection_probe,status_cache,report_route}_test.dart
```

The command ran in `server/kaname_server` against an isolated short-path Postgres data directory and a test Redis container on an ephemeral loopback port. The hard-timeout probe and all three public-read scenarios passed. The clean-cancellation probe failed only the old backend-replacement assertion, after the assertions of clean state passed. The run finished with four passing tests and one expected failure.

## Final pin

The stricter probe ran with the manifest pinned to 3.7.0 on top of #58. It confirmed the actual lock wait and a complete CancelRequest for the interrupted backend in both cases. In the held case it also observed that same backend abort the blocked statement while the proxy still withheld its replies. Both cases independently reacquired the exact session lock after checking the borrower.

| Driver path | CancelRequest observed | Session future ended | Interrupted PID | Observer before checkout | Borrower PID |
|---|---:|---:|---:|---|---:|
| Replies flow | 60.004230 s | 60.021173 s, SQLSTATE `57014` | `118642` | `idle`, last query `DISCARD ALL` | `118642` (same start time) |
| Replies withheld | 60.002870 s | 75.003032 s, `TimeoutException` reporting 75 s | `118977` | No matching backend | `118978` |

The focused run passed both A13 cases, both named status bounds, the status join at the token limit, the 10 s report statement cap, setting invalidation and the operation and admin token limits. Its only failure occurred before the connection-loss scenario: Serverpod migrations need a second connection, which the one-socket fault fixture had disallowed. The fixture now boots its one-socket server against the already migrated scratch database. The named report connection-loss test then passed with both socket cuts, the original work-count and deadline assertions, the payload bound and the missing-reply case.

Pre-ship review found that the hard timeout could remove the aborted backend before a slow observer saw it. The probe now lets the real driver timer expire but holds its callback until the observer confirms the cancellation. The held-path rerun observed the CancelRequest at 60.003221 s and the driver timeout at 75.009359 s with a reported 75 s budget. The interrupted backend was gone before checkout, and the borrower was clean.

The next review found the same race before soft cancellation. Both final probes now observe the active lock wait after the real 60 s timer is due, then release its callback. The clean case sent CancelRequest at 60.006237 s and ended at 60.021268 s with SQLSTATE `57014`; the held case sent CancelRequest at 60.003551 s and ended at 75.003130 s with the reported 75 s budget. Both passed.

The owner approved one additional pre-ship fix on 2026-11-29 (item 136, decision `e4267`). Each report fault now records its transaction's backend PID before issuing the query, so a backend still waiting after an earlier socket cut cannot satisfy the next attempt's lock observation.

The owner approved moving the independent advisory-lock check before the next checkout (item 136, decision `e4278`). This prevents cleanup at checkout from masking a lock left behind by the interrupted transaction.

The owner approved a test and design fix for the report's missing-reply case (item 136, decision `e4294`). The test now waits for the same backend to finish the report query and for the proxy to hold reply bytes before it advances the fake clock.

PR CI found a second lost-reply outcome: the driver closed the connection at 75.009614 s and Serverpod surfaced `DatabaseQueryException: Query cancellation failed; connection closed.` The exact `TimeoutException` assertion stopped the test before checkout. A local replay held the 75 s query callback so the driver's 15 s cancel-reply timer could expire. It reproduced the CI error at 75.021039 s, saw the interrupted backend disappear, acquired the advisory lock before checkout, and observed clean defaults on the replacement. Both timeout paths preserve A13. The regression now allows only those two lost-reply errors and checks the same cleanup after either.

## Licence

The published `LICENSE` files for 3.6.0 and 3.7.0 are byte-for-byte identical (SHA-256 `6e1bc1cd1436a3e57e1b596adc817022ae756a9973f29b4cc5fa9871a25e8179`). Both contain the BSD-3-Clause template with unfilled placeholders. The owner approved the exact-version 3.7.0 exception on 2026-11-29, item 136, decision `e4249`.
