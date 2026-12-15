# Review

## Metadata

- **Round:** 2
- **Prior round:** Round 1, APPROVE_WITH_CHANGES: no Critical findings, ten Moderate findings (M1 to M10), 11 required changes.
- **Reviewer:** cross-model CLI (Claude CLI, claude-opus-5-5)
- **Reviewed:**
  - **Scope:** the Round 1 required changes and their associated suggestions only. This is not a second full review.
  - **Planning artifacts:** `proposal.md`, `design.md` and the prior `review.md` in full. I also read the `groups-and-capabilities`, `app-shell`, `member-accounts` and `app-corp` deltas in full, and searched the other five deltas for Corp references.
  - **Main specs and decisions:** the roster snapshot requirement in `openspec/specs/member-accounts/spec.md`, ADR 0006 and the `member-consent` entry in `openspec/roadmap.md`.
  - **App source:** `account_picture.dart` (data and ui), `web_session_platform_web.dart`, `credential_client.dart`, `access_client.dart`, `connected_access.dart` and `area_visibility.dart`.
  - **Server source and guide:** `access_control_ingress.dart`, `access_group_store.dart:195-484` and `deploy/README.md:155-339`.
  - **Package files:** `app/pubspec.yaml`, `packages/kaname_esi_vault/pubspec.yaml` and the matching `pubspec.lock` entries.
  - **Limits:** I read files only and ran no tests, SQL, browser or builds. The `no-store` conclusion rests on the design and source, not on an observed request.

## Findings

### Critical (blocking)

None.

### Moderate

None open. Status of the Round 1 findings:

| Finding | Status | Evidence |
|---|---|---|
| **M1** Managers can link two characters | Resolved in the text; owner gate open | The consequence is in S2 (`proposal.md:55`) and Risks (`design.md:305`). The spec now says "without naming the other character to a delegate" (`specs/groups-and-capabilities/spec.md:195`). |
| **M2** Main spec forbids the admin read | Resolved | The modified requirement limits the exception to the admin assignment view and excludes affiliation (`specs/member-accounts/spec.md:5-7`). All four original scenarios remain, plus a new one at `:30-32`. `proposal.md:28` matches. |
| **M3** First reads conflict on context creation | Resolved | D5 creates the context in a short read-committed transaction before the snapshot, reads an existing row in the next statement and rechecks authority (`design.md:95`). The barrier scenario is at `specs/app-corp/spec.md:60-62`. |
| **M4** One page uses most request slots | Resolved | Each Corp view has one group read in flight (`design.md:275`). A 429 gets one retry (`:259`), and the install-wide limit is stated (`:271`). The scenario at `specs/app-corp/spec.md:64-67` also rules out repeating a search or write. |
| **M5** Corp disappears during rechecks | Resolved | Labels survive a same-viewer recheck only (`design.md:38`, `specs/app-shell/spec.md:7`). The scenario at `specs/app-shell/spec.md:51-54` covers pending, denied, unavailable and changed-viewer cases. |
| **M6** D7's guarantee has no scenario | Resolved | Check-first and two-tab scenarios are at `specs/groups-and-capabilities/spec.md:243-249`. Every committed mutation and Check returns the current revision (`design.md:131`). |
| **M7** The ten-second limit does not match the client | Resolved | One deadline covers both attempts and the delay, overrides the 15-second default and discards late replies (`design.md:52`). |
| **M8** Spec and design order results differently | Resolved | The spec now puts exact matches first, then name order (`specs/groups-and-capabilities/spec.md:168`), matching `design.md:105`. |
| **M9** Portraits can reach the browser's disk cache | Resolved by a stronger change | See below. |
| **M10** Operator guide range too short | Resolved | D4 cites `deploy/README.md:164,291-303,328-333` (`design.md:89`). Those lines cover the old page location, the ID instructions and the native sign-out advice. |

**M9 assessment.** The author's alternative is better than the exception I asked for.

