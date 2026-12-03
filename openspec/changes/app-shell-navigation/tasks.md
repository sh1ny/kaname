# Tasks

## Test map

Every scenario maps to an automated test or, for D15, to the agent's recorded browser check. Paths are under `app/test/`.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| app-shell → Areas show only once a module ships | Only Settings has a module | shell/app_frame_test.dart | only Settings is in the rail, bottom bar and search | green |
| app-shell → Areas show only once a module ships | An area without a module | shell/area_registry_test.dart | an area with no registered module is never visible | green |
| app-shell → Areas show only once a module ships | A gated area while capabilities are unconfirmed | shell/area_visibility_test.dart | a gated area is hidden and its address shows not-found in place while unconfirmed | green |
| app-shell → Areas show only once a module ships | A gated area with its capability | shell/area_visibility_test.dart | a gated area appears when confirmed and shows not-found in place when lost | green |
| app-shell → Areas show only once a module ships | A module declares its own area | shell/area_registry_test.dart | a declared area sorts after the built-ins and before the foot in registration order | green |
| app-shell → Areas show only once a module ships | Two modules claim one address | shell/area_registry_test.dart | clashing ids, paths, reserved paths and area ids fail at startup naming the duplicate | green |
| app-shell → Areas show only once a module ships | An area with no page | shell/area_registry_test.dart | an area whose modules bring no page fails at startup naming the area | green |
| app-shell → Areas show only once a module ships | A module with commands only | shell/area_registry_test.dart | a page-less module is accepted in an area another module gives a page, in either order | green |
| app-shell → Areas show only once a module ships | A module registers into an area nobody declared | shell/area_registry_test.dart | registering into an undeclared area fails at startup naming it | green |
| app-shell → The rail is labelled | Labels under the icons | shell/app_frame_test.dart | the 68px rail shows a label under each icon | green |
| app-shell → The rail is labelled | A long label in a large text setting | shell/app_frame_test.dart | a long rail label ends in an ellipsis at large text scale | green |
| app-shell → The top bar names where the person is | A page under Settings | shell/top_bar_test.dart | breadcrumbs name Settings and the page | green |
| app-shell → The top bar names where the person is | The not-found state | shell/top_bar_test.dart | breadcrumbs name the not-found state | green |
| app-shell → The top bar names where the person is | Phone width | shell/top_bar_test.dart | phone top bar shows drawer toggle, page name, search button, inspector toggle and chip | green |
| app-shell → The top bar names where the person is | A page that is not listed in the search | shell/command_palette_test.dart | an unlisted page opened directly is named by its own label | green |
| app-shell → The character chip is on every screen | Signed in | shell/character_chip_test.dart | signed in shows initials and name | green |
| app-shell → The character chip is on every screen | Sign out while an account change finishes | shell/character_chip_test.dart | Sign out is disabled with a reason while the account is busy | green |
| app-shell → The character chip is on every screen | The session changes with the menu open | shell/character_chip_test.dart | a replaced session closes the menu, focuses the chip, and the retained Sign out for the old session does nothing | green |
| app-shell → The character chip is on every screen | Signing out from the chip | shell/character_chip_test.dart | Sign out from the menu signs out and shows Sign in | green |
| app-shell → The character chip is on every screen | The phone search is open | shell/top_bar_test.dart | the chip hides while the phone search is open and returns when it closes | green |
| app-shell → The character chip is on every screen | Signed out | shell/character_chip_test.dart | signed out shows Sign in | green |
| app-shell → The character chip is on every screen | A name too long for the bar | shell/character_chip_test.dart | a long name ends in an ellipsis and stays the semantic label | green |
| app-shell → The status bar counts problems | No problems | shell/status_bar_test.dart | no problems shows no count | green |
| app-shell → The status bar counts problems | One problem | shell/status_bar_test.dart | an unreachable server reads 1 problem and opens the server section | green |
| app-shell → The status bar counts problems | A refused update while the old game data works | shell/problems_test.dart | a refused replacement with a working bundle is not a problem | green |
| app-shell → The status bar counts problems | Two problems | shell/status_bar_test.dart | a degraded server and an app update read 2 problems | green |
| app-shell → The status bar counts problems | A problem clears while its list is open | shell/status_bar_test.dart | the last problem clearing closes the list and focuses the main column | green |
| app-shell → Settings sections have their own addresses | A link to a section | settings/settings_sections_test.dart | a cold link to /settings#server keeps the address, scrolls and focuses the heading | green |
| app-shell → Settings sections have their own addresses | The same fix chosen again | settings/settings_sections_test.dart | choosing the same problem again scrolls and focuses the section again | green |
| app-shell → Settings sections have their own addresses | An unknown section | settings/settings_sections_test.dart | an unknown fragment opens Settings at its top | green |
| app-shell → Settings sections have their own addresses | Back from a section | settings/settings_sections_test.dart | Back from /settings#server returns to the licences page | green |
| app-shell → The phone bottom bar overflows into More | One area | shell/bottom_bar_test.dart | one area shows one selected item | green |
| app-shell → The phone bottom bar overflows into More | More areas than fit | shell/bottom_bar_test.dart | seven areas show four and More, with three in the sheet | green |
| app-shell → The phone bottom bar overflows into More | More goes while its sheet is open | shell/bottom_bar_test.dart | dropping to five areas closes the sheet and focuses a bottom-bar item | green |
| app-shell → The phone bottom bar overflows into More | Current area behind More | shell/bottom_bar_test.dart | an area opened from More shows More selected | green |
| app-shell → The frame shows no ID | Signed in with a known account | shell/no_ids_test.dart | no frame text contains the session's character or account ID | green |
| app-shell → The frame shows no ID | A character with no name | shell/character_chip_test.dart | an empty name shows Signed in with no initials or ID | green |
| app-shell → Wide windows show the full desktop frame | Desktop width | shell/app_frame_test.dart | wide window shows top bar, rail, sidebar, main and status bar | green |
| app-shell → Wide windows show the full desktop frame | Window narrowed across the breakpoint | shell/app_frame_test.dart | narrowing to 1000 turns the open inspector into a sheet and keeps main state | green |
| app-shell → Narrow windows use bottom navigation | Phone width | shell/app_frame_test.dart | phone width shows the bottom bar with areas and the drawer toggle | green |
| app-shell → Narrow windows use bottom navigation | Drawer closes on navigation | shell/app_frame_test.dart | picking a bottom-bar destination closes the drawer | green |
| app-shell → Every destination has a route | Deep link on the web | shell/router_test.dart | a deep link opens its page, and a hidden area's path stays in the address | green |
| app-shell → Every destination has a route | The root address | shell/router_test.dart | the root location redirects to the first visible area | green |
| app-shell → Every destination has a route | Unknown path | shell/router_test.dart | an unknown path shows not-found in place | green |
| app-shell → Shell text is localised | English device | shell/localisation_test.dart | en-GB shows English labels | green |
| app-shell → Shell text is localised | Unsupported locale | shell/localisation_test.dart | ja-JP falls back to English without errors | green |
| app-shell → Shell controls are reachable | Tab through the rail | shell/accessibility_test.dart | rail items take focus in order with the ring and selected state | green |
| app-shell → Shell controls are reachable | The chip's menu by keyboard | shell/character_chip_test.dart | the chip menu opens, moves and closes by keyboard | green |
| app-shell → Shell controls are reachable | Icon-only control without a label | shell/accessibility_test.dart | every icon-only shell control has a semantic label | green |
| app-command-palette → Pages | A page by name | shell/command_palette_test.dart | licen lists Licences under Settings and opens it | green |
| app-command-palette → Pages | A page the person may not open | shell/command_palette_test.dart | access management is not listed for unconfirmed or no-groups access | green |
| app-command-palette → Pages | A delegated group manager | shell/command_palette_test.dart | access management is listed for a delegated group manager | green |
| app-command-palette → Pages | No page matches | shell/command_palette_test.dart | no page or command match shows only game data | green |
| app-command-palette → Commands | The highlighted command changes underneath | static_data/quick_search_test.dart | a highlighted Sign in replaced by Sign out clears the highlight and Enter runs nothing | green |
| app-command-palette → Commands | The session changes under a highlighted Sign out | static_data/quick_search_test.dart | Sign out highlighted for session A runs nothing after B replaces A | green |
| app-command-palette → Commands | Switching the theme | shell/command_palette_test.dart | Use dark theme switches, saves and closes the search | green |
| app-command-palette → Commands | Sign-in state decides the command | shell/command_palette_test.dart | signed out lists Sign in, which opens the account section | green |
| app-command-palette → Commands | A command that cannot run now | shell/command_palette_test.dart | Check the server again is hidden with no or an invalid address | green |
| app-command-palette → Commands | Sign out while an account change finishes | shell/command_palette_test.dart | Sign out is not listed while the account is busy | green |
| app-command-palette → Matching | Words in any order | shell/palette_matcher_test.dart | words match in any order | green |
| app-command-palette → Matching | Name matches come first | shell/palette_matcher_test.dart | name matches come before area matches | green |
| app-command-palette → Matching | A word that starts no word | shell/palette_matcher_test.dart | a word inside another word does not match | green |
| app-command-palette → Ctrl K | Wide window | shell/command_palette_test.dart | Ctrl K focuses the inline field above 760px | green |
| app-command-palette → Ctrl K | Narrow window | shell/command_palette_test.dart | Ctrl K opens the full-width search at 760px and below | green |
| app-command-palette → Ctrl K | A dialog is open | shell/command_palette_test.dart | Ctrl K does nothing while a dialog is open | green |
| app-command-palette → Ctrl K | A menu is open | shell/command_palette_test.dart | Ctrl K does nothing while the chip menu is open | green |
| static-data-search → Quick search | App update needed while holding a bundle | static_data/quick_search_test.dart | app update notice shows while search still returns results | green |
| static-data-search → Quick search | Keyboard search | static_data/quick_search_test.dart | keyboard search lists Rifter and arrows move | green |
| static-data-search → Quick search | Arrow keys cross the groups | static_data/quick_search_test.dart | arrows move from pages to commands to game data | green |
| static-data-search → Quick search | Narrow window | static_data/quick_search_test.dart | narrow window opens full-width search, Escape returns focus | green |
| static-data-search → Quick search | Empty query | static_data/quick_search_test.dart | empty or blank query shows no list | green |
| static-data-search → Quick search | No game data yet | static_data/quick_search_test.dart | with no bundle, sett lists Settings and the reason | green |
| (D15, no spec scenario) | Real browser section links | — | evidence/browser-section-links.md (task 7.6) | green |

