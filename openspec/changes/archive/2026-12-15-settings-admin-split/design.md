# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | Route scope, access summary, sidebar, palette and Admin readers share the live viewer. Today the status visibility binding owns both polling and access refresh (`app/lib/static_data/logic/server_static_data_status_notifier.dart:255-269`). |
| T2 State | Yes | The affiliation adapter already serializes sweeps in memory and will own the latest sweep result (`server/kaname_server/lib/src/affiliation/affiliation_runtime.dart:158-172`). Access state can be disconnected, checking, unavailable or confirmed (`app/lib/access_control/logic/connected_access.dart:45-87`). |
| T3 Concurrency | Yes | Access reads, status polling and admin operations independently settle while navigation and sessions change (`app/lib/access_control/logic/connected_access.dart:121-162`, `app/lib/static_data/logic/admin_session_notifier.dart:279-347`). |
| T4 Boundaries | Yes | New protected read methods use the existing bounded Access RPC (`server/kaname_server/lib/src/access_control/access_control_ingress.dart:7-32`). Old paths must open new destinations without breaking the sign-in return. |
| T5 Volume | Yes | The installed rule string is limited to 16 KiB, but the tree parser does not impose a coalition-member count (`server/kaname_server/lib/src/affiliation/member_state_reader.dart:25-33,63-85`, `server/kaname_server/lib/src/affiliation/org_tree_config.dart:65-72`). |
| T6 Risk | Yes | A stale app page can expose a prior viewer's protected data or submit a write under the wrong viewer. Server receipt data and release windows keep their existing privacy rules (`openspec/specs/esi-call-log/spec.md:49-84`). |

TIER: FULL

## Context

- Settings currently mounts the bundle, server dependency report, temporary access link, EVE account controls and both call-log modes in a single scroll (`app/lib/settings/ui/settings_screen.dart:179-187`, `app/lib/esi_sso/ui/call_log_panel.dart:32-42`). Account and characters already owns the connected account page and its Devices anchor (`app/lib/settings/settings_module.dart:33-39`, `app/lib/settings/settings_sections.dart:10-14`). The character detail registration handoff opens the old account fragment and focuses the local registration field (`app/lib/esi_sso/ui/character_details.dart:54-66`, `app/lib/esi_sso/ui/esi_account_section.dart:176-192`). Moving the fragments without moving that caller would strand the registration path on connected desktop.
- The sidebar currently renders a title and an empty message (`app/lib/shell/ui/sidebar.dart:16-40`). The router already registers stable branches and builds child routes from paths (`app/lib/shell/logic/router.dart:74-86,102-134`). Area visibility uses an optional capability ID; `ShellPage.visibleWhen` only filters the palette today (`app/lib/shell/logic/area_visibility.dart:28-37`, `app/lib/shell/logic/area_registry.dart:130-168`). `buildRouter` runs the signed-out gate before its redirects (`app/lib/shell/logic/router.dart:61-69`).
- The access summary is tied to the exact client and checked account. Only the two Settings paths trigger it today, and leaving them invalidates it (`app/lib/access_control/logic/connected_access.dart:97-162`, `app/lib/static_data/logic/server_static_data_status_notifier.dart:255-269`). The catalogue has access administration, delegation, static-data administration and EVE route totals. The Admin page checks reuse three of those declarations (`server/kaname_server/lib/src/kaname_serverpod.dart:24-34`, `server/kaname_server/lib/src/access_control/access_capabilities.dart:3-15`).
- The public health call reports the version and whether Postgres and Redis answer, but no server-side sample time or latency (`server/kaname_server/lib/src/health/health_endpoint.dart:24-35`). The client already shares one check per target and rejects replies after a target change (`app/lib/server/logic/server_status.dart:84-138`). Static-data status, operation and report wire reads remain public under ADR 0022. Static-data setting revisions and follow state already have a separate owner (`app/lib/static_data/logic/admin_session_notifier.dart:112-197`). The report page currently checks only `mounted` after a read (`app/lib/settings/ui/change_report_page.dart:22-42`), which is insufficient once it belongs to a gated area with retained shell branches.
- The server parses tree configuration once and builds SQL parameters from the member-state rules (`server/kaname_server/lib/src/kaname_serverpod.dart:22-34`, `server/kaname_server/lib/src/affiliation/member_state_reader.dart:49-112`). The affiliation job's `completed` means traversal finished, not that every observation succeeded (`packages/kaname_core/lib/src/affiliation_job.dart:88-97,140-197`). It reports individual issues; first-known lookups use the same job runner without the full-sweep guard (`server/kaname_server/lib/src/affiliation/affiliation_runtime.dart:175-209`).
- The server constructs the bounded public label resolver on its scheduled ESI client (`server/kaname_server/lib/src/esi/server_sso.dart:140-152`). Roster label collection uses an exact-session reference (`server/kaname_server/lib/src/esi/organisation_labels.dart:65-133`). Admin must not issue an Admin-backed reference redeemable through the roster.

## Decisions

### D1: One access decision for Admin navigation and its route guard

- **Choice:** Keep the immutable area registry and stable branch indices. One capability predicate controls which Admin pages can open or offer actions. Only the same-viewer recheck in D3 can retain navigation labels without access to their pages. A detail page can be searchable without becoming a sidebar item. Leave the interim Settings access page's direct refusal and breadcrumbs unchanged.
- **Rejected:** An umbrella grant, or filtering only the palette while allowing direct protected page widgets or routes to mount. Neither expresses the page permissions Ormy chose.
- **Reversal cost:** medium.
- **Important:** yes, controls who can see or open Admin.
- **Chosen by:** Ormy for the capability map and page visibility; agent for sharing the predicate.