- **It closes the gap.** The current request sets no cache mode (`app/lib/esi_sso/data/account_picture.dart:26-38`). A fetch in `no-store` mode neither reads nor writes the browser's HTTP cache. D3 also forbids falling back to a cacheable request (`design.md:73`).
- **It keeps the privacy rule.** ADR 0006 limits other members' data to memory (`docs/adr/0006-privacy-in-the-data-access-layer.md:17`). No exception is now needed.
- **It is feasible.** The app already depends on `web` (`app/pubspec.yaml:29`) and already separates browser code by platform.
- **It can be tested.** The scenario at `specs/groups-and-capabilities/spec.md:171-173` can be checked by asserting the request's cache mode and the removal of the image. D3 requires both in browser tests.
- **It is carried forward.** C10 gives it one destination, and the ADR 0025 item records it (`design.md:166,314`).

### Suggestions

None of these block approval.

- **Shared image cache.** The existing `AccountImage` puts decoded frames in Flutter's app-wide image cache (`app/lib/esi_sso/ui/account_picture.dart:56-89`). Reusing it unchanged would keep Corp portraits after the view closes and could bypass the new transport. D3 already requires view-only bytes, so cover this in the invalidation test on web and native.
- **Rollback destination.** C9 points to a spec requirement, but an operator restoring an older release will not be reading that spec. The rule still belongs in `deploy/README.md`. Consider making the guide C9's single destination.
- **Overstated scenario.** `specs/app-corp/spec.md:170` says existing membership "gives no information about which character was used". M1 shows a manager can sometimes infer it. Consider "the reply does not name the character used".

The other Round 1 suggestions are addressed:

- **Audit exception:** the ADR 0025 item names it and cites the roadmap (`design.md:314`).
- **Process-lifetime key:** D5 records why it was rejected (`design.md:96`).
- **`cryptography` dependency:** cited correctly (`design.md:95`).
- **Undo timing:** the eight seconds start when the notice appears, on the injected clock (`design.md:131`).
- **Search timestamps:** expired windows are cleared during session maintenance (`design.md:249`).
- **Self-assignment:** added to Risks with a correct citation (`design.md:306`).

**Citations:** the ranges added or changed for this round support their claims. I found no symlink, outside path or path missing from the allow-list among them.

## Verdict

The required edits are in place, and M9 is resolved by an accepted alternative.

**Gate before apply:** the owner must confirm the M1 consequence in `proposal.md:55`. That confirmation has not been given, and this verdict does not stand in for it. If the owner rejects the consequence, S2 and the manager search design need another review.

**Owner decision after round 2 (2026-12-15):** The owner closed the M1 gate: “Yes, accept it”. A manager can infer that two characters share an account. The owner also approved the design, including the duplicate-name labels: “Yes, approve it”. This permits task and test planning only. Implementation requires a separate decision.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

There are no new required edits. Status of the Round 1 list:

1. **M1:** applied in `design.md`, `proposal.md` and the groups delta. Owner confirmation remains a gate before apply.
2. **M2:** applied, with equivalent wording.
3. **M3:** applied, with the two-reader barrier scenario.
4. **M4:** applied in all three rows, with a scenario.
5. **M5:** applied in D1 and the app-shell delta.
6. **M6:** applied, with both scenarios and the returned revision.
7. **M7:** applied in D2.
8. **M8:** applied.
9. **M9:** replaced by the `no-store` transport. Accepted; the original edit is withdrawn.
10. **ADR 0006 audit rule:** applied.
11. **M10:** applied.

CHANGES_APPLIED: yes

## Rebuttals

- **M9:** the author declined the disk-cache exception and proposed a `no-store` portrait transport instead, with a scenario (`design.md:73`, `specs/groups-and-capabilities/spec.md:171-173`). **Accepted by reviewer.** It fixes the problem without weakening ADR 0006.
- **M1 to M8, M10 and the ADR 0006 audit rule:** fixed, as cited above. No rebuttal was offered.