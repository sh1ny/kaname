# Tasks

## Test map

`green` identifies existing regression coverage to rerun. `red` identifies a new or changed expectation to exercise before its implementation. Test names are exact existing names or the names to add to the specified test file.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| app-admin → Admin visibility follows each page's existing capability | An access administrator opens Admin | `app/test/shell/admin_navigation_test.dart` | An access administrator opens Admin | red |
| app-admin → Admin visibility follows each page's existing capability | A viewer has only one Admin capability | `app/test/shell/admin_navigation_test.dart` | A viewer has only one Admin capability | red |
| app-admin → Admin visibility follows each page's existing capability | A manager has no Admin capability | `app/test/shell/admin_navigation_test.dart` | A manager has no Admin capability | red |
| app-admin → Admin visibility follows each page's existing capability | A direct Admin address survives uncertain or lost access | `app/test/shell/admin_navigation_test.dart` | A direct Admin address survives uncertain or lost access | red |
| app-admin → Admin visibility follows each page's existing capability | A cold Admin landing waits for confirmed access | `app/test/shell/admin_navigation_test.dart` | A cold Admin landing waits for confirmed access | red |
| app-admin → Admin visibility follows each page's existing capability | An Admin address over HTTP | `app/test/shell/admin_navigation_test.dart` | An Admin address over HTTP | red |
| app-admin → Install health reports observed facts | Install health has a report | `app/test/server/install_health_test.dart` | Install health has a report; Check now in search opens Install health and makes one check | green |
| app-admin → Install health reports observed facts | Install health without static-data control | `app/test/server/install_health_test.dart` | Install health without static-data control | green |
| app-admin → Install health reports observed facts | Install checks return different outcomes | `app/test/server/install_health_test.dart` | Install checks return different outcomes; Attention to static data follows the observed latest status; Install health reports notYetRun on a phone; Install health reports running on a phone; Install health reports completedWithIssues on a phone; Install health reports failed on a phone; Install health reports interrupted on a phone | green |
| app-admin → Install health reports observed facts | Database failure prevents confirming access | `app/test/server/install_health_test.dart` | Database failure prevents confirming access | green |
| app-admin → Install health reports observed facts | The sweep read is missing after access was confirmed | `app/test/server/install_health_test.dart` | The sweep read is missing after access was confirmed | green |
| app-admin → The latest full affiliation sweep is reported for the current boot | A scheduled sweep completes | `server/kaname_server/test/integration/affiliation/affiliation_runtime_test.dart` | coalesces a full sweep but permits first-known and the following hour | green |
| app-admin → The latest full affiliation sweep is reported for the current boot | A full sweep cannot finish cleanly | `server/kaname_server/test/integration/affiliation/affiliation_runtime_test.dart` | A refused or incomplete batch does not make the sweep an all-clear; A sweep that cannot read the registry reports failure; shutdown interrupts traversal | green |
| app-admin → The latest full affiliation sweep is reported for the current boot | The caller cannot read sweep status | `server/kaname_server/test/integration/access_control/install_admin_reads_test.dart` | The caller cannot read sweep status | green |
| app-admin → Installed organisation and member-state policy are read-only | A configured corporation, alliance or coalition | `app/test/admin/install_policy_test.dart` | A configured corporation, alliance or coalition; A long policy or invalid continuation | green |
| app-admin → Installed organisation and member-state policy are read-only | No rules, no tree or no known names | `app/test/admin/install_policy_test.dart` | No rules, no tree or no known names | green |
| app-admin → Installed organisation and member-state policy are read-only | A missing organisation name becomes available | `app/test/admin/install_policy_test.dart` | A missing organisation name becomes available | green |
| app-admin → Installed organisation and member-state policy are read-only | Refreshing names fails without losing the list | `app/test/admin/install_policy_test.dart` | Refreshing names fails without losing the list; A restart partway through Refresh names discards every earlier slice | green |
| app-admin → Installed organisation and member-state policy are read-only | A long policy or invalid continuation | `app/test/admin/install_policy_test.dart` | A long policy or invalid continuation | green |
| app-admin → Installed organisation and member-state policy are read-only | Policy is requested without authority | `server/kaname_server/test/integration/access_control/install_admin_reads_test.dart` | Policy is requested without authority; A refreshed slice distinguishes available names from an answered miss | green |
| app-admin → Installed organisation and member-state policy are read-only | A visible desktop window loses focus | `app/test/admin/install_policy_test.dart` | A visible desktop window loses focus | green |
| app-admin → Installed organisation and member-state policy are read-only | A delayed Admin answer is no longer applicable | `app/test/admin/install_policy_test.dart`; `app/test/server/install_health_test.dart` | A delayed Admin answer is no longer applicable; A late sweep from a previous viewer cannot replace the current report | green |
| app-command-palette → The search field offers pages | A page by name | `app/test/shell/command_palette_test.dart` | licen lists Licences under Settings and opens it | green |
| app-command-palette → The search field offers pages | A page the person may not open | `app/test/shell/command_palette_test.dart` | A page the person may not open | red |
| app-command-palette → The search field offers pages | A delegated group manager | `app/test/shell/command_palette_test.dart` | A delegated group manager | red |
| app-command-palette → The search field offers pages | A moved page matches the old wording | `app/test/shell/command_palette_test.dart` | A moved page matches the old wording | red |
| app-command-palette → The search field offers pages | Capabilities change during a phone search navigation | `app/test/shell/search_history_test.dart` | Capabilities change during a phone search navigation | red |
| app-command-palette → The search field offers pages | No page matches | `app/test/shell/command_palette_test.dart` | no page or command match shows only game data | green |
| app-command-palette → The search field offers pages | The account page is connected only | `app/test/shell/account_commands_test.dart` | The account page is connected only: no server; The account page is connected only: verified account | green |
| app-command-palette → The search field offers commands | The highlighted command changes underneath | `app/test/shell/command_palette_test.dart` | Enter on a highlighted Sign in does nothing once someone has signed in, even before the list is rebuilt | green |
| app-command-palette → The search field offers commands | The session changes under a highlighted Sign out | `app/test/shell/search_history_test.dart` | The session changes under a highlighted Sign out | red |
| app-command-palette → The search field offers commands | Switching the theme | `app/test/shell/command_palette_test.dart` | Use dark theme switches, saves and closes the search | green |
| app-command-palette → The search field offers commands | Sign-in state decides the command | `app/test/shell/account_commands_test.dart` | Sign-in state decides the command | red |
| app-command-palette → The search field offers commands | Sign in is unavailable on a standalone phone | `app/test/shell/account_commands_test.dart` | Sign in is unavailable on a standalone phone | red |
| app-command-palette → The search field offers commands | A command that cannot run now | `app/test/shell/command_palette_test.dart` | Check the server again is hidden with no or an invalid address | green |
| app-command-palette → The search field offers commands | Sign out while an account change finishes | `app/test/shell/command_palette_test.dart` | Sign out is not listed while the account is busy | green |
| app-command-palette → The search field offers commands | Character commands reuse the approval prompts | `app/test/shell/account_commands_test.dart` | Character commands reuse the approval prompts: phone=$phone | green |
| app-command-palette → The search field offers commands | An outstanding attempt or a changed session | `app/test/shell/account_commands_test.dart` | An outstanding attempt or a changed session | green |
| app-command-palette → Pages and commands match by words in any order | Words in any order | `app/test/shell/palette_matcher_test.dart` | words match in any order | green |
| app-command-palette → Pages and commands match by words in any order | Name matches come first | `app/test/shell/command_palette_test.dart` | Name matches come first | red |
| app-command-palette → Pages and commands match by words in any order | A word that starts no word | `app/test/shell/palette_matcher_test.dart` | a word inside another word does not match | green |
| app-server-connection → The app calls the health endpoint at start and on request | Check again | `app/test/server/server_status_test.dart` | Check again | red |
| app-server-connection → The app calls the health endpoint at start and on request | Double press | `app/test/server/server_status_test.dart` | two presses during a call share one call and show busy | green |
| app-server-connection → The app calls the health endpoint at start and on request | The target changes while checking | `app/test/server/server_status_test.dart` | The target changes while checking | red |
| app-server-connection → The app shows the health answer | Everything up | `app/test/server/server_status_view_test.dart` | Everything up | red |
| app-server-connection → The app shows the health answer | Redis down | `app/test/server/server_status_view_test.dart` | Redis down | red |
| app-server-connection → The app shows the health answer | A repeat check retains the last answer while running | `app/test/server/server_status_view_test.dart` | A pending repeat check retains the accepted local time | green |
| app-server-connection → The app shows the health answer | Standalone or invalid address | `app/test/server/server_status_test.dart` | no address gives NotConfigured; address without a scheme gives InvalidAddress | green |
| app-server-connection → An unreachable server is shown without internal detail | Server stopped | `app/test/server/server_status_view_test.dart` | Server stopped | red |
| app-server-connection → An unreachable server is shown without internal detail | Server stops while signed in | `app/test/server/server_status_test.dart` | failure or 10s time-out gives Unreachable with no exception text and the shell still navigates | green |
| app-server-connection → An unreachable server is shown without internal detail | Server comes back | `app/test/server/server_status_test.dart` | Check again after Unreachable shows the new answer | green |
| app-settings → Settings has Appearance, Server and About sections | Open Settings | `app/test/settings/settings_screen_test.dart` | Open Settings | red |
| app-settings → Settings has Appearance, Server and About sections | Narrow window | `app/test/settings/settings_screen_test.dart` | A 390px Settings drawer opens Server connection | green |
| app-settings → Settings has Appearance, Server and About sections | The phone drawer is opened and dismissed | `app/test/settings/settings_screen_test.dart` | The Settings drawer returns focus to its opener on Escape | green |
| app-settings → Settings has Appearance, Server and About sections | The access list cannot be checked | `app/test/settings/settings_screen_test.dart` | The access list cannot be checked | red |
| app-settings → Settings has Appearance, Server and About sections | The device cannot save the theme | `app/test/settings/theme_choice_test.dart` | failed save keeps the choice and shows the not-saved message | green |
| app-settings → Settings has Appearance, Server and About sections | No server configured | `app/test/settings/settings_screen_test.dart` | No server configured | red |
| app-settings → Settings has Appearance, Server and About sections | Keyboard help contains only working shortcuts | `app/test/settings/settings_screen_test.dart` | Keyboard advertises only the live keys on macOS and Linux | green |
| app-settings → About shows the version and the licence page | Open licences | `app/test/settings/about_test.dart` | licence page lists Geist and Literata | green |
| app-settings → About shows the version and the licence page | Back from licences | `app/test/settings/about_test.dart` | back from licences returns to Settings with the choice unchanged | green |
| app-settings → About shows the version and the licence page | No bundle yet | `app/test/settings/about_test.dart` | No bundle yet | red |
| app-settings → Local EVE controls have one desktop page | A connected desktop pilot needs local registration | `app/test/esi_sso/character_details_test.dart` | A connected desktop pilot needs local registration | green |
| app-settings → Local EVE controls have one desktop page | A standalone desktop pilot opens their old account bookmark | `app/test/settings/desktop_eve_page_test.dart` | A standalone desktop pilot opens their old account bookmark | green |
| app-settings → Local EVE controls have one desktop page | A phone or web pilot opens the desktop address | `app/test/settings/settings_sections_test.dart` | a standalone phone does not offer desktop registration or sign-in | green |
| app-settings → Local EVE controls have one desktop page | An approval or a solo skills read is pending | `app/test/settings/desktop_eve_page_test.dart` | An approval or a solo skills read is pending | green |
| app-settings → Desktop registration reports why a save did not settle | An invalid or in-use client ID | `app/test/settings/desktop_eve_page_test.dart` | An invalid or in-use client ID keeps the entered value selected | green |
| app-settings → Desktop registration reports why a save did not settle | Storage cannot confirm the save | `app/test/esi_sso/native_sso_test.dart` | A registration write that cannot be read back leaves the prior ID intact | green |
| app-settings → Desktop registration reports why a save did not settle | The registration handoff succeeds | `app/test/settings/desktop_eve_page_test.dart` | The registration handoff succeeds without starting an approval | green |
| app-settings → Settings presents times in device-local time | A server time crosses a local date boundary | `app/test/settings/settings_screen_test.dart` | A server time crosses a local date boundary | red |
| app-settings → Settings presents times in device-local time | No confirmed time | `app/test/server/server_status_view_test.dart` | A pending repeat check retains the accepted local time | green |
| app-shell → Every destination has a route and deep links work | Deep link on the web | `app/test/shell/router_test.dart` | Deep link on the web | red |
| app-shell → Every destination has a route and deep links work | Deep link signed out | `server/kaname_server/test/browser/sign_in_browser_test.mjs` | closed starter restores a Settings bookmark without an alias in history; closed starter restores the game-data heading and repeated query values; the old report bookmark opens the Admin report for its administrator | green |
| app-shell → Every destination has a route and deep links work | The root address | `app/test/shell/router_test.dart` | The root address | red |
| app-shell → Every destination has a route and deep links work | Unknown path | `app/test/shell/router_test.dart` | an unknown path shows not-found in place with a way to the first visible area | green |
| app-shell → Areas show only once a module ships and the person may use them | Only Settings has a module | `app/test/shell/area_registry_test.dart` | Only Settings has a module | red |
| app-shell → Areas show only once a module ships and the person may use them | An area without a module | `app/test/shell/area_registry_test.dart` | an area with no registered module is never visible | green |
| app-shell → Areas show only once a module ships and the person may use them | A gated area while capabilities are unconfirmed | `app/test/shell/area_registry_test.dart` | A gated area while capabilities are unconfirmed | red |
| app-shell → Areas show only once a module ships and the person may use them | A gated area with its capability | `app/test/shell/area_registry_test.dart` | A gated area with its capability | red |
| app-shell → Areas show only once a module ships and the person may use them | A module declares its own area | `app/test/shell/area_registry_test.dart` | a declared area sorts after the built-ins and before the foot, in registration order | green |
| app-shell → Areas show only once a module ships and the person may use them | Two modules claim one address | `app/test/shell/area_registry_test.dart` | collision and canonical-path cases: two modules with one id; two pages with one id; two pages with one path; a page path not in canonical form; a page claiming the shell address; two commands with one id, naming both owners; two modules declaring one area id | green |
| app-shell → Areas show only once a module ships and the person may use them | An area with no page | `app/test/shell/area_registry_test.dart` | an area whose modules bring no page fails at startup naming the area | green |
| app-shell → Areas show only once a module ships and the person may use them | A module with commands only | `app/test/shell/area_registry_test.dart` | a page-less module is accepted in an area another module gives a page, in either order | green |
| app-shell → Areas show only once a module ships and the person may use them | A module registers into an area nobody declared | `app/test/shell/area_registry_test.dart` | registering into an undeclared area fails at startup naming it | green |
| app-shell → The top bar names where the person is | A page under Settings | `app/test/shell/top_bar_test.dart` | A page under Settings | red |
| app-shell → The top bar names where the person is | The not-found state | `app/test/shell/top_bar_test.dart` | breadcrumbs name the not-found state | green |
| app-shell → The top bar names where the person is | Phone width | `app/test/shell/top_bar_test.dart` | Phone width | red |
| app-shell → The top bar names where the person is | A page that is not listed in the search | `app/test/shell/top_bar_test.dart` | A page that is not listed in the search | red |
| app-shell → Settings sections have their own addresses | A link to a section | `app/test/settings/settings_sections_test.dart` | A link to a section | red |
| app-shell → Settings sections have their own addresses | The same fix chosen again | `app/test/settings/settings_sections_test.dart` | The same fix chosen again | red |
| app-shell → Settings sections have their own addresses | An unknown section | `app/test/settings/settings_sections_test.dart` | An unknown section | red |
| app-shell → Settings sections have their own addresses | Back from a section | `server/kaname_server/test/browser/sign_in_browser_test.mjs` | Back from a section | red |
| app-shell → Settings sections have their own addresses | The old report address goes through the Admin gate | `app/test/settings/settings_sections_test.dart` | The old report address goes through the Admin gate | red |
| app-shell → Settings sections have their own addresses | Access management has not moved yet | `app/test/access_control/access_settings_test.dart` | Access management has not moved yet | red |
| app-shell → Account navigation keeps the current session boundary | Open a character from outside Settings | `app/test/esi_sso/account_page_test.dart` | Open a character from outside Settings | green |
| app-shell → Account navigation keeps the current session boundary | The old section and the devices address | `app/test/esi_sso/account_page_test.dart` | The old section and the devices address | green |
| app-shell → Account navigation keeps the current session boundary | Opening an account address without a viewer | `app/test/esi_sso/account_page_test.dart` | Opening an account address without a viewer | green |
| app-shell → The character chip is on every screen | Signed in | `app/test/shell/character_chip_test.dart` | Signed in | red |
| app-shell → The character chip is on every screen | Sign out while an account change finishes | `app/test/shell/character_chip_test.dart` | Sign out is disabled with a reason while the account is busy | green |
| app-shell → The character chip is on every screen | The session changes with the menu open | `app/test/shell/character_chip_test.dart` | a replaced session closes the menu, focuses the chip, and the retained Sign out for the old session does nothing | green |
| app-shell → The character chip is on every screen | Signing out from the chip | `app/test/shell/character_chip_test.dart` | signing out from the chip; signing out from the chip shows another tab's session | green |
| app-shell → The character chip is on every screen | The phone search is open | `app/test/shell/top_bar_test.dart` | the chip hides while the phone search is open and returns when it closes | green |
| app-shell → The character chip is on every screen | Signed out | `app/test/shell/character_chip_test.dart` | Signed out | red |
| app-shell → The character chip is on every screen | A name too long for the bar | `app/test/shell/top_bar_test.dart` | A name too long for the bar | red |
| app-shell → The character chip is on every screen | A phone has no server | `app/test/shell/character_chip_test.dart` | A phone has no server | red |
| app-shell → The contextual sidebar and phone drawer list usable pages | Install health and its details | `app/test/shell/admin_navigation_test.dart` | Install health and its details | red |
| app-shell → The contextual sidebar and phone drawer list usable pages | Access becomes unavailable with the drawer open | `app/test/shell/admin_navigation_test.dart` | Access becomes unavailable with the drawer open | red |
| app-shell → The contextual sidebar and phone drawer list usable pages | Going between Admin pages rechecks access | `app/test/access_control/access_settings_test.dart` | Going between Admin pages rechecks access: phone=$phone | green |
| app-shell → The contextual sidebar and phone drawer list usable pages | Losing access during an Admin recheck | `app/test/access_control/access_settings_test.dart` | Losing access during an Admin recheck | green |
| esi-call-log → The connected app reads the viewer's ESI call log | A member pages through their own calls | `app/test/esi_sso/call_log_notifier_test.dart` | A member pages through their own calls | red |
| esi-call-log → The connected app reads the viewer's ESI call log | An admin reads both views | `app/test/esi_sso/call_log_notifier_test.dart` | An admin reads both views | red |
| esi-call-log → The connected app reads the viewer's ESI call log | An anonymous or forged viewer requests data | `server/kaname_server/test/integration/esi/call_log_endpoint_test.dart` | An anonymous or forged viewer requests data | green |
| esi-call-log → The connected app reads the viewer's ESI call log | A reply arrives after sign-out or server change | `app/test/esi_sso/call_log_notifier_test.dart` | A reply arrives after sign-out or server change | red |
| esi-call-log → The connected app reads the viewer's ESI call log | Log reads reach the server work limit | `server/kaname_server/test/integration/esi/call_log_endpoint_test.dart` | Log reads reach the server work limit | green |
| esi-call-log → The connected app reads the viewer's ESI call log | Totals leave a slot for own history | `server/kaname_server/test/integration/esi/call_log_endpoint_test.dart` | Totals leave a slot for own history | green |
| esi-call-log → The connected app reads the viewer's ESI call log | Admins read the same released window | `server/kaname_server/test/integration/esi/call_log_endpoint_test.dart` | Admins read the same released window | green |
| esi-call-log → The connected app reads the viewer's ESI call log | A late aggregate reply cannot restore revoked access | `app/test/esi_sso/call_log_notifier_test.dart` | A late aggregate reply cannot restore revoked access | red |
| esi-call-log → The connected app reads the viewer's ESI call log | Own request labels use only the viewer's available account data | `app/test/esi_sso/call_log_notifier_test.dart` | Own request labels use only the viewer's available account data | red |
| esi-call-log → The connected app reads the viewer's ESI call log | Totals explain privacy without diagnosing a missing row | `app/test/esi_sso/call_log_notifier_test.dart` | Totals explain privacy without diagnosing a missing row | red |
| esi-call-log → The connected app reads the viewer's ESI call log | No calls, no totals or a failed read | `app/test/esi_sso/call_log_notifier_test.dart` | No calls, no totals or a failed read | red |
| groups-and-capabilities → Connected Settings can show and change current access | A user refreshes access with the same bearer | `app/test/access_control/access_settings_test.dart` | A user refreshes access with the same bearer | red |
| groups-and-capabilities → Connected Settings can show and change current access | A delayed access reply follows a server or session change | `app/test/access_control/access_settings_test.dart` | A delayed access reply follows a server or session change | red |
| groups-and-capabilities → Connected Settings can show and change current access | The access summary is unavailable | `app/test/access_control/access_settings_test.dart` | The access summary is unavailable | red |
| groups-and-capabilities → Connected Settings can show and change current access | A late group reply cannot restore revoked access | `app/test/access_control/access_settings_test.dart` | A late group reply cannot restore revoked access | red |
| groups-and-capabilities → Connected Settings can show and change current access | A delegated manager uses the interim Settings page | `app/test/access_control/access_settings_test.dart` | A delegated manager uses the interim Settings page | red |
| groups-and-capabilities → Connected Settings can show and change current access | An access check hits the server work limit | `app/test/access_control/access_settings_test.dart` | An access check hits the server work limit: busy again=$busyAgain; A queued busy retry cannot follow a signed-out viewer | green |
| groups-and-capabilities → Connected Settings can show and change current access | An authority check does not belong to one page | `app/test/access_control/access_settings_test.dart` | An authority check does not belong to one page; A hidden app confirms access again when a personal page becomes visible | green |
| static-data-settings → Device bundle recovery stays in personal Settings | An ordinary pilot needs to retry a download | `app/test/static_data/static_data_section_test.dart` | An ordinary pilot needs to retry a download | red |
| static-data-settings → Device bundle recovery stays in personal Settings | No Admin page or server | `app/test/static_data/static_data_section_test.dart` | No Admin page or server | red |
| static-data-settings → The in-app report does not list organisation IDs | The report contains a corporation record change | `app/test/static_data/change_report_page_test.dart` | The report contains a corporation record change | red |
| static-data-settings → The in-app report does not list organisation IDs | Keys omitted in the app remain in the public report | `server/kaname_server/test/integration/static_data/report_route_test.dart` | Keys omitted in the app remain in the public report | red |
| static-data-settings → The section shows the server's build status | Status shown | `app/test/static_data/static_data_section_test.dart` | Status shown | red |
| static-data-settings → The section shows the server's build status | Newer build waiting | `app/test/static_data/static_data_section_test.dart` | Newer build waiting | red |
| static-data-settings → The section shows the server's build status | Status unavailable | `app/test/static_data/static_data_section_test.dart` | Status unavailable | red |
| static-data-settings → The section shows the server's build status | Worker stuck | `app/test/static_data/static_data_section_test.dart` | Worker stuck | red |
| static-data-settings → The section shows the server's build status | Recovery stuck | `app/test/static_data/static_data_section_test.dart` | Recovery stuck | red |
| static-data-settings → The section shows the server's build status | Start-up stuck | `app/test/static_data/static_data_section_test.dart` | Start-up stuck | red |
| static-data-settings → The section shows the server's build status | Settlement stuck | `app/test/static_data/static_data_section_test.dart` | Settlement stuck | red |
| static-data-settings → The server status stays current | Import finishes while watched | `app/test/static_data/status_polling_test.dart` | Import finishes while watched | red |
| static-data-settings → The server status stays current | Another destination shown | `app/test/static_data/status_polling_test.dart` | Another destination shown | red |
| static-data-settings → The server status stays current | The active build has no confirmed activation time | `app/test/static_data/static_data_section_test.dart` | The active build has no confirmed activation time | red |
| static-data-settings → The server status stays current | Work starts between reads | `app/test/static_data/server_static_data_status_notifier_test.dart` | Work starts between reads | green |
| static-data-settings → The server status stays current | Quick search open on Settings | `app/test/static_data/status_polling_test.dart` | Quick search open on Settings | red |
| static-data-settings → The server status stays current | Report page open | `app/test/static_data/status_polling_test.dart` | Report page open | red |
| static-data-settings → The server status stays current | Announcement during a read | `app/test/static_data/server_static_data_status_notifier_test.dart` | Announcement during a read | green |
| static-data-settings → The server status stays current | Reads fail while busy | `app/test/static_data/status_polling_test.dart` | Reads fail while busy | red |
| static-data-settings → The section follows the admin's own job | Late start after an early answer | `app/test/static_data/admin_session_notifier_test.dart` | no answer yet keeps following X until it ends up to date | green |
| static-data-settings → The section follows the admin's own job | Unrelated work ends first | `app/test/static_data/admin_session_notifier_test.dart` | a repair ending first does not end following X | green |
| static-data-settings → The section follows the admin's own job | Another admin acts | `app/test/static_data/admin_session_notifier_test.dart` | X own outcome switched is shown after another admin rollback | green |
| static-data-settings → The section follows the admin's own job | Second press while following | `app/test/static_data/admin_session_notifier_test.dart` | Second press while following | red |
| static-data-settings → The section follows the admin's own job | Second press before the answer | `app/test/static_data/admin_session_notifier_test.dart` | Second press before the answer | red |
| static-data-settings → The section follows the admin's own job | Slow operation read | `app/test/static_data/admin_session_notifier_test.dart` | an 8 s operation read starts no second read | green |
| static-data-settings → The section follows the admin's own job | Back with a read still out | `app/test/static_data/admin_session_notifier_test.dart` | returning with a read out starts none and uses its answer for X | green |
| static-data-settings → The section follows the admin's own job | Outstanding read says running | `app/test/static_data/admin_session_notifier_test.dart` | a running answer on return schedules the next read 5 s later inside the limit | green |
| static-data-settings → The section follows the admin's own job | Running just before the limit | `app/test/static_data/admin_session_notifier_test.dart` | a running answer 3 s before the limit starts no read and shows outcome unknown at 10 min | green |
| static-data-settings → The section follows the admin's own job | Outstanding read answers after the limit | `app/test/static_data/admin_session_notifier_test.dart` | Outstanding read answers after the limit | red |
| static-data-settings → The section follows the admin's own job | Reply lost | `app/test/static_data/admin_session_notifier_test.dart` | a rollback with no answer before the timeout shows no answer yet and follows X | green |
| static-data-settings → The section follows the admin's own job | Server has no record yet | `app/test/static_data/admin_session_notifier_test.dart` | unknown operation for 30 s shows no record yet with Try again resending X | green |
| static-data-settings → The section follows the admin's own job | Job never ends | `app/test/static_data/admin_session_notifier_test.dart` | following stops at 10 min with outcome unknown | green |
| static-data-settings → An admin can act from the section | Update now | `app/test/static_data/static_data_section_test.dart` | Update now | red |
| static-data-settings → An admin can act from the section | Resent action answers ended | `app/test/static_data/admin_session_notifier_test.dart` | a resend answered ended rolled back is final and releases the job | green |
| static-data-settings → An admin can act from the section | No answer yet | `app/test/static_data/admin_session_notifier_test.dart` | no answer yet keeps following X until it ends up to date | green |
| static-data-settings → An admin can act from the section | Confirming a rollback to an older or held newer build | `app/test/static_data/static_data_section_test.dart` | Confirming a rollback to an older or held newer build | red |
| static-data-settings → An admin can act from the section | An active build has no previous build | `app/test/static_data/static_data_section_test.dart` | An active build has no previous build | red |
| static-data-settings → An admin can act from the section | Roll back confirmed | `app/test/static_data/static_data_section_test.dart` | Roll back confirmed | red |
| static-data-settings → An admin can act from the section | Builds changed | `app/test/static_data/admin_session_notifier_test.dart` | builds changed shows its message and reads the status at once | green |
| static-data-settings → An admin can act from the section | Rollback outcome unknown | `app/test/static_data/admin_session_notifier_test.dart` | rollback outcome unknown follows X until it ends or 10 min pass | green |
| static-data-settings → An admin can act from the section | Rollback failed | `app/test/static_data/static_data_section_test.dart` | Rollback failed | red |
| static-data-settings → An admin can act from the section | Builds change during rollback confirmation | `app/test/static_data/static_data_section_test.dart` | Builds change during rollback confirmation | red |
| static-data-settings → An admin can act from the section | A rollback question stays open when the visible window loses focus | `app/test/static_data/static_data_section_test.dart` | A rollback question stays open when the visible window loses focus | red |
| static-data-settings → An admin can act from the section | Roll back cancelled | `app/test/static_data/static_data_section_test.dart` | Roll back cancelled | red |
| static-data-settings → An admin can act from the section | Action refused | `app/test/static_data/admin_session_notifier_test.dart` | Action refused | red |
| static-data-settings → An admin can act from the section | Toggle not saved | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes setting not saved restores the switch and shows Setting not saved | green |
| static-data-settings → An admin can act from the section | Stale status after a toggle | `app/test/static_data/admin_session_notifier_test.dart` | Stale status after a toggle | red |
| static-data-settings → An admin can act from the section | Status read in flight across a toggle | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes a status read begun before the toggle answer leaves the switch off | green |
| static-data-settings → An admin can act from the section | Admin busy | `app/test/static_data/admin_session_notifier_test.dart` | admin busy on a first press releases it and follows nothing | green |
| static-data-settings → An admin can act from the section | Late toggle answer after a new toggle | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes a late W1 answer after W2 started only offers its revision | green |
| static-data-settings → An admin can act from the section | Key check unanswered | `app/test/static_data/admin_session_notifier_test.dart` | Key check unanswered | red |
| static-data-settings → An admin can act from the section | Late resend answer after a new press | `app/test/static_data/admin_session_notifier_test.dart` | a late resend answer ${outcome.name} for X after Y was pressed is dropped | green |
| static-data-settings → An admin can act from the section | Toggle Retry refused | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes a refused Retry keeps Not confirmed with the refusal beside it | green |
| static-data-settings → An admin can act from the section | Status read at the old revision | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes a status read at revision R shows the stored value and keeps Not confirmed | green |
| static-data-settings → An admin can act from the section | Setting changed elsewhere | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes setting changed shows the stored value and its message | green |
| static-data-settings → An admin can act from the section | Toggle refused as busy | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes admin busy on a first toggle restores the switch | green |
| static-data-settings → An admin can act from the section | Resend refused while following | `app/test/static_data/admin_session_notifier_test.dart` | a refused resend shows the refusal beside waiting and does not release X | green |
| static-data-settings → An admin can act from the section | Toggle answer lost | `app/test/static_data/admin_session_notifier_test.dart` | auto-update writes a lost or not-confirmed toggle shows Not confirmed with Retry resending the same write | green |
| static-data-settings → The change report has its own page | Report shown | `app/test/static_data/change_report_page_test.dart` | Report shown | red |
| static-data-settings → The change report has its own page | Keys cut off | `app/test/static_data/change_report_page_test.dart` | Keys cut off | red |
| static-data-settings → The change report has its own page | No report | `app/test/static_data/change_report_page_test.dart` | No report | red |
| static-data-settings → The change report has its own page | Server unreachable | `app/test/static_data/change_report_page_test.dart` | Server unreachable | red |
| static-data-settings → The change report has its own page | Narrow window | `app/test/static_data/change_report_page_test.dart` | Narrow window | red |
| static-data-settings → The change report has its own page | A file opens beside the report or over it | `app/test/static_data/change_report_page_test.dart` | A file opens beside the report or over it | red |
| static-data-settings → The change report has its own page | Long key lists | `app/test/static_data/change_report_page_test.dart` | Long key lists | red |
| static-data-settings → The change report has its own page | Report request stalls | `app/test/static_data/change_report_page_test.dart` | Report request stalls | red |
| static-data-settings → The change report has its own page | Back from the report | `app/test/static_data/change_report_page_test.dart` | Back from the report | red |
| static-data-settings → The change report has its own page | Opened by its address | `app/test/static_data/change_report_page_test.dart` | Opened by its address | red |
| static-data-settings → Static-data controls follow the current admin session | Signed-in admin sees controls | `app/test/static_data/admin_session_notifier_test.dart` | Signed-in admin sees controls | red |
| static-data-settings → Static-data controls follow the current admin session | Sign-out or revoked scope | `app/test/static_data/status_polling_test.dart` | Sign-out or revoked scope | red |
| static-data-settings → Static-data controls follow the current admin session | Insecure remote connection | `app/test/static_data/admin_session_notifier_test.dart` | Insecure remote connection | red |
| static-data-settings → Static-data controls follow the current admin session | Delayed denial from an older session | `app/test/static_data/admin_session_notifier_test.dart` | Delayed denial from an older session leaves the new admin authorized | green |
| static-data-settings → Static-data controls follow the current admin session | Server cannot grant admin access | `app/test/static_data/admin_session_notifier_test.dart` | Server cannot grant admin access | red |
| static-data-settings → Static-data controls follow the current admin session | Local stack | `app/test/static_data/admin_session_notifier_test.dart` | Local stack | red |
| static-data-settings → Static-data controls follow the current admin session | Permission changes on the same connection | `app/test/static_data/status_polling_test.dart` | Permission changes on the same connection | red |
| static-data-settings → Static-data controls follow the current admin session | Old action or report settles for a different viewer or route | `app/test/static_data/admin_session_notifier_test.dart` | Old action or report settles for a different viewer or route | red |
| web-session → Signed out, every address shows the sign-in page | A deep link opened signed out | `app/test/esi_sso/sign_in_page_test.dart` | A deep link opened signed out | red |
| web-session → Signed out, every address shows the sign-in page | The root address opened signed out | `app/test/esi_sso/session_gate_test.dart` | the root address opened signed out | green |
| web-session → Signed out, every address shows the sign-in page | An unknown address opened signed out | `app/test/esi_sso/sign_in_page_test.dart` | An unknown address opened signed out | red |
| web-session → Signed out, every address shows the sign-in page | The session ends while a page is open | `app/test/esi_sso/session_gate_test.dart` | the session ends while a page is open | green |
| web-session → Signed out, every address shows the sign-in page | A desktop or phone app with no server | `app/test/shell/character_chip_test.dart` | A desktop or phone app with no server | red |
| web-session → The sign-in page names where the address leads | A known page | `app/test/esi_sso/sign_in_page_test.dart` | A known page | red |
| web-session → The sign-in page names where the address leads | An unknown address | `app/test/esi_sso/sign_in_page_test.dart` | an unknown address | green |
| web-session → The sign-in page names where the address leads | A connected desktop app | `app/test/esi_sso/sign_in_page_test.dart` | A connected desktop app | red |
| web-session → The sign-in page names where the address leads | An old Settings link names the public destination | `app/test/esi_sso/sign_in_page_test.dart` | An old Settings link names the public destination | red |
| web-session → The sign-in page names where the address leads | A protected Admin bookmark does not name its page during sign-in | `app/test/esi_sso/sign_in_page_test.dart` | A protected Admin bookmark does not name its page during sign-in | red |