Admin orders Install health, Organisation tree, Member-state rules, Static data and EVE requests. The static-data report is a child, not a landing page. `/admin` is a registered landing route, not a page offer in search. Breadcrumbs and rail or bottom-bar entry use the first usable page when there is no usable retained selection. A cold landing keeps `/admin` and shows checking, unavailable or denied as appropriate until the viewer confirms at least one grant. Changes to live access re-evaluate the landing and open the first usable page without a second user action or a not-found detour. Keep an explicit page path during a refusal. Stale palette results cannot navigate after the relevant authority changes. Leave the app home on Appearance.

### D2: Separate canonical destinations from old bookmarks

- **Choice:** Recognize old addresses in one router normalization step after the gate opens. Register only canonical pages as navigation and search destinations. Keep `/settings/access` until `corp-groups-access` moves it.
- **Rejected:** Retain the old long Settings screen behind fragments, or add alias pages to the registry and duplicate titles and search results.
- **Reversal cost:** low.
- **Important:** yes, existing links continue to work after upgrade.
- **Chosen by:** Ormy for the mapping and fixed bundle destination; agent for implementation.

| Address or entry | Destination |
|---|---|
| `/`, `/settings` with no known fragment, chip Settings | Appearance at `/settings/appearance` |
| `/settings#server`; server connection problem | `/settings/server` |
| `/settings#game-data`; game-data problem | `/settings/server#game-data`, with the bundle heading focused, regardless of capability |
| `/settings#account` | `/settings/account` when connected; `/settings/this-computer` when standalone |
| `/settings/account`, `/settings/account#devices` | Same page and Devices anchor |
| `/settings/licences` | Same address, with About as its in-app back destination |
| `/settings/access` | Same address and capability rules |
| Desktop EVE controls, including the registration handoff | `/settings/this-computer`; web and phone direct visits explain that it needs the desktop app |
| `/settings/static-data/report` | `/admin/static-data/report`, with the same gate as the canonical route |
| Appearance, Keyboard, About, own EVE requests | `/settings/appearance`, `/settings/keyboard`, `/settings/about`, `/settings/eve-requests` |
| Admin entry and pages | `/admin` selects the first allowed main page. Direct pages are `/admin/health`, `/admin/organisation`, `/admin/member-states`, `/admin/static-data`, `/admin/eve-requests`. |

Connected sign-in keeps the original path, query and fragment until the gate opens. Resolve aliases for sign-in captions using the same address rules as routing, without redirecting or building a page. Bare `/settings` still says “Sign in to open Settings”; the known personal sections name their destination. Every Admin address, including the old report address, says “Sign in to open Admin” without naming a protected page. Once the gate opens, normalize through a redirect without an intermediate history entry. Carry the query through normalization, including the phone search marker. Preserve phone search commit rules. Replace the old scroll target with a heading request where an anchor or entry needs focus. A repeated fix refocuses the heading even after the viewer scrolls away. In-app Back from the report opens Static data; browser Back and Forward retain their normal history.

Keep the connected account's route, Details UI, permission and Devices controllers. D8 covers the registration link from Details. Do not add a way to connect from standalone Settings; a connected native app uses Change on the sign-in page. A standalone desktop keeps the Sign in chip and command, opening EVE on this computer. A standalone phone shows a plain Standalone label in that position and does not offer a Sign in command. Keyboard lists only implemented shortcuts, with Cmd K on macOS and Ctrl K elsewhere. Keep existing applicable palette actions and old search terms. The query `server` matches Server connection by name and Install health by synonym, in that order.

Settings groups the pilot's pages under You and the device's pages under This app. Put Groups and access in a temporary Corp group within Settings and omit empty groups. A failed access check shows Check again under the list; the note does not show on the initial check or on a standalone app. On phone, the page-list button replaces the top-bar logo in Settings and Admin. The top bar carries the current heading. The drawer moves focus to the selected page, returns focus to its opener on dismissal, and closes and moves focus to the new heading on selection. A refused Admin address uses the refusal heading, not the protected destination's name.

### D3: Refresh the exact viewer's summary throughout the frame

- **Choice:** Keep foreground route binding independent of static-data polling. `ConnectedAccess` owns presentation grants. A secure connected viewer gets an initial check anywhere in the frame and another on protected-page entry, return from being hidden, explicit access refresh or an access-changing write. A query or fragment change on the same page does not trigger a check. No background poll.
- **Rejected:** One capability check per widget, hiding navigation on every same-viewer check, or using the old grant while its replacement is pending.
- **Reversal cost:** medium.
- **Important:** yes, defines how authority in new destinations changes.
- **Chosen by:** agent for the refresh mechanism. Ormy chose confirmed, separate Admin page access and unchanged group operations.

Use the existing secure Access client and exact viewer evidence. Keep the existing HTTPS and loopback HTTP rules (`app/lib/server/data/secure_for_admin.dart:4-10`). An insecure remote target cannot start a protected read and gets the HTTPS message without Retry. On server target, credential or membership-read suspension, discard the grants and pending protected replies. During an ordinary recheck of the same eligible binding, retain the last confirmed Admin navigation labels and mark the requested page. The top bar says Admin until the check settles. A navigation choice can replace the pending destination, not open its contents. Only the last requested page can open; search offers and actions still require live grants. Drop displayed rows and other page results at the start of the check. Focus moves to the checking message and then the destination or refusal heading. On denial, final unavailability or session change, replace the labels with the new confirmed set or remove them if none can be confirmed.