## 1. Areas, modules and the router

- [x] 1.1 Verify A2: write the router test that a location's `#fragment` survives a redirect and a branch switch in `GoRouterState.uri`; run it and record the outcome in the task's commit message. A failure is design drift for D10.
- [x] 1.2 Write failing tests in `area_registry_test.dart` (rows: an area without a module, declared area order, clashes, an area with no page, a module with commands only, an undeclared area) and replace `slot_registry_test.dart`; confirm they fail because `ShellModule`/`AreaRegistry` do not exist.
- [x] 1.3 Implement `ShellModule`, `ShellPage`, `ShellCommand` and `AreaRegistry` in `app/lib/shell/logic/area_registry.dart` (D1, D9), replacing `slot_registry.dart`; the registry tests pass. Write C2 on `AreaRegistry`, C8 on `ShellModule` and C13 on `ShellPage` as doc comments.
- [x] 1.4 Write failing `area_visibility_test.dart` rows (gated unconfirmed, confirmed then lost, today's real binding per C4) and `router_test.dart` rows (deep link, root address, unknown path); update `access_management_page_test.dart` for a directly opened `/settings/access`.
- [x] 1.5 Implement `visibleAreasProvider` (D3, fail closed) and one router branch per registered area with not-found in place (D13); remove the Home, Personal and Organisation placeholders under `app/lib/modules/`. The tests from 1.4 pass; write C3 on `buildRouter` and C4 on `visibleAreasProvider`. Check C1's text is in the app-shell spec requirement "Areas show only once a module ships".
- [x] 1.6 Rewrite the module-registration steps in `docs/guides/riverpod.md` for `ShellModule` and area branches; verify no reference to `slot_registry.dart` remains (`grep -rn slot_registry app docs`).

## 2. Rail and bottom bar

- [x] 2.1 Write failing `app_frame_test.dart` rows (only Settings, labelled 68px rail, long label at large text, phone width) and `bottom_bar_test.dart` rows (one area, seven areas with More, More goes with its sheet open, current area behind More).
- [x] 2.2 Implement the labelled 68px rail (D2) as a shell constant, leaving the kit's `rail` token at 52, and the bottom bar with four areas plus More (D4); the 2.1 tests pass and the green rows (desktop width, narrowing, drawer closes, Tab through the rail) still pass.
- [x] 2.3 Write C12 into DESIGN.md "What Kaname changes" (the labelled rail, 68px vs the 52px token) and update its bottom-bar entry for areas and More; `mise run check` passes.

## 3. Character chip and sign out

- [x] 3.1 Write failing `character_chip_test.dart` rows (signed in, busy Sign out, session replaced with the menu open using two distinct sessions of one character, signing out, signed out, long name, no name, keyboard menu) and `no_ids_test.dart`.
- [x] 3.2 Implement `signOutSession` in `app/lib/shell/logic/session_actions.dart` (D16) with C17 as its doc comment, and the chip with its menu, closing when its session changes; the 3.1 tests pass. Check C7's text is in the app-shell spec requirement "The frame shows no account, corporation or alliance ID".
- [x] 3.3 Add the character chip entry to DESIGN.md "What Kaname changes"; `mise run check` passes.

## 4. Top bar

- [x] 4.1 Write failing `top_bar_test.dart` rows (breadcrumbs under Settings, not-found, phone layout with the inspector toggle, the chip hidden during the phone search, 760 vs 761 pixels) and the `inspector_test.dart` phone toggle row.
- [x] 4.2 Implement the top bar (D5, D14): breadcrumbs, the inline field above 760px narrowing from 360 to 240px, the phone search button, the inspector toggle on phones, and the chip; the 4.1 tests pass. Check C14 and C15 are in the app-shell spec requirements "The top bar names where the person is" and "The character chip is on every screen".
- [x] 4.3 Update DESIGN.md's top-bar search entry (inline field above 760px); `mise run check` passes.

## 5. Problems and the status bar

- [x] 5.1 Write failing `problems_test.dart` rows (server sources, a check started from a problem, rebuild mid-check, invalid address, game data refused with no bundle versus a refused replacement with a working bundle, clearing) and `status_bar_test.dart` rows (none, one, two, cleared while open).
- [x] 5.2 Implement the problem sources and `shellProblemsProvider` (D6, D11) as plain notifiers, and the status bar's count and list; the 5.1 tests pass. Write C5 on `shellProblemsProvider` and C10 on `ShellProblem`.

## 6. Pages and commands in the search

- [x] 6.1 Write failing `palette_matcher_test.dart` rows (any order, name first, mid-word) and `command_palette_test.dart` rows (pages by name, access management by capability, no match, theme, Sign in or Sign out, unavailable commands, an unlisted page's breadcrumbs, Ctrl K wide, narrow, with a dialog and with the chip menu open).
- [x] 6.2 Implement the matcher, the Pages and Commands groups in the existing panel (D7, D12) and Ctrl/Cmd K (D8); the 6.1 tests pass. Write C9 on `AppFrame`.
- [x] 6.3 Move the history tests that use `/home` (`quick_search_test.dart:1159-1223`, `:1395-1424`) to a two-area fixture with a test module, keeping every assertion; write failing `quick_search_test.dart` rows (arrows across groups, no game data yet, a retargeted Sign in, Sign out for a replaced session, the more-matches notice) and `search_history_test.dart` rows (page choice replaces the entry, cancel before settle, re-check at commit, Sign in over the current section, focus, non-navigating commands).
- [x] 6.4 Implement the history transaction and highlight identity (D12) in the quick search; the 6.3 tests and the green quick-search rows pass. Write C6 on `ShellTopBar` and C16 on `QuickSearchField`.

## 7. Settings section addresses

- [x] 7.1 Verify A1 by the first `settings_sections_test.dart` row (cold link scrolls the section into view with `Scrollable.ensureVisible`); a failure is design drift for D10.
- [x] 7.2 Write failing `settings_sections_test.dart` rows (cold link, same fix again, unknown fragment, Back, Back and Forward between sections with `FakeBrowserHistory`) and `url_strategy_test.dart` (the strategy factory asks for `includeHash` true).
- [x] 7.3 Verify A3: re-read `PathUrlStrategy` in the pinned SDK's `flutter_web_plugins` and confirm `includeHash` keeps the fragment in `getPath()`.
- [x] 7.4 Implement section addresses (D10) and `PathUrlStrategy` with `includeHash` true in `main.dart`; the 7.2 tests pass. Check C11 is in the app-shell spec requirement "Settings sections have their own addresses".
- [x] 7.5 Run the gaming check, then build the web app (`mise run build:web`) for 7.6.
- [x] 7.6 [evidence] Manual browser check (D15): cold load of `/settings#server`, reload, Back and Forward between `/settings#server` and `/settings#account`; at phone width, from `/settings#server` open the search, choose Sign in, then Back and Forward. Record the address, scroll, focused heading and that the search does not reopen → evidence/browser-section-links.md

## 8. Integration

- [x] 8.1 Update `localisation_test.dart` and `accessibility_test.dart` for the new strings and controls; all localisation and accessibility rows pass, including the green ones.
- [x] 8.2 Run `mise run check` and `mise run spec:validate`; both pass.

## Workflow follow-up

- Pre-ship review on OMP, then ship the PR and watch it.
- Archive the change on the PR branch before reporting ready.
- Screenshots of the shell at desktop and phone widths for the report.
