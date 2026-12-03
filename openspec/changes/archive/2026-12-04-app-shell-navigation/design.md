# Design

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components (new component, or 3+ with directed relationships) | Yes | New area registry, problems list, palette entries and character chip, each read by the frame, the router and the search panel. |
| T2 State (persistent state, caches, 3+ state machine) | Yes | Nothing is stored: visible areas, problems and matches are worked out from live provider state. But D12 extends the narrow search's history state machine (`app/lib/shell/ui/top_bar.dart:527-583`): a recording wait gains a pending page target. Covered in State & Ownership and Flow & State Gaps. |
| T3 Concurrency (background work, workers/isolates, async, retries) | No | No new background work, and no deferred command: D12 runs every command at once and treats a navigating command as a page choice. Server checks and game-data downloads keep their existing owners (`app/lib/server/logic/server_status.dart:119-133`). Sign-out and theme saves are the existing async calls (`app/lib/esi_sso/logic/account.dart:421-431`, `app/lib/settings/logic/theme_choice_notifier.dart:43-51`). |
| T4 Boundaries (data format, migration, shared interface, IPC, external) | Yes | The module declaration (areas, pages, palette commands, problem sources) is the interface every later module plugs into. Settings section addresses (`/settings#server`) become shareable URLs. |
| T5 Volume (grows without a fixed bound) | No | Areas, pages, commands and problem sources are compiled-in lists of tens. Every match is listed; with tens of entries the list stays short (Resource Bounds). |
| T6 Risk (security, money, data loss, unrecoverable user data) | No | Sign out, from the chip or the search, goes through one shell action bound to the session it was offered for, which then calls the existing sign-out unchanged (`app/lib/esi_sso/logic/account.dart:421-431`); a stale offer for a replaced session does nothing (D16). Capabilities only hide UI; the server rechecks every action (groups-and-capabilities spec). |

TIER: FULL

## Context

- The frame today: `AppFrame` lays out the top bar, a rail (or a bottom bar at ≤760px), the sidebar, the main column, the inspector and the status bar (`app/lib/shell/ui/app_frame.dart:136-231`). The main column is one keyed subtree that survives breakpoint changes (`app/lib/shell/ui/app_frame.dart:61`, `app/lib/shell/ui/app_frame.dart:176-180`).
- Destinations come from `SlotRegistry`: module slots plus Settings, with duplicate ids and paths refused (`app/lib/shell/logic/slot_registry.dart:55-73`). The M0 registry holds the empty Home, Personal and Organisation slots (`app/lib/shell/logic/slot_registry.dart:76-108`). Router branch `i` is destination `i` (`app/lib/shell/logic/slot_registry.dart:116-119`).
- The router is one `StatefulShellRoute.indexedStack` (`app/lib/shell/logic/router.dart:57`). `/` redirects to the first destination and unknown paths to `/not-found` (`app/lib/shell/logic/router.dart:51-55`). Settings' sub-pages are hard-wired to the Settings slot (`app/lib/shell/logic/router.dart:72-89`).
- The rail is `EmberSize.rail` wide (`app/lib/shell/ui/rail.dart:54`), and that token is 52 (`app_packages/kaname_ember_ui/lib/src/generated/ember_tokens.dart:516-517`), generated from `brand/tokens.json`. Rail items are icon-only: the rail does not ask for labels (`app/lib/shell/ui/rail.dart:36-42`), so an item draws only its icon (`app/lib/shell/ui/nav_item.dart:58-72`) with a tooltip (`app/lib/shell/ui/nav_item.dart:103-114`).
- The top bar shows the app name (`app/lib/shell/ui/top_bar.dart:483-489`), quick search (inline at the wide breakpoint, `app/lib/shell/ui/app_frame.dart:153`; a full-width search below it) and the inspector toggle (`app/lib/shell/ui/top_bar.dart:474-523`). The full-width search owns a browser-history marker and its state machine (`app/lib/shell/ui/top_bar.dart:73-90`, `app/lib/shell/ui/top_bar.dart:527-583`). Removing the marker in place uses `Router.neglect` (`app/lib/shell/ui/top_bar.dart:383-387`).
- Quick search results are display-only: a result row reacts only to a hovering pointer and has no tap or activate action (`app/lib/static_data/ui/quick_search_panel.dart:398-486`), and the field's keys move the highlight and close on Escape (`app/lib/static_data/ui/quick_search_field.dart:95-122`).
- The status bar holds one trailing slot (`app/lib/shell/ui/status_bar.dart:27-30`), filled with the server indicator (`app/lib/app.dart:38-42`).
- Problem facts the app already has: `ServerStatus` is `NotConfigured`, `InvalidAddress`, `Checking`, `Connected` or `Unreachable` (`app/lib/server/logic/server_status.dart:20-55`); a degraded server is `Connected` with Postgres or Redis not up (`app/lib/server/ui/server_indicator.dart:27-31`). The game data is `NoBundle` with a reason such as `BundleRefusedReason` or `AppUpdateNeededReason`, or `BundleReady` with an `AppUpdateNeeded` notice (`app/lib/static_data/logic/static_data_state.dart:36`, `app/lib/static_data/logic/static_data_state.dart:64`, `app/lib/static_data/logic/static_data_state.dart:145-166`). Both states also carry the last download, which can be a failure whose cause is `refused` (`app/lib/static_data/logic/static_data_state.dart:12-29` declares the field on the sealed base both states extend; `app/lib/static_data/logic/static_data_state.dart:292` makes `DownloadResult` a `LastDownload`; `app/lib/static_data/logic/static_data_state.dart:325-334` is `DownloadFailed` with its `DownloadFailure` reason, declared at `app/lib/static_data/logic/static_data_state.dart:242`). `BundleReady`'s notice is its `notice` field (`app/lib/static_data/logic/static_data_state.dart:92`). A refused attempt is that last-download record; having no usable bundle is `NoBundle`.
- The signed-in session exposes the character's name (`app/lib/esi_sso/data/account_types.dart:13-17`) through `connectedAccountSessionProvider` (`app/lib/esi_sso/logic/account.dart:117-119`).
- Capabilities: `connectedAccessProvider` becomes `AccessReady` only when a read through `refresh()` succeeds (`app/lib/access_control/logic/connected_access.dart:124-159`), and only that state allows a capability (`app/lib/access_control/logic/connected_access.dart:46-50`). It reads only while `/settings` or access management is in the foreground (`app/lib/static_data/logic/server_static_data_status_notifier.dart:259-265`) and drops to `AccessLoading` when that ends (`app/lib/access_control/logic/connected_access.dart:110-113`). Access management shows when the summary says `managesGroups` (`app/lib/access_control/ui/access_settings_section.dart:56-61`).
- Settings is one `SingleChildScrollView` (`app/lib/settings/ui/settings_screen.dart:30-44`) holding a column of sections (`app/lib/settings/ui/settings_screen.dart:54-64`), with keys for the Appearance, Server, Static data and About sections only (`app/lib/settings/ui/settings_keys.dart:8-17`); the account section gets one in this change.
- ADR 0010 (`docs/adr/0010-flutter-app-state.md`) puts providers only in `logic/`, keeps Riverpod out of `data/`, and uses sealed states in a `Notifier`; this design follows it.
- Signed-out use stays as it is until `one-step-sign-in`: the frame and Settings open signed out, and sign-in starts from the account section (proposal S2).

