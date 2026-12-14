# Review

## Metadata

- **Round:** 4
- **Prior round:** Round 3 was APPROVE_WITH_CHANGES with `CHANGES_APPLIED: no`. It had three Required Changes (M1 to M3) and six suggestions.
- **Reviewer:** cross-model CLI (claude)
- **Reviewed:**
  - Scope: a recheck of the three round 3 Required Changes, their direct consequences and the related fixes. It is not a new full review.
  - Change artifacts: `proposal.md`, `design.md`, all nine delta specs and the round 3 `review.md`. In `openspec/roadmap.md`, only the entries for this change and `worker-health`.
  - Main specs: `static-data-settings`, `app-shell` and `app-command-palette` in full. The matching requirements in `esi-call-log`, `groups-and-capabilities` and `web-session`.
  - Source: `take_latest_build_job.dart:300-409`, `postgres_static_data_store.dart:1020-1094`, `organisation_labels.dart`, `server_sso.dart:90-199` and `static_data_admin_controls.dart`.
  - Not done: ADRs, `AGENTS.md` and the listed `SKILL.md` files were not reopened. No tests or `openspec validate` were run. Tracked status was not checked with `git ls-files`, because this session had only read and search tools.

## Findings

### Critical (blocking)

None.

### Moderate

None open. The three from round 3 are resolved:

- **M1. Long requirement descriptions: fixed.**
  - A search of all the delta specs finds no line longer than 500 characters. That includes the four descriptions named in round 3: `specs/app-shell/spec.md:134`, `specs/esi-call-log/spec.md:7`, `specs/groups-and-capabilities/spec.md:7` and `specs/web-session/spec.md:31`.
  - I compared the shortened text with the main specs and found no lost rule. Own history still survives loss of totals authority. Refresh, refusal and viewer change still fence pending results. The former admin boolean and persisted grants stay forbidden. Native apps still name the server and offer Change, and web does not.
- **M2. Dropped rules: fixed.**
  - Roll back is offered "only if a previous build exists" (`specs/static-data-settings/spec.md:160`). The new scenario at lines 180-182 covers the case with no previous build. This matches the main spec and the current control (`app/lib/settings/ui/static_data_admin_controls.dart:142-157`).
  - The top bar requirement again puts the inspector toggle between search and the chip, and says the app name does not replace the breadcrumbs or page name (`specs/app-shell/spec.md:68`).
- **M3. Rollback question: fixed.**
  - D5 and the scenario at `specs/static-data-settings/spec.md:174-178` agree on every required point:
    - Direction comes from comparing build numbers, not from the held flag.
    - Scheduled checks do not restore the newer build being left.
    - Later builds activate automatically with auto-update on, and wait for Update now with it off.
    - An unconfirmed setting is reported as unconfirmed.
  - The code supports this. A rollback holds the build it leaves in either direction (`postgres_static_data_store.dart:1065-1071`). A held build is restored only by Update now, and only while it is the announced build (`take_latest_build_job.dart:339-350`). Later builds follow the auto-update setting (`take_latest_build_job.dart:373-384`).

### Suggestions

- **S-1. Keep the Groups and access row during its own recheck (carried).** D3 keeps only Admin labels, so the row just pressed in Settings can disappear and come back. The page stays reachable, and interim group assignment is unaffected.
- **S-2. Make the `/admin` landing act only when it is the current address (carried).** D1 re-evaluates the landing when access changes. A landing page mounted beneath `/admin/organisation` must not navigate away from it.
- **S-3. Add the no-resolver case to the spec.** D6 now handles it correctly, but the scenario "A missing organisation name becomes available" (`specs/app-admin/spec.md:103-106`) names only a pending name and an answered lookup. One clause saying a name is unavailable, with no pending state, when the install has no resolver would give the test a direct source.
- **S-4. Diagram T2 has no path for a viewer replaced while the page is inactive.** Its only exit from Inactive is the return of the same eligible viewer. D3 already discards the grants and labels when the binding changes, so its text governs. An `Inactive --> Checking: viewer replaced` edge would complete the diagram.

**Related fixes checked:**

| Round 3 item | Result |
|---|---|
| S-3, label lookups without roster batches | Fixed. D6 shares the queue and cache but creates no roster batch or collection reference. Today's `start` creates a batch and can evict the account's oldest one (`organisation_labels.dart:87-107`), so the Admin read needs the separate entry that D6 implies. C11 and the `app-admin` requirement still forbid a redeemable reference. |
| S-4, no label resolver | Fixed in D6. A name is unavailable, with no loading state and no claim that EVE answered. Refresh names is removed when nothing is pending. The resolver is null without Redis or the service secret (`server_sso.dart:139-152`). |
| S-5, name-first search | Fixed. The delta now carries the full matching requirement with its order unchanged. Its scenario uses Server connection by name and Install health by synonym, as D2 does. |
| S-6, rechecking diagram | Fixed. A returning same viewer goes to Rechecking, and the exits that refuse, fail or replace the viewer discard the labels. S-4 above is a smaller remaining gap. |

**Scope checks:**
- `/settings/access` keeps its authority, group operations and masked assignment controls. The delegated manager scenario grants no Admin page or extra operation.
- The edits add no disclosure of another account's data. Label work still starts only after authorization, from configured subjects and not from IDs in a request. No people search ships here.
- The owner's design approval and acceptance of the `worker-health` deferral are still separate and outstanding.

## Verdict

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

These are the round 3 items. All three are applied and confirmed in this round, and no new change is required.

1. **(M1)** Bring the four long requirement descriptions to 500 characters or fewer without losing a rule. Confirmed.
2. **(M2)** Restore the previous-build condition for Roll back with its scenario, and restore the inspector toggle position and app name rules for the top bar. Confirmed.
3. **(M3)** Define the rollback question's direction, auto-update consequences and unconfirmed setting in D5 and in its scenario. Confirmed.

CHANGES_APPLIED: yes

## Rebuttals

None.