Use one logical check in flight plus the newest requested check for the current binding. Fence a superseded request before queuing its replacement. An explicit 429 busy outcome can retry the read once after an injected, randomized delay between one and three seconds. A new check or binding change cancels a queued retry. No automatic retry for denial, non-busy failures, Admin actions or group writes. Once both attempts report busy, offer Check again. Recheck the named original session on existing 401/409 cases, never the replacement session. Clear an authority snapshot on failure only when that request still owns it. Preserve existing group writes and read-only reconciliation after an uncertain result.

Foreground means the app and current route are visible, even without window focus. `inactive` alone does not clear a page or close a rollback question. Hidden, paused or detached apps stop protected reads and polling. Resume after an access check when the app becomes visible again. An activation from a still-open confirmation must pass the current client fence and the server's admission; if rights changed while focus was elsewhere, server admission refuses the write.

A protected page starts its read only while it is foreground with the required current capability. Bind it to server target, credential, access snapshot, visit and request. Cover both acceptance and disclosure: discard an old answer even when its transport was allowed, and detach stale actions when the page ceases to be authorized or foreground. Check the target again immediately before dispatching an Admin write after a modal confirmation. Do not retry an old confirmation on a replacement credential. Public health and device data do not need a privileged summary merely to continue in personal Settings.

### D4: Keep each diagnostic read with its existing owner

- **Choice:** The connection notifier still owns one public dependency check and records when this app accepted that answer. Server connection shows the pilot's connection and the in-use bundle controls. Install health shows the full dependency answer with the accepted time, a game-data snapshot and the latest full affiliation sweep. The EVE tile leads to the existing released totals; it is not a live upstream health probe. The user can retry a read without triggering any scheduled job or write.
- **Rejected:** Duplicating the public health endpoint, adding a new live EVE probe, or inferring the install's state from own receipts.
- **Reversal cost:** low.
- **Important:** yes, determines which evidence is shown.
- **Chosen by:** Ormy for existing reports plus a per-boot affiliation summary; agent for the data owners and accepted-at timestamp.

The server status notifier owns the dependency check and records when this app accepted the answer, not a server sample time. Keep the last answer while a replacement is running; on failure, keep only the time of the attempt, not the old verdict. Scope both times to the server target. Server connection shows the generic degraded notice to every pilot and the Install health link only when access allows it. Admin Health checks on entry and on Check now, including the palette command. Share a public health call already in flight; request one static-data status read and one protected sweep read per check. Do not poll from Health or start an affiliation sweep. The static-data tile is visible to an access admin even without `static-data.admin`; its link is replaced by “Ask a static-data admin.” when attention is needed. With no answer, say which tile is unknown; never infer that it is up. New timestamps use the injected clock. Render times in device-local time, except EVE's fixed release window and UTC wire values.

If the public health answer reports Postgres down, request a fresh exact-session access check before showing that answer in Install health. Hide all tiles during that recheck. If authority cannot be confirmed, keep the address on the unconfirmed-access state; an earlier same-session result does not keep any tiles visible. Server connection retains the public warning. The owner chose this behavior on 2026-12-14.

The sweep endpoint distinguishes failed capability confirmation from missing status after a confirmed permit. A current denial or unconfirmed permit invalidates the old grants and page results; a network failure or missing sweep status alone yields an unknown tile if the other evidence still confirms access. Do not start a recursive health check when access settles within the same check. A new foreground visit or manual check can try again.

Load the first own history page and the released totals on entry to their respective destinations. Give the totals reader its own visit fence. Keep live viewer and roster-change fences, pagination and admission limits. Match receipt character IDs only to names already held in the same viewer's current account list. Do not search or fetch a character to label a receipt, reuse another viewer's names, or show an ID in the absence of a match. Label known operations with readable names and fall back to their EVE operation name. The few-accounts rule applies only to private requests; an empty release does not reveal why it is empty (`openspec/specs/esi-call-log/spec.md:61-63,78-88`). Do not change the release or suppression rules or clear eligible own history when the totals grant is lost.

### D5: Move the existing static-data workflow without rewriting it

- **Choice:** Keep device sync and recovery under Server connection, and keep server status, report and mutation logic with static data. Start the existing status and operation pollers only for the authorized foreground `/admin/static-data` path. Query markers do not change that path. The report gets a separate authorized read scoped to the current visit.
- **Rejected:** Poll on every Admin page or move both public bundle recovery and install writes behind Admin.
- **Reversal cost:** medium.
- **Important:** yes, preserves existing operations and device recovery.
- **Chosen by:** Ormy for placement and compatibility; agent for binding existing pollers to the new route.

Keep the current polling intervals, failure thresholds, revision and idempotency checks. Health and the report do not poll. Show the active build's activation time only if the latest switch succeeded and made that build active (`server/kaname_server/lib/src/static_data/static_data_status_reader.dart:123-128,194-203`). Update now needs no confirmation. Offer Roll back only with a previous build. Its question names both builds, focuses Cancel and explains the effect on all apps. Compare the build numbers to determine direction; a rollback holds the build it leaves, whether that build was older or newer (`server/kaname_server/lib/src/static_data/postgres_static_data_store.dart:1033-1079`). For a switch to the newer build, use Switch in the question, progress and result but submit the same rollback operation.

On a rollback to an older build, explain that scheduled checks do not restore the held newer build. Update now can restore it while it is still EVE's newest. In either direction, a later EVE build activates automatically only when auto-update is on; when it is off, the build waits for Update now (`packages/kaname_static_data/lib/src/take_latest_build_job.dart:334-384`). If the setting is unconfirmed, say so without claiming it is on or off. If a new snapshot changes the build revision or setting, close the question with the builds-changed notice. Keep the under-lock build revision check. Distinguish submitting, accepted work, other work, refusal, confirmed results and unknown results. Only confirmed status can identify the active build after failure.