## Decisions

S1–S4 are in proposal.md.

### D1: Areas are built-in or declared by a module

- **Choice:** The shell holds ten built-in areas in code (Today, Pilot, Market, Fittings, Fleet, Space, Industry, Corp; Admin and Settings at the foot), each with an id, a label, an icon, a rail position and an optional capability. A module can register into a built-in area or declare an area of its own with a label, an icon and an optional capability. The rail is built from both. An area shows only when a module is registered into it and the person may use it.
- **Rejected:** a fixed catalogue only, where every new area needs a shell edit; today's flat slot list, where each module adds its own rail item, because rail order and names would drift as modules arrive.
- **Reversal cost:** medium
- **Important:** yes (binds future changes; changes what users see)
- **Chosen by:** user (item 299: modules can define a "Parent Section" with icons; default areas stay hard-coded)

### D2: Rail width

- **Choice:** 68px, an icon above a one-line label in the 11.5px label style. The kit's `rail` token stays 52, the reference kit's value; the shell uses its own 68px constant, and DESIGN.md's "What Kaname changes" records the difference.
- **Rejected:** 64px, which truncates the longest labels.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A)

### D3: Where the frame reads capabilities

- **Choice:** The area and page rules take capabilities from `connectedAccessProvider` and treat anything other than `AccessReady` as no capabilities (fail closed). Making the read stay loaded outside Settings is left to `settings-admin-split`, which ships the first gated area.
- **Rejected:** changing the access read now to load at sign-in and stay loaded everywhere, which reopens access code that took several review rounds for an area that does not exist yet.
- **Reversal cost:** low
- **Important:** yes (binds future changes)
- **Chosen by:** user (item 299, option A)

### D4: Phone bottom bar overflow

- **Choice:** Up to five items: all visible areas when there are five or fewer, otherwise the first four and More, which opens a sheet listing the rest, Settings included. The chip stays in the top bar.
- **Rejected:** a bar that scrolls sideways.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A)

### D5: Top bar layout

- **Choice:** Above 760px (medium and wide windows): breadcrumbs at the left, the inline search and command field (360px wide, narrowing to 240px when the bar is short of room), the inspector toggle, then the chip. At or below 760px: the drawer toggle, the current page's name, the search button, the inspector toggle (kept as today, `app/lib/shell/ui/top_bar.dart:514-522`, the only way to open the inspector on a phone) and the chip. The app name leaves the bar; the window title keeps it.
- **Rejected:** keeping the app name before the breadcrumbs; dropping the inspector toggle on phones.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A; inspector toggle on phones: "Yes, between search and chip")

### D6: Problems in the status bar

- **Choice:** No problems: nothing at the left. Problems: a warning dot and "N problem(s)" at the left; pressing opens a menu with one sentence per problem; choosing one opens its fix. The server indicator stays at the right.
- **Rejected:** the count alone, with the first problem's fix on press.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A)

### D7: What the palette offers

- **Choice:** Pages: every visible area's pages. Commands: Use dark theme, Use light theme, Follow the system theme, Sign in or Sign out, Check the server again. Matching by word prefixes in any order, case-insensitive.
- **Rejected:** pages only.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A)

### D8: Keyboard shortcuts

- **Choice:** Ctrl K (Cmd K on macOS) opens the search from anywhere in the frame; Escape closes it. No number-key area jumps yet.
- **Rejected:** Alt+1 to Alt+9 area jumps now, with one area to jump to.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299, option A)

### D9: The module declaration

