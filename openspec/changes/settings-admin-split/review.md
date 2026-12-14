# Review

## Metadata

- **Round:** 5
- **Prior round:** Round 4 was APPROVE_WITH_CHANGES with `CHANGES_APPLIED: yes`. The later label amendment (U16, C3 and three deltas) voids that verdict.
- **Reviewer:** cross-model CLI (claude)
- **Reviewed:**
  - Scope: the "Groups and access" amendment, its consequences and its boundary with `corp-groups-access`. It is not a new full review of D3 to D9.
  - Change artifacts: `proposal.md`, `design.md`, `tasks.md`, `evidence/verification.md`, the round 4 `review.md`, and the `app-shell`, `app-command-palette`, `groups-and-capabilities`, `app-settings` and `web-session` deltas.
  - Main specs: `app-shell`, `app-command-palette` and `groups-and-capabilities`. In `openspec/roadmap.md`, the M4 outcome, exit criteria and changes 1 to 9.
  - Source: `settings_module.dart`, `access_visibility.dart`, `connected_access.dart`, `access_management_page.dart`, `app_frame.dart`, `palette_matcher.dart`, `gate_page.dart`, the relevant parts of `palette.dart` and `area_registry.dart`, and the access strings in `app_en.arb`.
  - Tests and docs: the relevant parts of `command_palette_test.dart`, `access_settings_test.dart`, `sign_in_page_test.dart` and `sign_in_browser_test.mjs`; all of `admin_navigation_test.dart`; the Settings instructions in `deploy/README.md`.
  - Not done: no tests or `openspec validate` were run, and tracked status was not checked with git, because this session had only read and search tools. The owner's approval on item 438 was taken from U16. The drawings were not opened.

## Findings

### Critical (blocking)

None.

### Moderate

- **M1. Search no longer finds the page by its old name.**
  - The main spec calls this page "Access management" (`openspec/specs/app-shell/spec.md:175`). After the rename, its searchable words come from "Groups and access", "Settings", "Access" and "Manage access groups" (`app/lib/settings/settings_module.dart:114-115`).
  - Every query word must start one of those words (`app/lib/shell/logic/palette_matcher.dart:58-64`). "management" starts none of them, so both `management` and `access management` miss the page for an administrator or delegated manager who may open it.
  - This contradicts D2 ("Keep existing applicable palette actions and old search terms", `design.md:61`) and the delta ("Old access, server and game-data terms SHALL still find their applicable destinations", `specs/app-command-palette/spec.md:7`).
  - No scenario or test catches it. "A moved page matches the old wording" covers only the report and server terms, and the access tests type only `access`.
- **M2. The operator guide sends administrators to controls that no longer exist.**
  - `deploy/README.md:164` and `:297` say **Settings → Access → Manage access groups**. Settings now lists **Groups and access** directly. "Manage access groups" survives only as a search synonym. Line 164 is the instruction for appointing the second administrator, which protects an install from losing its last one.
  - The M3 live check is also out of date. Steps 3 and 4 (`:294-310`) ask an ordinary target account to confirm **No access permissions**, then choose **Refresh access**. The first string is no longer rendered. The second is only on the group page, which Settings does not list for that account.
  - Other paths in the guide predate the page split: **Settings → ESI call log → My calls** (`:417`), **Settings → EVE account** (`:426`) and **Settings → Static data** for server builds (`:579`).
  - No task covers the guide.

### Suggestions

- **S-1. Name every place that uses the label.** U16 lists Settings, search and breadcrumbs. The page heading (`access_management_page.dart:58`) and the signed-out caption (`gate_page.dart:427-431`) use the same label, so a signed-out `/settings/access` bookmark says "Sign in to open Groups and access". That follows the `web-session` rule for public page names and reveals no grant. Add both to U16, and add the address to the caption cases at `sign_in_page_test.dart:70-74`.
- **S-2. Mention the rename in the proposal.** "What changes" says only that the existing destination keeps working. One clause would tell pilots that the visible name changes while the address and controls do not.
- **S-3. Keep the Groups and access row during its own recheck (carried from round 4, S-1).** The row needs `AccessReady` (`settings_module.dart:123-126`, `app_frame.dart:317-319`), so it still disappears during the check its own press starts. The page stays reachable.
- **S-4. Diagram T2 still has no path for a viewer replaced while the page is inactive (carried from round 4, S-4).** D3's text governs. Round 4's S-2 and S-3 were not rechecked.

**Amendment checks with no finding:**

| Check | Result |
|---|---|
| Label consistency | Design, deltas, app string, tests and evidence all use "Groups and access". The `app-shell` delta replaces the old breadcrumb expectation, so archiving leaves no conflicting main-spec scenario. |
| Address | `/settings/access` is unchanged in D2, the route, the sign-in return and the browser test. |
| Who sees the entry | Settings and search still require a confirmed summary with `managesGroups`. A direct visit without it shows the existing refusal, with the new breadcrumb. |
| Delegated managers | They get only their delegated groups and existing membership actions. The label adds no Admin page, grant or operation. |
| Group operations | The label selects no authority or request. Server admission, write reconciliation and the masked assignment field are unchanged by it. |
| Boundary with `corp-groups-access` | The Corp area, character search, removal of the ID controls and capabilities written as actions all stay in the follow-up. The "Corp" heading inside Settings is only a group label and registers no area. |
| M4 exit criterion | "Groups and access live under Corp" is still met only after the second PR. The proposal and tasks say so. |

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

1. **(M1)** Keep the old page name searchable.
   - In `design.md` U16, append to the Choice: `Keep "Access management" as a search term for this page.`
   - In `specs/app-command-palette/spec.md`, scenario "A delegated group manager", change the WHEN line to: ``- **WHEN** a delegated manager searches for `access`, `management` or the old name `access management` ``
   - Add a localised synonym containing `Access management` to the `access-management` page in `app/lib/settings/settings_module.dart`.
   - Extend "access management is listed for a delegated group manager" to run all three queries. Confirm that the `management` queries fail without the synonym. Also check that `management` lists nothing when access is unconfirmed or the viewer manages no groups.
2. **(M2)** Correct `deploy/README.md` and add a task for it in `tasks.md`.
   - Line 164: `Use **Settings → Groups and access → Administrators** to appoint`
   - Line 297: `Settings, choose **Groups and access → Create group**.`
   - Rewrite the target-account checks in steps 3 and 4 around controls that account can see, including how it rechecks access without the group page. Place **Auto-update** under **Admin → Static data**.
   - Correct the paths at lines 417, 426 and 579 to the shipped page names. Keep this device's bundle under **Settings → Server connection** and server builds under **Admin → Static data**.

CHANGES_APPLIED: yes

## Applied

- M1: The old name remains a search term only. The palette tests cover all three query forms and confirm that unconfirmed access or no group authority still hides the page.
- M2: The operator guide uses the new paths and checks grants after a reload without opening the group page as an ordinary account. Task 7.3 records the update.

## Rebuttals

None.