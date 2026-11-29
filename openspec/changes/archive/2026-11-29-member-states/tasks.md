# Tasks

## Test map

Paths below are relative to the repository root. The named files define the testcase names in this table.

| Requirement | Scenario | Test file | Test name | State |
|---|---|---|---|---|
| Install member-state rules | Restart with different rules | `server/kaname_server/test/integration/esi/member_states_test.dart` | `restart applies new rules to the same observation` | green |
| Install member-state rules | Upgrade without rules | `server/kaname_server/test/integration/esi/member_states_test.dart` | `unset or empty rules preserve sign-in and affiliation without assigning state` | green |
| Install member-state rules | Invalid rule configuration | `server/kaname_server/test/unit/affiliation/member_state_startup_test.dart` | `invalid member-state rules stop startup with a safe diagnostic` | green |
| Character state follows affiliation rules | A rule covers each kind of organisation tree | `server/kaname_server/test/integration/esi/member_states_test.dart` | `an in-tree rule matches corporation, alliance and coalition trees` | green |
| Character state follows affiliation rules | Exact rules override broader rules | `server/kaname_server/test/integration/esi/member_states_test.dart` | `restart applies new rules to the same observation` | green |
| Character state follows affiliation rules | An outside character signs in | `server/kaname_server/test/integration/esi/member_states_test.dart` | `matching rules do not determine sign-in eligibility` | green |
| Character state follows affiliation rules | A rule covers an outside guest | `server/kaname_server/test/integration/esi/member_states_test.dart` | `matching rules do not determine sign-in eligibility` | green |
| Character state follows affiliation rules | An outside member rule wins | `server/kaname_server/test/integration/esi/member_states_test.dart` | `outside member rules do not fall through to guest` | green |
| Character state follows affiliation rules | An exact guest rule applies without a configured tree | `server/kaname_server/test/integration/esi/member_states_test.dart` | `without a tree an exact guest rule still applies` | green |
| Character state follows affiliation rules | No valid affiliation observation yet | `server/kaname_server/test/integration/esi/member_states_test.dart` | `without a tree an exact guest rule still applies` | green |
| Character state follows affiliation rules | The next lookup fails or omits the character | `server/kaname_server/test/integration/esi/member_states_test.dart` | `failed or omitted refresh keeps state until the character leaves the tree` | green |
| Character state follows affiliation rules | A member leaves the tree | `server/kaname_server/test/integration/esi/member_states_test.dart` | `failed or omitted refresh keeps state until the character leaves the tree` | green |
| Account state follows all its linked characters | A qualifying alt appears on a different page | `server/kaname_server/test/integration/esi/member_states_test.dart` | `main, signer and page do not limit the account state` | green |
| Account state follows all its linked characters | The last member alt is no longer eligible | `server/kaname_server/test/integration/esi/member_states_test.dart` | `blocking, unlinking, transfer and refresh remove the last member contributor` | green |
| Account state follows all its linked characters | A transferred character signs in for its new owner | `server/kaname_server/test/integration/esi/member_states_test.dart` | `blocking, unlinking, transfer and refresh remove the last member contributor` | green |
| Account state follows all its linked characters | No eligible contributors remain | `server/kaname_server/test/integration/esi/member_states_test.dart` | `blocked and empty accounts have no eligible contributors` | green |
| Connected Settings shows the account and its characters | A linked alt opens Settings | `app/test/esi_sso/member_accounts_settings_test.dart` | `connected Settings shows account main and signing alt` | green |
| Connected Settings shows the account and its characters | The roster spans more than one page | `app/test/esi_sso/member_accounts_settings_test.dart` | `later pages still show the main and signer affiliations` | green |
| Connected Settings shows the account and its characters | A late account reply crosses sign-out or server change | `app/test/esi_sso/member_accounts_settings_test.dart` | `old roster reply cannot cross sign-out`; `old roster reply cannot cross an origin change` | green |
| Connected Settings shows the account and its characters | An old page reply arrives after unlink on the same session | `app/test/esi_sso/member_accounts_settings_test.dart` | `confirmed unlink drops an older second page on the same bearer` | green |
| Connected Settings shows the account and its characters | An affiliation observation is absent or has no alliance | `app/test/esi_sso/member_accounts_settings_test.dart` | `roster distinguishes unknown affiliation from no alliance` | green |
| Connected Settings shows the account and its characters | The account changes state between roster reads | `app/test/esi_sso/member_accounts_settings_test.dart` | `refresh replaces account state and observed affiliation` | green |
| Own account state and affiliation share a roster snapshot | A concurrent refresh commits during a roster read | `server/kaname_server/test/integration/esi/member_states_test.dart` | `state and affiliation share the snapshot across a refresh commit` | green |
| Own account state and affiliation share a roster snapshot | An older lookup finishes after the stored observation | `server/kaname_server/test/integration/esi/member_states_test.dart` | `an older response cannot change the roster observation or its time` | green |
| Own account state and affiliation share a roster snapshot | An older server omits the member-state fields | `app/test/esi_sso/member_accounts_settings_test.dart` | `legacy roster does not claim no membership or unchecked affiliation` | green |
| Own account state and affiliation share a roster snapshot | An outbound reader bypasses the own-account scope | `tools/kaname_tools/test/esi_call_log_boundary_test.dart` | `production member-state delivery cannot bypass the own-roster scope` | green |
| Last valid affiliation observation | Character moves and leaves its alliance | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `replaces the corporation and clears the alliance on a valid move` | green |
| Last valid affiliation observation | Reply omits a character | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `saves valid returned rows and preserves omitted observations` | green |
| Last valid affiliation observation | Invalid or failed response | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `malformed, duplicate, foreign or invalid responses change no observation` | green |
| Last valid affiliation observation | Lookup results finish out of order | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `a lower-order valid result cannot replace the higher-order row` | green |
| Last valid affiliation observation | The later lookup fails | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `a failed higher-order lookup does not block an earlier valid result` | green |
| Last valid affiliation observation | No observation yet | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `an unknown character is distinct from one with no alliance` | green |
| Last valid affiliation observation | An identity is removed | `server/kaname_server/test/integration/affiliation/affiliation_refresh_test.dart` | `deleting an identity removes its unique observation` | green |
| Last valid affiliation observation | Only a live viewer can read their own account's affiliations | `server/kaname_server/test/integration/esi/member_states_test.dart` | `a foreign cursor and admin scope cannot widen an exact-session roster` | green |

