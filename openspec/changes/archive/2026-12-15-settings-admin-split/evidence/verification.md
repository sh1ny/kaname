# Verification

## Scope

The review covers changes a pilot, administrator or API caller can reach, including capabilities, whose data can be seen, session changes, revoked access, and reads from EVE. The existing group-assignment lookup stays under Settings. Character-name search belongs to `corp-groups-access`. Checks for internal callers that shipped code cannot reach are separate from the behaviour scenarios.

## Browser

Chrome for Testing 156.0.8078.80 ran the WebAssembly build behind the shipped Caddy configuration. The browser test covered twelve cases, including these screens and inputs:

| View | Address | What the browser showed or did |
|---|---|---|
| Appearance | `/settings/appearance` | A signed-in bookmark focused the page heading. System mode followed both light and dark browser preferences. Settings listed Groups and access for an authorized viewer. |
| Install health | `/admin/health` | The page opened for an authorized viewer and ran a check. The fixture showed Postgres and Redis up, without an imported build or an affiliation schedule. Good results have check marks and tinted labels. Cards in each desktop row have equal height. |
| Static data and What changed | `/admin/static-data` and `/admin/static-data/report` | The fixture has no builds. Static data reports that nothing has been imported, and What changed reports that there is no previous build. The browser test advances the report clock after reading each result so the next visit does not run into the database work limit. |
| Groups and access | `/settings/access` | At 390 px, Escape closed the drawer and Enter reopened it from the restored focus. Choosing Groups and access closed the drawer and opened the existing group page. At 1440 px, the contextual sidebar listed the entry. |
| Old Settings bookmarks | `/settings?pane=one#server` and the game-data bookmark | The sign-in return opened the canonical address. The game-data return preserved repeated query values and focused Game data on this device. Back did not add an alias entry. |
| Old report bookmark | `/settings/static-data/report` | The bookmark opened the canonical report for an authorized viewer. An account without Admin access could not open it. |

The 1440 × 900 and 390 × 844 captures show both light and dark. Appearance puts the theme control beside its label in a wide window. On phone, the control sits below the label and fills the card width. The interim drawer shows the existing Groups and access entry. The assignment page is unchanged. The app shows only shipped areas allowed by the viewer's grants.

Widget tests check that Appearance, Install health, Static data and What changed have one focusable title on phone. The tests also check 48-pixel targets for the theme choices, Install health actions, Static data controls and report rows. The headings have no control ring. Install health keeps the heading type used on other Settings pages and uses the available desktop column width.

## In-flight checks