Do not cancel admitted work when the page closes or authority is lost. Pause operation follow while hidden and resume within the existing ten-minute rule only for the same viewer. A replacement credential cannot retry an earlier viewer's operation or setting write. Keep existing public operation, status and report contracts.

The change report opens a file's details beside the table on wide screens and over the table on phone. Focus the file heading on open and restore focus to the row on close. Keep the report's supplied comparison order and do not infer which build is active from that order.

### D6: Read the installed policy, not another pilot's membership

- **Choice:** Expose read-only scoped projections through the existing `accessControl` HTTP endpoint, using bounded typed Serverpod replies. Keep one parsed, immutable policy with both the SQL adapter and a paged view of its selectors. Use the same startup inputs as member-state admission and never reparse environment variables per read. An authorized Admin view reads configured subjects only, never raw affiliation rows, member rosters or a request-supplied EVE ID.
- **Rejected:** An editable copy of policy in Postgres, an environment dump, or a general organisation lookup. The deployed config is authoritative and this change adds no personal-data exception.
- **Reversal cost:** medium.
- **Important:** yes, adds a server read and limits its data.
- **Chosen by:** user for read-only tree and rules; agent for parser ownership and RPC design.

Add a typed page read for tree or rules and a typed affiliation sweep health read. Enter through the existing access admission limiter and its method allowlist, HTTP-only checks, origin and exact named-cookie rules or native bearer, and `CapabilityGate.authorize(..., accessAdminCapability)`. Apply the gate before projecting protected values or enqueuing label work. Return fixed denial, invalid or unavailable outcomes without data, including when authentication is unavailable. Extend existing production architecture checks and ingress tests to the new methods.

Page through 50 subjects at a time in installed configuration order, grouping rules in documented precedence: corporation, alliance, in-tree. Number only configured rule groups and show the unmatched outcome separately. Keep no tree and no rules independent. Explain which rules have no effect without a tree and that Guest can still apply. A coalition lists only its configured alliances. Both pages name their server setting and have no edit action. On a pagination failure, keep rows from the same authorized visit. On a continuation from an earlier boot, restart the list rather than appending to it.

Use the shared public label cache and scheduler. Return the current name and ticker or a status distinguishing pending or not yet attempted from an unavailable name. Without a configured resolver, a name is unavailable; don't show a loading state or claim EVE answered (`server/kaname_server/lib/src/esi/server_sso.dart:139-152`). Never fall back to an ID. Show Refresh names while any displayed row is pending. Re-read only loaded slices with pending names, once per slice, one at a time through the same bounded authority check and boot-scoped cursor. Do not fetch unseen slices or send IDs. On a failed read, preserve row order and values and offer Try again. Update labels only for the matching visit and boot. On a boot change, restart rather than mix pages. Remove Refresh names when nothing is pending.

The Admin read never waits on EVE. Share the queue and cache but create no roster batch or collection reference, so the Admin read cannot evict a roster collection. Keep the existing cache bounds and retry cooldown. Logos use the fixed EVE host and fallback. Return no raw config string, secret, unbounded list or per-character result.

### D7: Report one sweep per boot without changing the sweep

- **Choice:** The existing affiliation runtime owns one immutable snapshot for its latest accepted full sweep. Set Running when it accepts the sweep, and settle with its outcome and injected clock time. Treat any reported batch omission, refusal, malformed result or write issue as completed with issues if traversal finishes. Treat failed or interrupted traversal separately from completed. If the runtime is absent, report disabled; an enabled runtime with no accepted sweep reports not yet run.
- **Rejected:** Treat `completed` as every batch succeeded, derive the result from changed affiliation rows, or persist diagnostic history. Those approaches misreport failures or create private or durable data outside scope.
- **Reversal cost:** low.
- **Important:** yes, defines what Install health can claim.
- **Chosen by:** Ormy for the per-boot aggregate without identities or member changes; agent for ownership and mapping.

A first-known lookup, coalesced or stale slot cannot overwrite the sweep snapshot. Reuse the existing issue callback. Settle the snapshot when an accepted sweep exits, including an unexpected failure, without changing how the runner reports or propagates errors. Capture only state and times. For completed work with issues, say some characters were skipped; send no count, names, member changes or EVE reply bodies. The next run tries them again or starts over after a failed traversal. Do not promise when it starts: an hourly slot can coalesce with an active sweep (`openspec/specs/org-affiliation/spec.md:30,58-61`). A restart starts at disabled or not yet run. Do not read logs to reconstruct previous state. Keep scheduling, observation precedence and capability inputs unchanged.

### D8: Give local EVE controls one desktop page

- **Choice:** Move the existing local EVE controls to one Settings page shared by connected and standalone desktops. The registration action in character details goes straight to its registration field. Web and phone do not list this destination. Their direct visits explain that the controls need the desktop app. The old account bookmark still opens Account and characters when connected and the local page in standalone mode.
- **Rejected:** Put registration into the connected roster and use a separate placement in standalone mode. That duplicates the entry and mixes this computer's configuration with the account.
- **Reversal cost:** low.
- **Important:** yes, affects how pilots reach the existing desktop controls.
- **Chosen by:** Ormy on 2026-12-14.

A registration click from a connected character sheet closes that sheet and focuses the local registration field. Carry only the purpose of the visit, never a character ID. Show the return instruction on that visit and offer Account and characters after the save; do not start sign-in, a move or a permission request. Use the platform feature check, not width, to distinguish a desktop app from an unsupported platform. A locked keyring has its own message and no controls.