- **Choice:** A module is one compiled-in `ShellModule`: an id, its area (a built-in area id, or a `DeclaredArea` with id, label, icon and optional capability), its pages and its palette commands. A page has a path, a label, a builder and an optional visibility rule. Declared areas sort after the built-in task areas and before the foot, in module registration order. `AreaRegistry` refuses to build, with a `StateError` naming the clash, when module ids, page ids or paths repeat, when a declared area reuses a built-in or declared id, or when a module names an unknown area. Shell-owned addresses (`/` and `/not-found`, plus `/not-found`'s sub-paths) are reserved: a module page claiming one is refused the same way, naming the path. Command ids are unique across every module and the shell's own commands, and a repeated command id is refused at startup with the id and both owners named; the search highlights and activates a command by that id. The landing-page rule is checked on an area's combined registrations, after every module is registered, so it does not depend on registration order: every area that has at least one module registered into it (the declaring module included) must end up with at least one page, its landing page being the first page in registration order. A module may itself bring no pages (only commands), whether it declares the area or registers into one, as long as some module registered into that area brings a page. An area left with no page is refused at startup with an error naming the area.
- **Rejected:** a numeric position on declared areas, which invites ordering fights between modules.
- **Reversal cost:** medium
- **Important:** yes (binds future changes)
- **Chosen by:** user (item 299: "After built-in areas, in registration order")

### D10: Settings sections have addresses

- **Choice:** A problem or the chip opens `/settings#server`, `/settings#account` or `/settings#game-data`. Settings scrolls the section into view and moves focus to its heading when it opens on such an address, when the fragment changes, and when a control leads to the same section again (each such navigation carries a fresh request, so a repeat is not a no-op). An unknown fragment opens Settings at the top. Specified under "Settings sections have their own addresses".
- **Rejected:** passing the section through app state without changing the address, which cannot be shared or restored by Back.
- **Reversal cost:** low
- **Important:** yes (changes what users see: addresses)
- **Chosen by:** user (item 299: "Yes, /settings#section")

### D11: Problems are worked out from live state

- **Choice:** Each problem source is a `Provider<List<ShellProblem>>` in its own feature's `logic/` folder. The shell combines a compiled-in list of sources. A `ShellProblem` has a stable id, a one-sentence message and the location of its fix. Nothing is stored, so a fixed problem leaves on the next state change.
- **Rejected:** one shared mutable list that features add to and remove from, where a missed removal leaves a stale problem.
- **Reversal cost:** low
- **Important:** yes (binds future changes)
- **Chosen by:** user (item 299: "Sources report live problems")

### D12: Pages and commands join the existing search panel

- **Choice:** The search field keeps its text and history handling. A pure matcher turns the field's text into Pages and Commands groups at once (no debounce), shown in the same panel above the game-data result, whose debounce stays (`app/lib/static_data/logic/quick_search.dart:13-15`). One highlight runs through all groups. Enter or a tap on a page or command acts; game-data rows stay display-only. On wide windows a page opens with `go`. In the full-width search a page replaces the search's history entry with `Router.neglect` + `go`, so Back from the page returns to where the search was opened, not to the open search. The history transaction:
  - **Commit point.** A page choice is committed only while the search is open on a settled marked entry (`_Settled`). If the browser has not recorded the entry yet (`_Recording`), the choice is held on that wait state as its pending target, together with the full marked location it was made on (path, query and fragment), and replaces the entry when recording finishes, but only if the current location is still exactly that location.
  - **Re-checked at commit.** A held choice is re-checked when it commits: a page must still be listed (its area visible, its `visibleWhen` true), and Sign in only commits while nobody is signed in. A choice that no longer applies is dropped and the search stays open on the same results.
  - **Choosing where you already are.** When the chosen page's location equals the unmarked location under the search (for example Sign in over `/settings#account`), nothing is pushed or replaced: the search closes the usual way and, for a Settings section, a fresh section request scrolls to it and focuses its heading, so history never holds the same address twice in a row.
  - **Cancel.** Escape, browser Back, a resize out of the narrow layout, any app navigation that moves the location away from the held marked location (a rail tap, a link, a redirect), or a second choice before the first commits replaces or drops the pending target: only the latest choice can commit, and none commits once the search is closing (`leaving` is true). A late recording callback with no pending target does what it does today.
  - **Commands never wait on history.** A command that does not navigate (theme, Check the server again, Sign out) runs at the moment it is chosen, against the state it was listed for, then the search closes the usual way; it changes no history entry, so nothing is deferred and no later browser report can redirect it. A command that navigates (Sign in, which opens `/settings#account`) is a page choice: it commits, waits and cancels exactly as a page does, so it replaces the search's entry and Back returns to the page the search was opened on.
  - **What a browser report does to a pending target.** Any browser report (Back, Forward or the answer to the bar's own step back) ends the wait, as `_browserReported` does today (`app/lib/shell/ui/top_bar.dart:239-250`), and drops the pending target with it: the location the browser now reports decides, and the choice is gone. The pending target belongs to the one `_Recording` it was set on; a stale recording callback, recognised by its id, cannot commit it.
  - **The highlight follows the item, not its position.** With rows that act, the field keeps the highlighted row's identity, not an index. A page's identity is its id. A command's identity is its id together with its target: each listed command carries an opaque target key for what it would act on (Sign out: the session it was offered for; theme commands: the theme they set; Check the server again: the server address), never shown in the UI. If a highlighted command stays listed but its target changes (for example a new sign-in replaces the session without signing out first), the highlight is dropped as if the item had left. When run, a command acts only on the target it was listed with: Sign out signs out that session and does nothing if it is no longer the current one. Game-data rows never act, so their highlight keeps its position, as today: when shorter results replace the list it shows on the last row. The more-matches notice after a truncated game-data list stays the last keyboard stop, as today (`app/lib/static_data/ui/quick_search_field.dart:85-92`): it scrolls into view and has no action. When results change under a highlighted page or command, the highlight stays on that item if it is still listed; if it is gone, nothing is highlighted and Enter does nothing until the person moves the highlight again, so a row that slides into its place (Sign out replacing Sign in) is never activated by a stale Enter. Game-data rows keep their current behaviour.
  - **Wide windows** have no marked entry: a page opens with `go` and a command runs at once.
  - **Focus.** A committed page choice moves focus to the new page (for a Settings section, to its heading, per D10); the search's usual return of focus to the search button (`app/lib/shell/ui/top_bar.dart:389-393`) applies only when the search closes without a page choice (Escape, the close button, Back, or a non-navigating command).
- **Rejected:** a second panel or overlay for pages and commands, which would make two lists compete for the same keys.
- **Reversal cost:** medium
- **Important:** no
- **Chosen by:** agent

### D13: One branch per registered area; a hidden area shows not-found in place

- **Choice:** The router keeps one `StatefulShellRoute.indexedStack` with one branch per registered area (visible or not) plus the not-found branch, so branch indices do not move when capabilities change. A hidden area's addresses are not redirected: the address stays as typed and the area's page builder shows the not-found state in place, watching `visibleAreasProvider`, so the same address shows the area once access confirms and turns into the not-found state without moving when access is lost. `/` still redirects to the first visible area's first page. Pages inside a visible area that depend on access (access management) keep checking it themselves, as they do today (`app/lib/access_control/ui/access_management_page.dart:75-103`); a page's `visibleWhen` only decides whether it is listed. Rail, bottom bar and breadcrumbs map visible areas to their branch index; on a hidden area's address no area is selected.
- **Rejected:** redirecting a hidden area's addresses to `/not-found`, which loses a saved link while capabilities are still loading; rebuilding the router when the visible set changes, which would drop every branch's state (DESIGN.md, the Centre Holds rule).
- **Reversal cost:** low
- **Important:** yes (changes what users see: addresses)
- **Chosen by:** user (item 299: "Keep the address, show not-found in place")

### D16: Sign out is bound to the session it was offered for

- **Choice:** One shell action, `signOutSession(session)`, is the only way the frame signs out: the chip's menu item and the search's Sign out command both call it with the exact session object they were shown for. It compares that object with the current `connectedAccountSessionProvider` value by identity (`identical`), never by character or account id, and when they are the same calls the existing `signOut()` synchronously in the same turn, with no `await` between the check and the call; `signOut()` itself takes the current session and clears local state before its first `await` (`app/lib/esi_sso/logic/account.dart:421-431`), so no other session can become current in between. Otherwise it does nothing. The chip's menu closes when its session changes, and the search drops a retargeted highlight (D12).
- **Rejected:** guarding each surface separately, which let the chip keep a gap the search had closed.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent (design review finding, under the owner's standing OK for fix rounds)

### D15: Proving section links in a real browser

- **Choice:** The URL strategy is built by one small function that `main.dart` installs, which takes the strategy's constructor as a parameter; a VM unit test passes a recording constructor and checks the function asks for `includeHash` true. (Outside the web, Flutter's `PathUrlStrategy` is a stub without the flag, so the web-only `getPath` is covered by the manual check.) During apply, one manual check in a real browser (cold load of `/settings#server`, reload, Back and Forward between `/settings#server` and `/settings#account`, and at phone width Sign in chosen from the search over `/settings#server` followed by Back and Forward, recording the address, the scroll position, the focused heading and that the search does not reopen) is recorded as evidence in tasks.md. App-level history behaviour stays in widget tests with `FakeBrowserHistory`.
- **Rejected:** a new Chrome test job in CI, which adds CI scope and slows every PR for one setting.
- **Reversal cost:** low
- **Important:** yes (binds how this behaviour is verified)
- **Chosen by:** user (item 299: "Unit test plus one manual browser check")

### D14: The chip while the phone search is open

- **Choice:** The full-width search keeps taking the whole top bar, as it does today: the bar is built as either the full-width search or the normal bar, never both (`app/lib/shell/ui/top_bar.dart:401`, `app/lib/shell/ui/top_bar.dart:419-421`): the chip is hidden while it is open and comes back the moment it closes.
- **Rejected:** keeping the chip at the end of the bar during the search, which leaves the field about 100px narrower on a 390px phone.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299: "Hide it while searching")

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Areas when this lands | Only Settings; placeholders removed; `/` opens Settings | Always-shown Today; Corp pulled forward | low | yes | user |
| S2 | Chip before one-step sign-in | Initials and name; "Sign in" opens Settings' account section | Hidden when signed out; portraits now | low | yes | user |
| S3 | Problem sources | Server and game-data problems now | List and count with no sources | low | yes | user |
| S4 | Palette and search | One field; Pages and Commands above game data; Ctrl K | Separate palette; new palette replacing both | medium | yes | user |
| D1 | Area model | Built-in areas plus module-declared areas | Fixed catalogue only; flat slots | medium | yes | user |
| D2 | Rail width | 68px with labels | 64px | low | yes | user |
| D3 | Capability source | Existing access read, fail closed; loading outside Settings in change 4 | Load everywhere now | low | yes | user |
| D4 | Phone bar overflow | Four areas and More | Sideways scroll | low | yes | user |
| D5 | Top bar layout | Breadcrumbs, field, inspector toggle, chip; on phones page name, search button, inspector toggle, chip | Keep app name; no inspector toggle on phones | low | yes | user |
| D6 | Problems display | Dot and count; menu of problems | Count with first fix | low | yes | user |
| D7 | Palette contents | Pages and theme, sign-in and server commands | Pages only | low | yes | user |
| D8 | Shortcuts | Ctrl/Cmd K only | Area number keys | low | yes | user |
| D9 | Module declaration | `ShellModule` with area, pages, commands; declared areas after built-ins in registration order; clashes refused at startup | Numeric area positions | medium | yes | user |
| D10 | Section addresses | `/settings#section`, scrolled and focused | Internal state only | low | yes | user |
| D11 | Problem sources | Live providers combined by the shell | Shared mutable list | low | yes | user |
| D12 | Palette in the search panel | One panel, one highlight; neglect-replace on narrow | Second panel | medium | no | agent |
| D16 | Sign out bound to its session | One shell action used by chip and search; stale offers do nothing | Per-surface guards | low | no | agent |
| D15 | Browser proof of section links | Unit test of the URL strategy plus one recorded manual browser check | Chrome CI job | low | yes | user |
| D14 | Chip during phone search | Hidden while the search is open; back on close | Chip kept beside the field | low | yes | user |
| D13 | Router branches | One branch per registered area; hidden area shows not-found in place, address kept | Redirect to /not-found; rebuild router on change | low | yes | user |

## Assumptions

- **A1:** `Scrollable.ensureVisible` on a section inside Settings' `SingleChildScrollView` scrolls it into view on all six targets. Not checked because it is framework behaviour to be shown by the D10 widget test. Depends on it: D10 and its widget test (Test map).
- **A2:** go_router keeps a location's `#fragment` in `GoRouterState.uri` through redirects and branch switches. Not checked because it is covered by the router test task. Depends on it: D10.
- **A3:** On the web, the fragment reaches the router only if the URL strategy keeps it: `usePathUrlStrategy()` (`app/lib/main.dart:32`) installs `PathUrlStrategy` with `includeHash` false, whose `getPath()` then drops `#...` Checked by the author in the pinned Flutter 3.50.1 SDK (`mise.toml` pins it), file `packages/flutter_web_plugins/lib/src/navigation/url_strategy.dart`: the constructor `PathUrlStrategy([super.platformLocation, this.includeHash = false])` at line 47 and `getPath()` at lines 67-74, which appends `hash` only when `includeHash` is true. That file is outside the repository, so it is recorded here as a checked assumption, not a repository citation; the D15 manual browser check confirms the effect. D10 therefore sets `PathUrlStrategy` with `includeHash` true in `main.dart`. Depends on it: D10.

## Carried constraints

- **C1:** An area is shown only with a registered module and, for a gated area, a confirmed capability; the test that fails on an area without a module must stay. Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: Areas show only once a module ships and the person may use them
- **C2:** Declared areas sort after the built-in task areas, before the foot, in registration order; positions are not configurable. Kind: rejected alternative. Destination: doc comment: app/lib/shell/logic/area_registry.dart AreaRegistry
- **C3:** Router branch indices follow registered areas, never visible ones; visibility is applied in place by each area's page builder, never by redirect, so branches keep their state and saved links survive a capability read; branches still build lazily (no `preload`, as `app/lib/shell/logic/router.dart:39-40` records today), so a registered but unopened area mounts nothing. Kind: invariant. Destination: doc comment: app/lib/shell/logic/router.dart buildRouter
- **C4:** Capabilities outside Settings are unconfirmed until `settings-admin-split` keeps the access read loaded; gated areas fail closed until then, so a gated area's address outside Settings shows not-found even for a person who holds the capability, and recovery in place arrives with that change. Kind: deliberate gap. Destination: doc comment: app/lib/shell/logic/area_visibility.dart visibleAreasProvider
- **C5:** Problems are derived, never stored; a source reports its current problems and the shell only combines them. Kind: invariant. Destination: doc comment: app/lib/shell/logic/problems.dart shellProblemsProvider
- **C6:** In the full-width search, choosing a page (Sign in included) replaces the search's history entry instead of pushing, except when the page is the location under the search, where the search closes the usual way and the section is focused again with no new entry; commits only on the exact marked location it was made on and only if it still applies, and is dropped when the search closes or any navigation intervenes; a non-navigating command runs at once, then the search closes. Kind: invariant. Destination: doc comment: app/lib/shell/ui/top_bar.dart ShellTopBar
- **C13:** A page's `visibleWhen` only filters the search's Pages group; it never redirects or blocks a route, and the top bar names the current page by its own label whether or not it is listed. A page that needs a capability checks it in place, as access management does. Kind: invariant. Destination: doc comment: app/lib/shell/logic/area_registry.dart ShellPage
- **C14:** On phones the top bar keeps the inspector toggle between the search button and the chip (owner, D5). Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: The top bar names where the person is
- **C15:** The chip is hidden only while the phone's full-width search is open, and returns when it closes (owner, D14). Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: The character chip is on every screen
- **C16:** The search's highlight on a page or command follows the item's identity, which for a command includes its target; a vanished or retargeted highlighted item leaves nothing highlighted, and a command acts only on the target it was listed with. Kind: invariant. Destination: doc comment: app/lib/static_data/ui/quick_search_field.dart QuickSearchField
- **C17:** Signing out from the frame goes only through `signOutSession`, which compares the offered session with the current one by identity and calls `signOut()` with no yield between check and call. Kind: invariant. Destination: doc comment: app/lib/shell/logic/session_actions.dart signOutSession
- **C8:** One search and command field with one result panel; modules add pages and commands to it, never a second search input or panel. Kind: rejected alternative. Destination: doc comment: app/lib/shell/logic/area_registry.dart ShellModule
- **C9:** Ctrl/Cmd K is the only frame shortcut; number-key area jumps were deferred by the owner. Kind: deliberate gap. Destination: doc comment: app/lib/shell/ui/app_frame.dart AppFrame
- **C10:** Problems cannot be dismissed or snoozed; a problem leaves only when its source stops reporting it. Kind: rejected alternative. Destination: doc comment: app/lib/shell/logic/problems.dart ShellProblem
- **C11:** A Settings section address opens, scrolls to and focuses its section on cold load, fragment change and repeat activation; an unknown fragment opens the top. Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: Settings sections have their own addresses
- **C12:** The shell's rail is 68px while the kit's `rail` token stays the reference 52px. Kind: invariant. Destination: DESIGN.md: What Kaname changes → The rail is labelled
- **C7:** No account, character, corporation or alliance ID in the frame. Kind: invariant. Destination: spec: specs/app-shell/spec.md → Requirement: The frame shows no account, corporation or alliance ID

## Diagrams (FULL)

Components (T1):

```mermaid
flowchart LR
  subgraph app [App registration]
    M[ShellModule list<br/>settings now]
  end
  M --> R[AreaRegistry<br/>built-in + declared areas, pages, commands]
  CA[connectedAccessProvider] --> V[visibleAreasProvider]
  R --> V
  V --> Rail
  V --> BB[Bottom bar + More]
  V --> BC[Breadcrumbs]
  V --> PM[Palette matcher]
  R --> RT[Router: one branch per registered area + redirect]
  V --> RT
  SS[serverStatusProvider] --> SP[server problem source]
  SD[staticDataProvider] --> GP[game-data problem source]
  SP --> P[shellProblemsProvider]
  GP --> P
  P --> SB[Status bar problems]
  AS[connectedAccountSessionProvider] --> Chip
  PM --> QS[Search panel: Pages, Commands, game data]
```

Registration contract (T4):

```mermaid
classDiagram
  class ShellModule {
    id
    area: AreaRef
    pages: List~ShellPage~
    commands: List~ShellCommand~
  }
  class AreaRef
  class BuiltInArea { id }
  class DeclaredArea { id; label; icon; capability? }
  AreaRef <|-- BuiltInArea
  AreaRef <|-- DeclaredArea
  class ShellPage { id; path; label; builder; visibleWhen? }
  class ShellCommand { id; label; synonyms; appliesWhen; run }
  ShellModule --> AreaRef
  ShellModule --> ShellPage
  ShellModule --> ShellCommand
```

## State & Ownership (FULL)

| State | Owner (sole writer) | Lifetime | Invalidation / rebuild | Authoritative copy |
|---|---|---|---|---|
| Registered areas, pages, commands | `AreaRegistry` constructor | App run | Built once from the module list; never changes | The module list in `app.dart` |
| Visible areas | `visibleAreasProvider` (derived) | While watched | Recomputed when access state changes | Registry + `connectedAccessProvider` |
| Problems | `shellProblemsProvider` (derived) | While watched | Recomputed when any source changes | Each source's feature state |
| Problems menu open | Status bar widget | Until closed | Closes on choice, Escape or tap outside | Widget state |
| More sheet open | Frame widget | Until closed | Closes on choice, scrim, breakpoint change, or when a visibility change leaves five or fewer areas (More disappears); focus then moves to the current area's bottom-bar item, else the first | Widget state |
| Search text, highlight | Search field widget | While the field lives | Cleared when the search closes (existing) | Widget state |
| Pending page target (narrow search) | The top bar's `_Recording` wait | Until that recording finishes or any browser report or close arrives | Dropped with its wait; only the latest choice is held | Widget state |
| Chip menu open | Chip widget | Until closed | Closes on choice or Escape | Widget state |

## Failure & Visibility (FULL)

| Component | Fails / dies mid-operation → | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| AreaRegistry | Clash or unknown area: `StateError` at startup | Fix the module list | n/a | Developer, before any screen |
| Access read | Not ready: gated areas and pages hidden | Next confirmed read | Yes | Nobody needs to (fails closed); Settings shows access state |
| Theme command | Save fails (`ThemeSaveResult.notSaved`, `app/lib/settings/logic/theme_choice_notifier.dart:43-51`): theme applied, not stored | Next choice saves | Yes | Person: a toast says the theme was not saved for next time |
| Sign-out command | Server revoke fails: authority already dropped locally (`app/lib/esi_sso/logic/account.dart:421-431`). Account busy: not offered (palette) or disabled with a reason (chip) | Existing behaviour | Yes | Same as the account section's sign-out |
| Check server command | Unreachable: status becomes `Unreachable`. No usable address: not offered | Next check | Yes | Person: status bar indicator and problem count |
| Section address | Unknown fragment: Settings opens at the top | none needed | n/a | Nobody; the page still opens |

## Resource Bounds (FULL)

| Queue / buffer / cache / transfer | Bound | At the bound | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Palette matches | All matches listed; tens of pages and commands today | n/a | none | A linear scan per keystroke over a compiled-in list; if modules grow it into the hundreds, a cap with a "more" row is a later change |
| Problems list | One entry per source state; today at most 2 | n/a | none | Menu scrolls if a later source adds many |
| Areas | 10 built-in plus declared | Bottom bar shows 4 + More | none | Rail scrolls vertically when items exceed its height |

## Flow & State Gaps (FULL)

- **Capability lost while on a gated area's page:** the page there turns into the not-found state at once, the address stays, and the area leaves the rail; when the capability returns, the same address shows the area again.
- **Saved link to a gated area while access is loading:** the not-found state shows in place and gives way to the area when the read confirms, without navigation.
- **Problem fixed while its menu is open:** the menu rebuilds from the provider; an entry that leaves is removed. When the last one leaves, the menu closes and the count control goes with it, so focus moves to the main column instead of the vanished opener.
- **Choosing a page from the full-width search before the browser recorded its entry:** see D12's history transaction: held as the wait state's pending target, dropped if the search closes first or any browser report arrives.
- **Game-data refusal with a working bundle:** the game-data source reports "refused" only for `NoBundle(BundleRefusedReason)`, when the app has no usable game data. A refused replacement while `BundleReady` keeps the old bundle in use is not a problem: the app still works, the sync retries it with backoff and records the failed attempt (`app/lib/static_data/logic/static_data_sync.dart:395-421`), and Settings' game-data section shows the failed download as today: its Last download row (`app/lib/settings/ui/static_data_section.dart:67-71`) formats it with `sdDownloadFailed` (`app/lib/settings/ui/static_data_section.dart:208-214`). The problem clears when a bundle is in use again. "App update needed" is reported for `NoBundle(AppUpdateNeededReason)` and for `BundleReady` with the `AppUpdateNeeded` notice, and clears when neither holds.
- **Session changes while the search is open:** the Commands group rebuilds from the session, so Sign in and Sign out swap; a highlighted Sign in that leaves takes the highlight with it (D12), so Enter does not run Sign out; a command is run against the state at the moment it is chosen, never later.
- **A server check in progress:** `check()` enters `Checking` before an answer (`app/lib/server/logic/server_status.dart:119-133`), keeping a previous `Connected` but not a previous `Unreachable`. The server problem source therefore reports from the last settled status: it is a small derived notifier that listens to `serverStatusProvider`, replaces its problems on every settled state (`NotConfigured`, `InvalidAddress`, `Connected`, `Unreachable`) and keeps them unchanged through `Checking`. `serverStatusProvider` stays the only source of truth; the notifier holds only the last answer it derived. Lifetime: it is a plain (not auto-disposed) `NotifierProvider`, like `serverStatusProvider` itself, so it lives for the app run and is created when the always-mounted status bar first reads it, at startup; it starts from the current status (no problems if that is `Checking`, which at startup has no earlier answer) and is never invalidated. Recreating a widget that reads it does not recreate it. So a problem stays counted, and its menu stays open, while a check runs; it leaves only when the check answers that it is fixed.
- **Sign out while the account is busy:** `signOut()` does nothing during unlink recovery or a membership write (`app/lib/esi_sso/logic/account.dart:421-425`). In those states the palette does not list Sign out and the chip menu shows it disabled, with a line saying an account change is finishing.
- **Check the server again with no usable address:** `check()` does nothing for `NotConfigured` and `InvalidAddress` (`app/lib/server/logic/server_status.dart:122-125`); the command is not listed in either state, and the invalid-address problem leads to the server section instead.
- **A gated area opened outside Settings today:** the access read runs only while Settings or access management is in the foreground and resets when they leave (`app/lib/static_data/logic/server_static_data_status_notifier.dart:259-265`, `app/lib/access_control/logic/connected_access.dart:108-113`). So until `settings-admin-split` keeps the read loaded (C4), a gated area's address outside Settings shows not-found even for a person who holds the capability, and choosing such an area after confirming access in Settings also shows not-found. Nothing gated ships in this change. In-place recovery arrives with change 4; this change tests today's behaviour through the real binding.
- **Ctrl K while the full-width search is already open:** focuses its field; no second history entry.
- **More disappears with its sheet open:** a capability change can take six visible areas to five; More goes, the sheet closes, and focus moves to the current area's bottom-bar item, or the first item when the current area is not on the bar.
- **Window widened with the More sheet open:** the sheet closes, as the drawer closes today when the window widens out of the narrow layout (`app/lib/shell/ui/app_frame.dart:136-140`).
- **Signed out or replaced mid-menu:** when the session the chip's menu was opened for ends or is replaced by another (a new sign-in can replace it without a signed-out state in between, `app/lib/esi_sso/logic/account.dart:255-291`), the menu closes and focus returns to the chip; the chip rebuilds for the current session. An activation that still arrives for the old session does nothing (D16).

## Mechanism Ledger (FULL)

| Mechanism | Built? | Why (harm nobody catches / expensive later) | Evidence that would change the call |
|---|---|---|---|
| Startup clash check for modules, pages and areas | Yes | A duplicate path silently shadows a page; cheap to check once | none |
| Test that fails on an area without a module | Yes | Exit criterion | none |
| Area numeric ordering | No | Registration order suffices with one declared area expected soon | A module needing a place between built-ins |
| Access read outside Settings | No (D3) | No gated area ships now | `settings-admin-split` adds Admin |
| Palette result cap | No | Tens of entries; every match fits | Modules push the list into the hundreds |
| Fuzzy matching (typos) | No | Word prefixes cover pages and commands by name | Feedback that commands are hard to find |
| Persisted recent commands | No | Not asked for | Usage once there are many commands |
| Problem dismiss / snooze | No | Problems are real states that clear themselves | A source with long-lived, accepted problems |

## Test map

Every scenario is checked by an automated test; none needs a `[user]` task. The owner's M4 walk at milestone close covers visual judgment only.

| Spec requirement / scenario group | Test layer | Test file |
|---|---|---|
| Areas: an area whose modules bring no page is refused, naming the area; a page-less module registered into an area another module gives a page is accepted, in either registration order | Unit (registry) | `app/test/shell/area_registry_test.dart` |
| Areas: only Settings; an area without a module; module-declared area; clashes, unknown areas, and a module page claiming `/`, `/not-found` or a path under `/not-found`, two pages with one id, and two commands with one id | Unit (registry) + widget (rail, bottom bar, palette) | `app/test/shell/area_registry_test.dart`, `app/test/shell/app_frame_test.dart` |
| Areas: gated area unconfirmed, confirmed, then lost; its address before and after (D13) | Widget, with the capability source overridden, so the in-place rules are checked on their own | `app/test/shell/area_visibility_test.dart` |
| Today's real binding: a gated area's address outside Settings shows not-found while the access read is not foreground, including after access was confirmed in Settings (C4) | Widget, through the real `ConnectedAccess` and foreground binding with a fake access client | `app/test/shell/area_visibility_test.dart` |
| Pages: `/settings/access` opened directly and access lost on it: the page stays at its address and shows its own checking, unavailable or no-groups state | Widget, through the real binding | `app/test/access_control/access_management_page_test.dart` |
| Commands unavailable: Sign out while the account is busy; Check the server again with no or an invalid address | Widget | `app/test/shell/command_palette_test.dart`, `app/test/shell/character_chip_test.dart` |
| Top bar at 760 and 761 pixels: search button versus inline field; Ctrl K at both; the chip hidden while the phone search is open and back when it closes | Widget | `app/test/shell/top_bar_test.dart` |
| Rail labelled, ellipsis at large text scale | Widget | `app/test/shell/app_frame_test.dart` |
| Top bar breadcrumbs, phone title, not-found | Widget | `app/test/shell/top_bar_test.dart` |
| Chip signed in, sign out, signed out, long name, no-name, keyboard menu; with the menu open for session A and Sign out focused, A is replaced by B: assert the menu is closed and focus is on the chip before sending any key; then invoke the retained Sign out callback captured for A and assert B stays signed in, with A and B two distinct sessions of the same character so an id comparison would fail the test | Widget | `app/test/shell/character_chip_test.dart` |
| Status bar problems: none, one, two, cleared while open (focus moves); a check started from an unreachable or degraded problem keeps it counted and the menu open, then removes it on recovery or keeps it on failure; the status bar rebuilt mid-check still counts the problem; invalid address leads to the server section; game data refused with no bundle counts, a refused replacement with a working bundle does not, and the problem clears once a bundle is in use | Unit (problem sources) + widget | `app/test/shell/problems_test.dart`, `app/test/shell/status_bar_test.dart` |
| Settings section addresses: cold link keeps `#server` in the reported address; Back and Forward between `/settings/licences`, `/settings#server` and `/settings#account` | Widget with `FakeBrowserHistory`, which records exactly what the router reports on the navigation channel, the message Flutter web writes to the address bar, and replays Back and Forward as the browser does (`app/test/support/fake_browser_history.dart:5-11`) | `app/test/settings/settings_sections_test.dart` |
| Web URL strategy keeps the fragment (D15) | Unit | `app/test/shell/url_strategy_test.dart` |
| Real browser: cold load, reload, Back and Forward with two sections; at phone width, from `/settings#server` open the search, choose Sign in, then Back and Forward, recording the address and heading focus and that the search does not reopen (D15) | Manual check by the agent during apply, recorded as `[evidence]` in tasks.md | tasks.md |
| Inspector toggle on phones: open, close, focus back to the toggle | Widget | `app/test/shell/inspector_test.dart` |
| Settings section addresses: scroll and heading focus on cold link, repeat activation, unknown and missing fragment on a mounted Settings | Widget | `app/test/settings/settings_sections_test.dart` |
| Bottom bar: one area, More with seven areas, More selected, More sheet by keyboard; six areas to five with the sheet open (sheet closes, focus on a surviving item) | Widget | `app/test/shell/bottom_bar_test.dart` |
| No IDs in the frame | Widget (scan every `Text` in the frame for the session's IDs) | `app/test/shell/no_ids_test.dart` |
| Routes: `/`, deep link, unknown path | Router | `app/test/shell/router_test.dart` |
| Palette pages (access management for a delegated group manager, not for unconfirmed or no-groups access), commands, matching order, Ctrl K wide/narrow, with a dialog open and with the chip's menu open (focus stays in it, the search does not open); breadcrumbs on a directly opened unlisted `/settings/access` | Unit (matcher) + widget | `app/test/shell/palette_matcher_test.dart`, `app/test/shell/command_palette_test.dart` |
| Search history: page choice replaces the entry; choice before recording; cancel before settle (Escape, Back, resize, a held Back with a navigation in between, an app navigation between `/settings#server` and `/settings#account` while recording); a choice re-checked at commit (a session signed in after Sign in is chosen and before it commits); Sign in over `/settings#account` (no duplicate entry, heading focus); focus after a page choice versus after Escape; Sign in as a page choice; non-navigating commands run at once; a session change while the search is open; Back and Forward after each | Widget with the existing fake browser history (`app/test/support/fake_browser_history.dart`) | `app/test/shell/search_history_test.dart` |
| Search groups by keyboard; no game data yet; a highlighted Sign in replaced by Sign out when the session changes, then Enter: nothing runs; Sign out highlighted while session A is replaced directly by session B, then Enter: B stays signed in; the more-matches notice reached by keyboard in a short panel scrolls into view and Enter does nothing | Widget | `app/test/static_data/quick_search_test.dart` |
| Localisation, keyboard and semantics | Widget | `app/test/shell/localisation_test.dart`, `app/test/shell/accessibility_test.dart` |

## Risks / Trade-offs

- [The narrow search's history handling is subtle] → Pages replace the entry only through the existing `_wait` states, and the existing history tests keep every assertion (branch restoration, browser reports, stale closes) next to new ones for choosing a page. Those that tap the removed Home item and assert `/home` entries (`app/test/static_data/quick_search_test.dart:1159-1223`, `app/test/static_data/quick_search_test.dart:1395-1424`) move to a test fixture with a second area registered by a test module, so the cross-branch cases stay.
- [Gated areas never show outside Settings until change 4] → Recorded as C4 and in the proposal; nothing gated ships now.
- [Only Settings in the rail looks sparse] → Owner's S1 choice; the rail fills as areas ship.
- [The shell's 68px rail differs from the kit's 52px token] → The token is left alone (C12); DESIGN.md's "What Kaname changes" records the difference.

## ADRs

- **In force, constraining this change:** ADR 0010 (app state), ADR 0022 (capabilities are server-checked; the app only hides UI), ADR 0003 (vertical modules).
- **To record during apply:** none. `docs/guides/riverpod.md`'s module-registration steps, which name `slot_registry.dart` and one branch per slot, are rewritten for `ShellModule` and area branches in this change. The module declaration is app-internal and documented in code and the spec; no decision here binds beyond the app.

## Open Questions

None.