| Work | What can change before it returns | Observable behaviour and test |
|---|---|---|
| Capability summary and busy retry | Route, visibility, target, membership or signing session | Admin navigation keeps same-viewer labels during a recheck, but data and actions disappear. The last selected route wins. A replaced viewer or failed check loses all old labels. "Going between Admin pages rechecks access", "Losing access during an Admin recheck", "A queued busy retry cannot follow a signed-out viewer". |
| Drawer and command palette | A grant or signer changes after selection | The delayed phone navigation cannot open a newly denied page. Retained Sign out cannot sign out a replacement viewer. "Capabilities change during a phone search navigation", "Enter on a highlighted Sign out cannot sign out a replacement viewer". |
| Interim assignment list and writes | Selected group, assignment kind, grant or actor changes | A pending read prevents changing selection. Refreshing access replaces the old assignment visit; a response for the first group cannot update the second. Confirmation rechecks the group and current grants. "An assignment read cannot follow a changed group selection", "A late group reply cannot restore revoked access", "The exact assignment is removed or refused". |
| Public connection check and Install health | Server target, page, actor, grant or Postgres status | Settings keeps the report for the current target during another check. Admin hides its tiles and rechecks access on database failure. If access returns, it reads both tiles under the new grant without another public health check. Replies under the old grant cannot fill the tiles or revoke the new grant. "The target changes while checking", "Database failure prevents confirming access", "Recovered access reads both tiles under its fresh grant", "A late sweep from a previous viewer cannot replace the current report". |
| Installed policy, labels and sweep | Page, viewer, grant, boot or continuation kind | A denied request returns no rows or timing and queues no name lookup. A failed name refresh keeps existing rows. Another boot restarts at the first page without retaining older slices. First-known and coalesced runs do not replace the full-sweep report. "Policy is requested without authority", "The caller cannot read sweep status", "A delayed Admin answer is no longer applicable", "A restart partway through Refresh names discards every earlier slice", and the affiliation runtime tests. |
| Static-data status and report | Backgrounding, leaving the page, target, viewer or grant | Polling stops without cancelling a pending answer. The report child starts no polling. A previous report read cannot replace the current viewer's report. "Background suspends polling until foreground", "Report page open", "A previous viewer cannot repopulate the change report". |
| Static-data update, rollback and auto-update | Target, credential, grants, visibility, installed build revision, setting revision or elapsed time | The confirmation closes if the build or setting changes, but stays when the window loses focus. No call is sent for an invalid confirmation. The server rechecks admission for writes. Already admitted work continues without enabling another viewer to follow or retry it. An expired follow requires a fresh builds read before another press. "Builds change during rollback confirmation", "A replacement viewer does not follow the earlier admitted update", "A replacement viewer cannot retry the earlier job or setting write", "Revoking a right hides admitted work without cancelling it", "following stops at 10 min with outcome unknown". |
| Own requests and released totals | Route, origin, credential or membership revision; a totals grant can also change | Older-page failure retains the accepted page and cursor. Private receipts and cached character names stay with their own viewer. A revoked totals grant hides its result without removing eligible own history. "Own history opens automatically and retries the same older page", "A pending own response cannot cross a visit, member change or viewer", "A late receipt cannot cross a server change", "A late totals answer cannot cross another authorized viewer", "A revoked totals right drops the late response, not eligible own history". |
| Desktop registration and Skills | Browser approval or keyring write pending; solo skills disabled or rejected | Cancel applies only before browser approval settles. An unconfirmed client ID is not used to start approval. A failed read-back preserves the previous registration. The connected handoff only opens the local registration controls. After Disable or a rejection, the pilot can authorize again. A rejection survives reopening and the pilot can still disable the local permission. See the Local EVE controls scenarios in [the test map](../tasks.md). |

## ADR and contract checks

- ADR 0005 and ADR 0017: desktop registration does not move a character, request approval or substitute a new ESI holder. Account and characters still owns connected characters, devices and permissions.
- ADR 0006, ADR 0020 and ADR 0024: the Admin reader can obtain only the installed declarations, not the account observation reader. Own call history uses the existing receipt ownership predicate and names already loaded for that viewer. Admin totals use the existing release and contributor thresholds; they do not return receipts.
- ADR 0007 and ADR 0016: installed organisation labels use the shared scheduler and its name cache. A lookup never evicts an active roster collection. Health reads do not start an affiliation run. The four-request limit and existing write behaviour remain.
- ADR 0009: Install health reports the affiliation sweep and failures specific to static data. General worker crash reporting moves to `worker-health`, as approved in U13.
- ADR 0010: route and provider state stays in the app. HTTP adapters and the server’s installed policy projection do not use Riverpod.
- ADR 0004, ADR 0013 and ADR 0018: device bundle recovery remains in Settings, and install changes use existing scoped writes. The public report keeps its original keys and field shape. The app omits corporation and alliance record keys, retains counts and field changes, and explains the omission. Unconfirmed operation replies and timestamps never borrow facts from a later status read.

## Mutation checks

The named tests failed with each temporary change below. The source was restored before the final test runs.