Use a typed desktop registration result instead of the general account notice. Validate before writing. Distinguish invalid text, a registration in use by a local character, and failure to confirm the new value in storage. Do not replace credentials still in use. Keep the typed text selected on failure. After a storage error, read the local store before claiming which ID is saved. Keep existing single-flight ownership of native actions. Offer Cancel for a pending browser approval only. An ongoing skills read disables competing controls but does not offer Cancel: cancellation acts on native approval, not on the skills read (`app/lib/esi_sso/logic/account.dart:974-984,1343-1353`, `app/lib/esi_sso/data/native_account.dart:923-927`).

### D9: Keep organisation record counts without listing organisation IDs

- **Choice:** Keep counts and changed fields, but omit corporation and alliance record key lists from the in-app report and explain that the records are counted but not listed. Keep the stored data and public response unchanged.
- **Rejected:** Try to translate each record key into a name. A removed record is not guaranteed to have a resolvable public name, and the report should not wait on EVE.
- **Reversal cost:** low.
- **Important:** yes, reconciles the no-ID rule with the existing report.
- **Chosen by:** Ormy on 2026-12-14.

The current page prints each record key as text (`app/lib/settings/ui/change_report_page.dart:224-262`), and the SDE catalogue includes `npcCorporations.jsonl` (`packages/kaname_static_data/lib/src/known_files.dart:103-107`). Classify by which record type the file keys identify, not their numeric shape or a coincidence between IDs. Do not treat other records' keys or changed field names as corporation IDs. Mark an omitted list in words instead of calling it empty, and never put its keys in semantics, tooltips or a collapsed list that can be opened. Keep existing cut-off handling for lists that are shown.

### Settings and Admin UI coverage

| Cases | Surface and behavior to verify |
|---|---|
| SET1–5 | Settings groups, confirmed interim group entry, failed access refresh, standalone and desktop-only visibility; drawer focus and dismissal |
| SET6–8 | Immediate device theme, failed persistence without reverting the choice, and only the active platform's shortcuts |
| SET9–14 | Connected, checking, degraded, unreachable, standalone and invalid-address views; no install details in the personal connection card |
| SET15–23 | Bundle in use versus offered, no announcement, no build, downloading, retry, refusal, unreadable new format, reconnection, and storage outcome |
| SET24 | About describes the running app and local bundle; Back from Licences restores its entry |
| SET25–29 | First and older own request pages, labels, loading, empty, busy, unavailable and retained rows after a pagination failure |
| SET30–38 | Desktop registration in both modes, sign-in and skills controls, pending work, typed save failure, registration handoff, locked keyring and unsupported platform |
| SET39 | Standalone phone's non-interactive label; no Sign in command |
| ADM1–6, ADM52 | Confirmed navigation, cold and same-viewer checks, selection changes during a check, unconfirmed access, denial and loss of rights with a confirmation open |
| ADM8–17 | Install health starts on entry. Recheck, prior and missing answers, dependency degradation, static-data attention and full affiliation sweep outcomes |
| ADM18–23 | Install builds, staged and held builds, empty and unavailable builds, four distinct causes of the restart-needed notice |
| ADM24–34 | Update and rollback confirmations, another operation, terminal and unconfirmed results, retries, and auto-update setting conflicts |
| ADM35–37, ADM51 | Report navigation and details focus, loading and unavailable, absent and empty reports, and omitted organisation keys |
| ADM38–40 | EVE released totals and EVE operation names, empty and unavailable releases |
| ADM41–46, ADM53 | Configured organisation forms, unknown names, no configuration, paginated reads and restarts, names loading and refresh failure |
| ADM47–50 | Rule precedence, applicable guest rules without a tree, coalition and the shared missing-name and refresh states |

