# Review

## Metadata

- **Round:** 5 (recheck of round 4's Required Changes and accepted suggestions only, not a full design review)
- **Prior round:** Round 4, full review with tasks included, `APPROVE_WITH_CHANGES` with `CHANGES_APPLIED: no`. It had no Critical findings, five Moderate findings with one Required Change each, and two suggestions.
- **Reviewer:** Claude Opus 5.5 (`claude-opus-5-5`), fresh context, read-only tools
- **Reviewed:**
  - **Change files:** the round 4 `review.md` and the corrected `tasks.md` in full. In `design.md`, A1 and `## Carried constraints` (C1–C10). In `proposal.md` and `design.md`, the lines recording the owner's approval.
  - **Repo evidence, by targeted search:**
    - `mise.toml` (`build:web`, `test:browser`)
    - `.github/workflows/ci.yml` (the browser check step)
    - `server/kaname_server/test/browser/sign_in_browser_test.mjs`
    - `app/test/shell/command_palette_test.dart`
    - the "Web app" heading in `deploy/README.md`
  - **Not done:**
    - No tests, builds or OpenSpec validation were run.
    - Tests for red rows are future work, so their absence on disk is not a finding.
    - The rest of the design, the deltas and the other map rows were not reviewed again. Round 4's conclusions on them carry over.

## Findings

### Critical (blocking)

None.

### Moderate

None open. All five round 4 findings are closed:

| Round 4 finding | Evidence in the corrected files | Disposition |
|---|---|---|
| **M1.** The CI browser check would break and no task updated it | Task 5.2 updates `sign_in_browser_test.mjs` for `/settings/account` and the ordered roster read. It intercepts every EVE picture request through DevTools, with no live requests, and verifies with `mise run build:web` and `mise run test:browser`. Tasks 7.2 and 8.2 keep `mise run test:browser` passing, and 9.3 names it as a gate. Both commands exist in `mise.toml`, and CI runs the check. | Closed |
| **M2.** Rows 203 and 206 named a test that could not prove them and that nothing ran | Both rows now name `server/kaname_server/test/browser/sign_in_browser_test.mjs`, and 206 keeps `A/esi_sso/account_picture_test.dart`. Task 1.2 puts 203 in the release browser check, forces CanvasKit, and asserts the entry point, engine and contacted hosts. It limits group 1 to the widget part of 206. Task 1.3 verifies "201–205 and the widget part of 206". Tasks 5.1 and 5.2 write and then satisfy the browser part of 206 on both renderers, with pictures served from fixtures and then blocked. Live decoding stays in 1.1 and 9.2. No `app/integration_test` reference remains in `tasks.md`. | Closed |
| **M3.** Rows 202 and 157 did not name real coverage | Row 202 is `red`, and task 1.1 creates its evidence file. Row 157 names `A/shell/command_palette_test.dart` and `Sign out is not listed while the account is busy`, which exists at `app/test/shell/command_palette_test.dart:396`. | Closed |
| **M4.** Row 111 had no app test for its app-side outcomes | Row 111 also names `A/esi_sso/character_actions_test.dart`. Task 7.1 lists "104–113", so its failing app test comes before the work in 7.2. | Closed |
| **M5.** The approved picture limits were not a carried constraint | `design.md:189` has C10 with the required wording, kind and ADR 0005 destination. Task 1.3 carries C10 in ADR 0005, and task 9.1 checks C1–C10. | Closed |

### Suggestions

Both accepted round 4 suggestions are closed:

- **S1. Disclosure for self-hosters:** closed. Task 1.3 adds the picture disclosure under "Web app" in `deploy/README.md`. That section exists at line 560.
- **S2. Row 92 in task 4.1:** closed. The task now lists "90–91, 93–98".

### Prior findings and owner approval

**Owner approval, still in force.** On 2026-12-13 the owner approved the design ("Yes, approve it") and chose option A ("Straight from EVE") for pictures.
- **Scope:** option A is a narrow exception for character portraits and corporation and alliance logos only. They load directly from EVE's image host with no Kaname credentials.
- **Disclosure:** the image host can see the IP address, the requested IDs and possibly the install address. ADR 0005, the architecture table and the self-hosting guide must say so.
- **Rejected for this change:** options B and C.
- **Limits:** another kind of picture or another host needs a new owner decision (C10). If either renderer or the privacy check fails in task 1.1, work stops and returns to the owner.
- **Not a build permission:** this is design approval only.

**Findings closed before round 4:**

| Finding | Disposition |
|---|---|
| **M1.** Hourly sweep looked like a change | Closed. D2 excludes observation time and lookup order, and row 92 tests it. |
| **M2.** Roster limits on every page | Closed. Present in D7 and Resource Bounds. |
| **M3.** Warning made a false claim | Closed. D6 and the delta use the same corrected alert. |
| **M4.** Direct pictures | Closed. The owner chose A on 2026-12-13. |
| **M5.** "Added" shown for a repeat | Closed. Present in D5 and row 184. |
| **M6.** Missing constraints C8 and C9 | Closed. Tasks 2.2 and 5.3 place them. |
| **S1–S4** | Closed in round 2. |

**Review history:**
- Round 3 ended `APPROVE_WITH_CHANGES` with `CHANGES_APPLIED: yes`. All six Required Changes and four suggestions were verified.
- Round 4's full review found the approval edits accurate and consistent across the proposal, design and deltas. All 206 map rows matched the scenarios, every red row had a failing-test task before its implementation, and C1–C9 were each placed.

## Verdict

All five Required Changes and both accepted suggestions are applied correctly. Nothing remains open. The verdict value stays `APPROVE_WITH_CHANGES` because this run only confirms round 4's changes. It does not authorize building, which still needs the owner's separate permission.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

All were required by round 4 and verified in this round. None are outstanding.

1. **M1, `tasks.md` 5.2, 7.2, 8.2 and 9.3:** update the browser check, keep it passing, and name it as a gate. Verified.
2. **M2, `tasks.md` rows 203 and 206, and tasks 1.2, 1.3 and 5.2:** move release-build proof to the browser check and split row 206 by group. Verified.
3. **M3, `tasks.md` rows 202 and 157:** mark 202 red and name the real palette test for 157. Verified.
4. **M4, `tasks.md` row 111 and task 7.1:** add the app test and include 111 in the failing-test list. Verified.
5. **M5, `design.md` C10, and `tasks.md` 1.3 and 9.1:** add the picture limits as a constraint, carry them in ADR 0005, and check C1–C10. Verified.

CHANGES_APPLIED: yes

## Rebuttals

None submitted. The author applied every Required Change and both suggestions.