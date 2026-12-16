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