Verify the representative pages at desktop width and 390 pixels in light and dark. Use the existing Ember controls and phone frame, with text as well as color for outcomes. Preserve the exact captions, focus transitions and announcements for each approved state. Do not make a shipped route, control or diagnostic just to fill a space.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | PR scope | Settings and Admin first, Corp second | One PR | medium | yes | user; Ormy named the second change |
| S2 | Search in the next PR | Three-letter admin suggestions, exact delegated search, registered only | EVE-wide, browseable or delegated suggestions | high | yes | user; Ormy set request and privacy bounds |
| S3 | Install configuration | Read-only tree and member-state rules; simple health summary | Editing, preview, purpose and history now | medium | yes | user; Ormy chose the health addition |
| S4 | Links and capability policy | Fixed alias mapping and existing grants | Per-viewer bundle destination or umbrella grant | medium | yes | Ormy |
| D1 | Admin navigation | Reuse the per-page predicate and stable branch | New grant or palette-only gate | medium | yes | Ormy, agent mechanism |
| D2 | Old addresses | Post-gate normalization; one page per destination | Old scroll screen or alias duplicates | low | yes | Ormy, agent mechanism |
| D3 | Live grants | One exact-viewer summary and foreground checks | Per-widget authority or stale confirmed actions | medium | yes | agent |
| D4 | Diagnostics | Existing owners and separate privacy for totals and own history | Duplicate probe or live EVE budget | low | yes | Ormy, agent mechanism |
| D5 | Static data | Move existing workflow and change its visibility signal | Widen polling or hide device recovery | medium | yes | Ormy, agent mechanism |
| D6 | Configuration reads | Typed projections of startup policy through existing gate | Second config store, raw IDs as input or member roster | medium | yes | user, agent mechanism |
| D7 | Affiliation status | One in-memory result for full sweep | History, rows or implied complete success | low | yes | Ormy, agent mechanism |
| D8 | Local EVE controls | One desktop-only page in both modes | Duplicate placements | low | yes | Ormy |
| D9 | Organisation keys in the report | Counts and field changes, no organisation key lists | Resolve names for each key | low | yes | Ormy |
| U1 | Native pending actions | Cancel for browser approval, not a read | Add read cancellation now | low | yes | Ormy |
| U2 | Rollback question | Wording follows build direction and auto-update | One neutral warning | low | yes | Ormy |
| U3 | Released totals note | Contributor threshold applies to private requests; empty result gives no reason | Omit the threshold explanation | low | yes | Ormy |
| U4 | Activation time | Show it only when the current snapshot provides evidence | Extend the server response | low | yes | Ormy |
| U5 | Affiliation retry wording | Next run, no deadline | Describe the normal hourly cadence beside the result | low | yes | Ormy |
| U6 | Install health when access cannot be confirmed during database failure | Close it and keep the public warning in Settings | Keep Database and Cache visible using an earlier confirmation | medium | yes | user |
| U7 | Admin recheck of the same viewer | Keep navigation labels only; clear rows and close actions | Remove all navigation during the check | low | yes | Ormy |
| U8 | Lost window focus | Keep a visible page and question; verify authority at action | Clear page and question whenever focus leaves | low | yes | Ormy |
| U9 | Busy access summary | One delayed read retry, then Check again; unchanged server limits | No automatic retry | low | yes | Ormy |
| U10 | Admin bookmark during sign-in | Name Admin, not the protected page | Name the exact destination | low | yes | Ormy |
| U11 | Standalone phone sign-in | Standalone label and no Sign in command | No chip at all | low | yes | Ormy |
| U12 | Missing public names | Pending or unavailable text and Refresh names | One automatic reread | low | yes | Ormy |
| U13 | General worker health | `worker-health` under Later, unplaced; report available static-data failures here | Add a general worker tile now | medium | yes | Owner accepted the deferral on 2026-12-14 |
| U14 | HTTP on this machine | Keep existing loopback exceptions and require HTTPS for remote access | Require HTTPS for loopback as well | medium | yes | Ormy |
| U15 | Build numbers in ADM28 | Say "A build was imported and waits for Update now." or "A build is held back after a rollback." The operation reply does not identify the affected build. A later status read may describe someone else's work. | Add the affected build number to the operation reply | low | yes | Ormy |
| U16 | Interim navigation label | Use "Groups and access" in Settings, search results, breadcrumbs, the page heading and the sign-in caption. Keep "Access management" as a search term. Keep `/settings/access` and the existing assignment controls. | Keep the old navigation label | low | yes | Label approved by the owner with the drawings on 2026-12-14 (item 438); spec correction confirmed by Ormy |
| U17 | Recover solo skills access | After Disable or a rejected grant, offer Allow and authorize solo skills instead of Read skills in solo mode. After a rejection, keep the existing reauthorization message and keep Disable available while the local opt-in remains. Leave the healthy state as drawn. | Always offer Allow, even with a usable grant | low | no | Ormy, confirming SET34 during pre-ship review |
| U18 | Extra pre-ship fix round | Announce a confirmed Auto-update save on the visit that sent it. Exclude rollback results from Install health's Last update failed badge; Static data already reports them. | Open the PR with both findings | low | no | Ormy, under the owner's standing preference to fix real findings before opening a PR |
| U19 | Empty-build instructions | Keep "Item names and the search stay empty until it has." in the empty-build notice. Append "Update now gets the newest build from EVE Online." only when the page offers Update now. | Describe Update now even when unavailable | low | no | Ormy, for the case not covered by the drawing |

## Assumptions

- **A1:** Signed-out aliases normalize without a second browser-history entry after sign-in. The current gate defers redirects, but the new normalization and phone search history need proof in a real browser. Depends on D2.

## Carried constraints

- **C1:** A route and its navigation offers share the same Admin page authority. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: Admin visibility follows each page's existing capability
- **C2:** Protected responses belong to the exact server, session, capability generation and visit. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: Installed organisation and member-state policy are read-only
- **C3:** Keep the Groups and access page, masked assignments and copy-only control working until `corp-groups-access`. Kind: deliberate gap. Destination: spec: specs/groups-and-capabilities/spec.md → Requirement: Connected Settings can show and change current access
- **C4:** Installed policy remains the startup configuration, and viewing it never needs another member's data. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: Installed organisation and member-state policy are read-only
- **C5:** Report and install-build presentation moves; its existing public wire contract and the device bundle do not become privileged. Kind: invariant. Destination: spec: specs/static-data-settings/spec.md → Requirement: Static-data controls follow the current admin session
- **C6:** EVE totals do not expose another account's receipts or invent a new release window. Kind: invariant. Destination: spec: specs/esi-call-log/spec.md → Requirement: The connected app reads the viewer's ESI call log
- **C7:** The affiliation health status reports only the latest accepted full sweep of this boot. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: The latest full affiliation sweep is reported for the current boot
- **C8:** Local EVE controls are one desktop-only destination; the registration handoff opens those controls, not the connected roster. Kind: invariant. Destination: spec: specs/app-settings/spec.md → Requirement: Local EVE controls have one desktop page
- **C9:** The app explains omitted organisation record keys, and the public report interface still carries the original keys. Kind: invariant. Destination: spec: specs/static-data-settings/spec.md → Requirement: The in-app report does not list organisation IDs
- **C10:** Database failure is not an exception to current authorization for Install health. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: Install health reports observed facts
- **C11:** An Admin label read never returns a reference redeemable through the roster. Kind: invariant. Destination: spec: specs/app-admin/spec.md → Requirement: Installed organisation and member-state policy are read-only
- **C12:** Install health must not present static-data failure evidence as general worker health. Kind: deliberate gap. Destination: spec: specs/app-admin/spec.md → Requirement: Install health reports observed facts