## 1. Live access and Admin navigation

- [x] 1.1 Cover the new summary and Admin navigation scenarios in `app/test/access_control/access_settings_test.dart` and `app/test/shell/admin_navigation_test.dart` first. Control summary completion and retry time independently. Assert that a second destination wins, that no old rows or actions survive, and that visiting an already open child is not redirected back to the Admin landing. Record the expected failures.
- [x] 1.2 Implement C1 and the exact-viewer access refresh. Keep the four server slots. Gate routes as well as actionable navigation. Preserve confirmed labels only during the approved same-viewer check (ADM52), use existing loopback exceptions (ADM4) and pause when hidden, not on blur. Run the new access, registry, route, palette and focus tests. Rerun the existing interim group tests and confirm that the original grants, assignment controls and URLs still work (C3).

## 2. Settings destinations and old addresses

- [x] 2.1 Verify A1 before changing routing: run the current sign-in browser case with a legacy Settings fragment and check where Back returns. Read the gate's exact return and normalization ordering if a mismatch appears. Write failing consumer tests for canonical routes, signed-out captions, bookmarks and query markers, repeated focus and stale palette choices. Use the existing browser harness for browser history.
- [x] 2.2 Split Appearance, Keyboard, Server connection, About and the interim Groups and access destination into the Settings frame. Keep the one connected account roster and its Devices and Licences routes; leave the Devices loader unchanged. Keep device download recovery in Server connection. Cover standalone, invalid, degraded and unreachable connection states, and preserve the device bundle on health failures. Verify Settings, connection, drawer and command map rows, including local time, theme-save failure and 390-pixel focus. Verify both original Settings links and the migrated Admin report address in the real browser.
- [x] 2.3 Write failing desktop registration tests and implement C8: one local desktop page, typed storage results, registration link from Details, existing native sign-in and skills controls. Reserve Cancel for browser approval. Verify SET30–39 in the desktop, native-account, chip and palette tests. Cover a failed reread of the stored client ID and leave the prior credential intact.

