# Native sign-in verification

## Persistence

The Linux app run passed 1,567 tests. The 11 skips all require Windows
secure storage, including DPAPI replacement, interruption, interleaved writes
and an unreadable committed file. They need a Windows run. The server run
passed 309 tests across the connected and web SSO, session management and
migration suites on a disposable Postgres cluster using `tool/test_database.dart`.

These runs cover rows 1–17, 44–49 and 58–63. The app saved a sign-in, closed
and reopened the real installation journal, confirmed the original session,
changed server, signed in there and signed out. The next restart sent no
credential. The server checks showed no new issuance or deadline extension.
The app tests used controlled credentials and transports, not a live EVE
account or the system keyring.

The Linux lock tests exercised separate processes. Controlled reads, writes,
viewer replies and deletions covered changing the server and switching back,
signing out with both stores unavailable and losing a reply after an unlink
or Undo. After restart the unresolved write allowed only revocation. No test
replayed a membership change.

## Coverage after integration

The [test map](../tasks.md) covers 99 scenarios in 27 test files. All 113
scenario-to-file links have a passing automated check. The standalone row
uses three separate checks for the gate, character chip and Settings. A
browser or widget test does not establish how a signed device handles a link.

## What can change during a request

Read row numbers in test-map order, starting at **Confirm before opening
the destination**. Each pair below covers the ordinary completion and a
change before the held operation can finish.

| State that can change | Rows | Orderings and observable outcomes |
| --- | --- | --- |
| Server address, API path or build target | 1–5, 11, 49, 63 | A confirmed viewer opens the destination. Changing the address before a health, viewer or save reply drops it. Switching from A to B and back cannot publish A's old generation. |
| Installation and secure writer | 6–13 | A verified write survives restart. Suspend, write, read back and publish are separate failure points. Locked, damaged, copied or stale bytes cannot establish eligibility. The holder and session writer share the lock. A delayed delete cannot remove the replacement. |
| Sign-out, removal or Undo | 14–17, 51–53 | A definitive refusal can restore only the original actor. After submission, restart can revoke but never replay the write. Failure to record either local exclusion or remote revocation leaves sign-out unconfirmed. |
| Browser and listener lifetime | 18–29, 41–43, 86–89 | Reopen preserves the deadline. The original answer wins while help is open, but not after replacement. Cancellation, disposal and expiry release the pending request without affecting its successor. |
| Redeeming or releasing an answer | 23, 50, 54–57, 90–95 | Release before admission prevents a write. Release after admission cannot free the slot or stop the write. A wrong proof, action, actor or answer does not consume the rightful app's result. Duplicate submissions cannot write twice. |
| Session, character, membership or holder | 30–36, 44–49, 58–85 | Sign-in needs confirmation. Replacing the bearer, even for the same signer, invalidates the previous actor. A changed revision, owner, permission or computer cannot authorize a grant or disclose a stale name. Reconcile an unknown write by reading rather than repeating it. |
| Cold phone and interrupted storage | 37–40 | Reject an unavailable proof, rotated session or expired attempt. Check time before and after refreshing the selected character. Only definitive invalid entry restores the original attempt. A submitted change is read back, never repeated. |
| Browser response | 86–89, 96–99 | The server selects the destination. The phone reports approval, the computer reports a confirmed result, and a second visit cannot expose the code. The proxy also suppresses private data when the upstream is down. |

## Changes the tests detected

Seventeen independent mutations failed their intended checks. Each was
removed before the next, and the original source bytes matched before the
integrated runs.

- `native_return_test.dart`: accept a privileged port, redirect to a different
  port, or insert an unescaped character name into a page.
- `native_cancel_test.dart`: skip the release proof or release an admitted
  completion's slot.
- `native_completion_test.dart`: ignore the initiating proof, ignore the
  answer, allow a second claim, or report a cancellation as an outage.
- `character_approval_test.dart`: let a different session claim the grant.
  The initial refusal check missed this because a later authorization check
  still rejected it. The initiating app must also redeem the same code and
  read Skills at the returned revision.
- `phone_return_test.dart`: accept a rotated actor, or allow equality with
  the deadline before or after a character refresh. The second clock check
  initially masked the first. The tests now check the number of refreshes as
  well as the absence of a completion request.
- `native_session_store_test.dart`: skip readback or accept an earlier
  secure-store snapshot with the same address. The latter case now restores
  the old bytes under the newer installation record before restart.
- `account_recovery_test.dart` and `native_waiting_sheet_test.dart`: ignore
  revocation-only state or accept an old desktop return during a fresh wait.

## Design checks

[ADR 0026](../../../../docs/adr/0026-native-return-and-saved-sessions.md)
records the proof pair, nonexclusive handlers, independent eligibility,
localhost exception, loopback bind, malicious initiator and unconfirmed
sign-out (C1–C3, C5, C12, C16, C19). The device store documents lock lifetime
(C4). The native-session requirements cover confirmation and routing, phone
recovery, upgrades, revocation only, server identity and fresh code requests
(C6, C7, C9–C11, C15, C18). The ESI SSO requirements cover safe rendering,
phone approval, server authorization and release (C8, C13, C14, C17).

## Integrated checks

- Flutter 3.50.3, Dart 3.14.3 and Serverpod 4.2.0. Workspace resolution did
  not change the lock. Generation produced no model changes. Server tests
  used `tool/test_database.dart` and migration `20261216102010502`.
- `mise run check` passed, including 1,678 app tests with 11 skips.
  `mise run test:server` passed 1,356 server, one client and ten web tests.
- Nine Chrome tests passed. `mise run build:web` produced a self-contained
  single-threaded build. All 14 `mise run test:browser` cases passed.
- `mise run stack:test` passed 30 checks. Three stream probes could not
  join the expected `kaname_default` network under a custom project name.
  All three passed after correcting the network setup. The gateway probe
  also required the default project name because it recreates the server.
  The temporary stacks and volumes were removed.
- `mise run spec:validate` passed all 38 items. The change remains below
  the 21,000-line limit excluding generated files.

## Checks still requiring devices

CI builds are not device checks. Follow the [deployment checks](../../../../deploy/README.md)
for the Windows restart and sign-out, desktop browser focus and abandoned
tabs, Linux keyring lock and retry, signed Mac sandbox and Keychain
coexistence, signed Android Chrome and iPhone Safari returns, competing
handlers, backup and reinstall. Real EVE approval, mobile app termination,
VoiceOver and TalkBack were not exercised locally. The automated checks
used synthetic approvals, real loopback sockets and simulated phone events.