## 1. Record member-state authority

- [x] 1.1 Write accepted ADR 0021 carrying C1, C2, C4 and C5, and index it in `openspec/architecture.md`. Check the links and run strict OpenSpec validation.

## 2. Derive and scope member state on the server

- [x] 2.1 Write the red startup and PostgreSQL tests in the map against the existing entry points and roster reply. Use fake verified CCP claims and the real account operations. Drive real `AffiliationJob` updates with fake responses and an injected clock. Hold roster and lookup races with completion events and verify the expected failures.
- [x] 2.2 Implement D1 through D4 and C3: wire startup policy through Compose, derive the full account state in Postgres, and extend the generated own-roster reply from one exact-session snapshot. Document the setting and observe the generated reply and all server map cases pass. Rerun the existing affiliation refresh and roster admission tests.
- [x] 2.3 Extend the existing AST boundary test with a failing example of unscoped affiliation and state access, then enforce the named owners from D5. Verify the test accepts the scoped roster and reports a bypass for each unscoped input.

## 3. Show member state in connected Settings

- [x] 3.1 Add or extend the widget test cases in the map. Confirm they fail before the UI renders the new fields, including a later page with both roles off-page and older-server compatibility.
- [x] 3.2 Render the localized account state, affiliations and recorded times in the existing roster. Keep the current roster guards and actions. Verify widget cases, localization drift and the rendered roster at narrow and wide widths.

## Workflow follow-up

- Run pre-ship review at the committed head. Ship and watch the PR, then archive on the PR branch and wait for its checks. The owner merges and performs the combined live check at M3 close.