## 3. Installed policy and affiliation reads

- [x] 3.1 Write failing server cases for exact-session authorization, wrong scope, revoked and replacement sessions, ingress limits, immutable boot cursors, policy precedence, and label work after admission only. Verify that the policy projection does not create or evict an in-flight roster label reference. Cover each affiliation sweep outcome with a fake clock and explicit dispatch barriers. Verify that coalesced, stale and first-known jobs cannot overwrite the sweep snapshot (C4, C7, C11).
- [x] 3.2 Implement the bounded server projections and regenerate the server/client protocol. Keep existing scope, public reports and database schema. Verify the access ingress, affiliation runtime, label cache and policy integration tests, the capability boundary tests and `mise run server:drift`.

## 4. Install health, organisation tree and member-state rules

- [x] 4.1 Write failing widget cases for health-on-entry, manual and search checks, and dependency, sweep and static-data tile outcomes. Cover database failure after earlier confirmation, late results after access loss (C2), and stable pages on focus loss. Cover policy kind, rule order, missing names, paged reads, refresh failures, a server without a label resolver and a restart partway through Refresh names (ADM8–17, ADM41–50 and ADM53).
- [x] 4.2 Implement the health and policy pages against the read owners in D4 and D6. Keep the public degraded warning when the protected health view closes (C10). Show the approved static-data tile without a mutation link if the grant is missing. Do not report available static-data failures as general worker health (C12). Verify install-health and policy page tests for each state in the map.