| Check | Temporary change | Test that failed |
|---|---|---|
| M01 | Skip the one delayed access retry | An access check hits the server work limit |
| M02 | Accept a summary for a superseded navigation choice | Going between Admin pages rechecks access |
| M03 | Accept a queued phone search choice without rechecking the offer | Capabilities change during a phone search navigation |
| M04 | Open Admin with any confirmed grant | A viewer has only one Admin capability |
| M05 | Keep protected Health contents when Postgres is down | Database failure prevents confirming access |
| M06 | Accept a name refresh from a different boot | A restart partway through Refresh names discards every earlier slice |
| M07 | Keep rollback open when the same viewer sees a new build or setting | Builds change during rollback confirmation |
| M08 | Keep the previous viewer’s admitted action in the replacement session | A replacement viewer does not follow the earlier admitted update |
| M09 | Accept a status answer for a page visit that ended while hidden | Background suspends polling until foreground |
| M10 | List corporation record keys in the app | The report contains a corporation record change |
| M11 | Accept own receipts without the current visit and membership check | A pending own response cannot cross a visit, member change or viewer |
| M12 | Accept released totals from another viewer | A late totals answer cannot cross another authorized viewer |
| M13 | Allow going back while an assignment read still owns the selection | An assignment read cannot follow a changed group selection |
| M14 | Clear the unknown action notice with a builds read that started too early | following stops at 10 min with outcome unknown |
| M15 | Accept a connection check from an earlier target | The target changes while checking |
| M16 | Accept private receipts without the current server and viewer check | A late receipt cannot cross a server change |
| M17 | Treat the report child as the builds page for polling | Report page open |
| M18 | Apply a sweep reply without checking its Health visit | A late sweep from a previous viewer cannot replace the current report |
| M19 | Fetch totals without confirming its separate grant | A revoked totals right drops the late response, not eligible own history |
| M20 | Discard the heading fragment on an old game-data bookmark | A legacy game-data bookmark retains its heading and repeated query values |
| M21 | Admit a delegated manager to installed policy without the access-admin grant | Policy is requested without authority |
| M22 | Release the sweep phase without the access-admin grant | The caller cannot read sweep status |
| M23 | Accept a cursor with the wrong boot stamp | Tree and rules preserve installed order and reject a cursor from another boot |
| M24 | Mark a sweep with skipped characters as fully completed | A refused or incomplete batch does not make the sweep an all-clear |
| M25 | Accept a protected report reply after its page belonged to another viewer | A previous viewer cannot repopulate the change report |
| M26 | Remove confirmed labels while the same viewer changes Admin pages | Going between Admin pages rechecks access |
| M27 | Allow an already-fired busy retry to dispatch after sign-out | A queued busy retry cannot follow a signed-out viewer: timer fired=true |
| M28 | Do not resume a pending follow when the grant returns after the page becomes visible | a denied setting write pauses reads without replacing the admitted job |
| M29 | Treat an opted-out solo pilot as still authorized | A reopened solo grant shows the rejection and can be disabled or reauthorized |
| M30 | Ignore the rejected grant saved by the credential store | A reopened solo grant shows the rejection and can be disabled or reauthorized |
| M31 | Skip the fresh tile reads when Install health regains access | Recovered access reads both tiles under its fresh grant |
| M32 | Show Saved even when the confirming answer belongs to the previous visit | An auto-update confirmation is announced only on its own visit |
| M33 | Include rollback outcomes in the Install health update warning | A rollback failure is not an update failure on Install health |
| M34 | Tell the viewer to press Update now even without that button | Empty-build copy follows the Update now action |
| M35 | Discard the write confirmation when the status snapshot arrived first | a fresh status can arrive before this visit receives Saved |
| M36 | Keep the save confirmation after a newer committed revision | a newer auto-update revision replaces the value and clears Saved |

## Test runs

| Check | Result |
|---|---|
| Complete app suite (`test/`) | 1,281 passed; 10 skipped |
| Complete Ember UI suite (`test/`) | 27 passed |
| Affected server suites: access, affiliation, member-state and roster reads, call-log ingestion and release, Redis scheduling, public report, and health probes | 213 passed |
| `mise run test:server:client` | 1 passed |
| `mise run test:server:web` | 10 passed |
| `mise run test:tools` | 348 passed, including the account storage boundary check |
| `mise run build:web` and `webbuild:check` | Self-contained single-threaded WebAssembly build |
| `mise run test:browser` | 12 passed |
| `mise run analyze`, `mise run format:check`, `mise run l10n:check`, `mise run server:drift` | Passed |
| Device-local time test with `TZ=America/Los_Angeles` | 1 passed |
| `mise run spec:validate` | 36 passed |

The table covers the affected server suites. The broader server run reached its time limit. Its failures were in tests that use the configured Redis port; those files passed with Redis listening on that port.