## Diagrams (FULL)

### T1. Navigation and independent readers

```mermaid
flowchart LR
  Viewer[Exact viewer] --> Summary[Access summary]
  Summary --> Routes[Page availability]
  Routes --> Frame[Rail, drawer, breadcrumbs and search]
  Routes --> Admin[Admin page and visit]
  Admin --> Checks[Existing reports]
  Admin --> Install[Protected policy and sweep reads]
  Personal[Personal Settings] --> Device[Bundle, connection and own history]
```

### T2. Protected page visibility

```mermaid
stateDiagram-v2
  [*] --> Checking
  Checking --> Allowed: required capability confirmed
  Checking --> Denied: current viewer lacks grant
  Checking --> Unavailable: cannot confirm
  Allowed --> Rechecking: same viewer needs new evidence
  Rechecking --> Allowed: confirmed, start a fresh read
  Rechecking --> Denied: denied, discard previous labels
  Rechecking --> Unavailable: cannot confirm, discard previous labels
  Rechecking --> Checking: viewer replaced, discard previous labels
  Allowed --> Inactive: leave page or hide app, not window blur
  Allowed --> Denied: current server denies
  Denied --> Checking: new authorized visit or retry
  Unavailable --> Checking: retry
  Inactive --> Rechecking: same eligible viewer returns
```

### T3. An old answer cannot reopen the view

```mermaid
sequenceDiagram
  participant P as Admin page
  participant A as Access and visit owner
  participant S as Server
  P->>A: Start read for confirmed visit A
  A->>S: Exact credential and scoped request
  P->>A: New visit, viewer or grant generation B
  A-->>P: Clear protected state from A
  S-->>A: Admitted reply for A
  A-->>P: No result from A
```

### T4. Installed policy projection