## 5. Static data, report and mutation visits

- [x] 5.1 Write failing route and widget cases for foreground status and job follow, confirmation revision and setting changes, missing previous build, older-build rollback, held-build Switch and unconfirmed auto-update, and same-viewer resume versus stale operation and report results. Test omission of corporation and alliance record keys from visual and spoken details without suppressing ordinary keys (ADM18–37, ADM51; C5, C9).
- [x] 5.2 Move the existing status, updates, rollback, auto-update and report into Admin. Keep idempotency, confirmation and read limits. Rerun the admin session, status, polling, report and device bundle suites. The public report route test checks that organisation keys still reach existing callers. Verify that a revoked viewer cannot retry and that leaving the page does not cancel admitted work.

## 6. EVE request pages

- [ ] 6.1 Write failing tests for own history loading on entry, names resolved from the current roster only, pagination failures, known and fallback route labels, released totals and late answers on a changed membership, session, server or route (SET25–29, ADM38–40; C6).
- [ ] 6.2 Split the own and released-total views; reuse the scoped server reads and fixed release semantics. Verify both app call-log and server call-log endpoint tests. Check that the release and contributor thresholds still apply as specified and that revoking totals leaves eligible own history alone.

## 7. Integration and release evidence

- [ ] 7.1 Match every scenario row to its passing test. Enumerate in-flight invalidation for each affected read and write, including an access change during selected-group reads. Disable each new access, session, route, revision or policy decision point in isolation; confirm its test fails and restore the code. Cross-check ADRs, specs and design against the final implementation before Claude pre-ship review.
- [ ] 7.2 [evidence] Record the final desktop and 390-pixel browser interaction checks and light/dark screenshots of Settings, Admin and the interim group entry. Record tested URL, focus and visible state, and only app-owned evidence in the repo. Compare with the approved designs outside the repo. Run the complete affected suites before each push, including the app and affected server and tools checks. Observe the workstation load rule before heavy commands. → evidence/verification.md

## Workflow follow-up

- On 2026-12-14, the owner approved the design on item 438, including U13: general worker crash reporting moves to `worker-health` under Later, unplaced. The owner separately authorized the build and opening the PR after pre-ship review. The owner checks the combined Settings/Admin and Corp exit criterion at M4 close, after the second PR ships.
- Run Claude pre-ship review, ship and watch the PR, handle feedback, then archive on the PR branch and validate. Do not merge.