```mermaid
flowchart LR
  Request[Bounded HTTP Access RPC] --> Gate[Exact session and access.admin]
  Gate --> Page[Bounded configured policy page]
  Boot[Parsed startup policy] --> Page
  Boot --> State[Existing member-state derivation]
  Page --> Labels[Shared public label cache]
  Labels --> ESI[Existing scheduled EVE reads]
  Page --> DTO[Typed Admin reply]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Route, aliases and current area | Shell router | App run | Gate resolves alias only after sign-in; persistent branch indices | Current browser/app route |
| Foreground visit | App route and lifecycle binding | One page visit | Canonical path, foreground or gate changes | Current route and app lifecycle |
| Exact-session navigation grants | `ConnectedAccess` | Current secure connected binding | On recheck retain only labels for that binding; discard on refusal, server or session change, or suspended read | Server capability admission |
| Policy, report and totals results | Their page readers in `logic/` | Current authorized visit | Invalidate on visit, target, credential, access generation or newer request | Applicable server answer |
| Own EVE history | Existing own call-log reader | Exact account binding and membership epoch | Existing privacy and account-change checks, not Admin grant | Scoped server receipts |
| Connection report and check time | Existing server status notifier | Current server target | Next settled check or server change | Public report and local receipt time |
| Device build, download and local theme | Existing respective notifiers | Existing device lifetimes | Existing bundle and local theme rules | Device store |
| Static-data poll and submitted job | Existing status and admin notifiers | Current target and original mutation context | Authorized foreground signal gates polling; settle existing job without replay | Public operation and revision evidence |
| Declared tree, parsed rules and policy continuation scope | Existing boot configuration, read-only projection | Server boot | Restart replaces it; old continuations cannot append | Parsed deployment config |
| Public names | Shared `OrganisationLabels` | Existing cache lifetime | Existing expiry and cooldown | Public EVE replies |
| Affiliation run state | `AffiliationRuntime` | Server boot | Only accepted full sweep updates it | Runtime result and injected clock |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Access summary | Unavailable, denied or stale | Show no protected data and check current access on a valid trigger | Read only | Pilot on direct Admin page or access page |
| Gated branch | Last usable page disappears, or current page grant is lost | Keep actual address and remove stale controls; return to Settings or regain access | Navigation only | Pilot, including through focus and spoken status |
| Public health | Pending, dependency down or no answer | Check again with single-flight; do not guess other check results | Read only | Pilot and authorized Admin |
| Policy read | Invalid cursor, restart, server or permission change | Start from the first page after current authority is confirmed; do not combine runs | Read only | Admin |
| EVE public labels | Missing, refused, busy or malformed | Show unknown name or initials; a later authorized read may see a name | Read only, scheduler bounded | Admin |
| Affiliation | Disabled, no run, partial or failed | Report the matching state; normal scheduled sweep, no UI retry of the job | Status read only | Admin |
| Static data | Old or lost reply, busy, revision conflict | Existing typed refusals and operation reconciliation; no replay under another viewer | Existing same-ID rules | Admin |
| EVE requests | Empty, busy, refused or lost view | Keep own, totals and access states distinct | Read only | Relevant viewer |

## Resource Bounds (FULL)

| Work | Bound | When full or expired | 10x / 100x |
|---|---|---|---|
| Access RPCs | Existing four in-flight requests, 8 KiB bodies, body deadline and database statement/lock limits | Existing typed busy or bad request; no additional queue | Shared by both new methods and existing access operations |
| Client access refresh | One check in flight and one pending latest check per binding. At most one delayed retry per logical check | On busy after the retry, stop and offer Check again; no retry on mutation | With 10 or 100 simultaneous opens, at most four requests enter Access ingress at once. The rest get busy without reaching auth or database reads. Each binding produces at most two attempts for that open; delay spreads retries but cannot guarantee a slot. Shared contention can still temporarily refuse a group operation; preserve its current refusal and reconciliation behavior. |
| Install projection | At most 50 tree subjects or rule rows per response; read deterministic slices of the immutable data, not a full response then trim | Return a continuation scoped to the policy kind and current boot; invalid or stale input has no rows. A client replaces the run rather than appending across restarts. | Response and label work remain bounded. Startup data retains only the parsed configuration, not a new account-sized cache. |
| Label cache and scheduler | Existing cache, 128 pending subjects and four concurrent lookups (`server/kaname_server/lib/src/esi/organisation_labels.dart:65-84,131-135,158-168`) | Show pending or no usable name; no read waits on EVE and no extra collector is created | A manual Refresh names checks only the existing pending slices, one request at a time, at most 50 subjects per request. It stops on failure, boot change or invalidated visit. |
| Health | One public dependency check for current target; one read each for supported Admin tiles per explicit check | Existing public check deadline; a tile failure is not global success or an automatic retry | No independent polling on Health |
| Static data | Existing single-flight client polling and report deadlines; public wire bounds unchanged | Follow the existing busy, stopped polling and retry rules | No extra status poller for Health or report |
| Affiliation status | One state with start and end times per boot | The next accepted full sweep replaces it | Constant memory; no per-character aggregation step |

## Flow & State Gaps (FULL)

- **Signed out or no confirmed authority:** Keep the original direct address through the sign-in gate. Once signed in, normalize aliases and guard the destination. Do not fetch a protected page while its grant is unconfirmed. A valid restoration opens the page in place without redirecting it to a different section first.
- **Access changes mid-read:** Exercise switch of server, same-account replacement, signed-out or revoked session, removal of only the relevant capability, foreground loss, page and alias transitions, and two reads that settle out of order. An unrelated grant cannot validate an obsolete action. A change of tab, route or drawer does not give a new viewer a previous viewer's result.
- **Static-data actions:** Bind rollback's modal confirmation to the original page/target/revision and viewer. On unknown result, retain only the original operation and its existing reconciliation rules. A credential replacement cannot turn the old press into a new mutation. Going to the report while work runs stops new polling until authorized return, and leaves server work running.
- **Install restarts:** An incomplete policy continuation does not append another boot's rules. A report, bundle, receipt and sweep are independently observed, so one unavailable check cannot be reported as healthy because another succeeded. A missing label cannot change a rule's effect.
- **Mixed versions:** Old app on new server keeps its current endpoints. A new app on an old server can still open personal pages, use the public bundle, and use existing static-data and EVE features if access confirms. Missing new Admin reads show unavailable, not unconfigured. An old server that cannot confirm access does not open Admin.
- **Interim group access:** The session and exact group still scope assignments and their masked controls. No Corp page, search endpoint, ID removal or change to group mutations. Avoid an access refresh caused by changing a query or fragment within the same access visit.

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why | Evidence that would change the call |
|---|---|---|---|
| Common per-page gate and exact async visit | Yes | A route, cached branch or late result can bypass a hidden menu otherwise | No alternative that preserves direct address and exact checks |
| Canonical alias normalization after sign-in | Yes | Old links have been published and holding the old screen would duplicate controls | Old links can be retired only with a migration policy |
| Dedicated access poll, capability bus or new grant | No | The server already checks admissions. No existing delivery grant invalidation topic is needed here | A later requirement for push revocation across open tabs |
| One delayed summary retry | Yes | The four ingress slots can be busy on app startup; the summary is a non-mutating read | A dedicated admission path that makes ordinary frame checks independent of group writes |
| Shared policy label resolver without new token redemption | Yes | A second EVE scheduler or a roster token for Admin broadens access and work unnecessarily | A need to show all labels before returning, not part of this change |
| Persistent affiliation history or change preview | No | Neither is needed to show the current boot's last full run | Owner places a future change and specifies retention or preview policy |
| New health schema or EVE health/budget probe | No | Existing facts suffice for the approved landing; new probes would imply other operational guarantees | An approved live-health contract with actual telemetry |

## Risks / Trade-offs

- Initial Admin access can be unknown while the exact-session check is pending. Keep the address and permit recovery; do not show prior privileged data during that interval.
- Policy pages may lack a label while the lookup runs. Refresh names checks for it without changing installed rules or using an ID as a name.
- Aliases touch signed-out return and phone history. Test the real browser in addition to widget route assertions, including Back/Forward, repeat focus and a superseded palette choice.
- Moving controllers can accidentally break temporary group management or the desktop registration handoff. Test these through their real entry points; leave the Devices loader unchanged.

## ADRs

- **In force:** 0003 (vertical modules), 0004 and 0013 (static data and device bundle), 0005 and 0007 (image boundary and scheduler), 0006 (privacy), 0009 (job ownership), 0010 (app state), 0021 (member state), 0022 (capabilities and public static-data reads), 0023 (named web session) and 0024 (connected account authority).
- **Deferred from ADR 0009 and `openspec/architecture.md`:** `worker-health`, under Later and unplaced, covers general worker crash and restart visibility. This PR shows worker-stuck notices and the static-data job outcomes already available. It does not add a worker status feed or broader server-footprint metrics. The owner must accept this deferral with the design approval; it does not supersede the ADR. The EVE requests tile links to released totals.
- **To record during apply:** none. The assignment-search exception belongs to `corp-groups-access` and is not authorized by this design.
