# Review

## Metadata

- **Round:** 3
- **Prior round:** Round 2 was APPROVE_WITH_CHANGES: no Critical, three Moderate, six required edits and four suggestions.
- **Reviewer:** cross-model CLI (Claude CLI, claude-opus-5-5)
- **Reviewed:**
  - **Artifacts:** `proposal.md`, `design.md`, the `esi-sso`, `native-session` and `web-session` deltas, and the round 2 `review.md`, all in full. The installed schema and review template.
  - **Architecture and ADRs:** `openspec/architecture.md` and ADR 0023 in full. The other ADRs only through the architecture table this round.
  - **Specs:** the relevant ranges of `web-session`, `member-accounts` and `self-host-stack`, plus a text search across all in-force specs for rules on disabled sign-in and 404 replies.
  - **Server and deployment sources:** `sso_route.dart` (dispatch, disabled handler, begin, callback, completion, viewer, sign-out and slot removal), the uses of `disabledMiddleware` in `server_sso.dart`, `deploy/Caddyfile`.
  - **App sources:** the relevant ranges of `connected_account.dart`, `account.dart`, `gate_page.dart` and `device_store.dart`, and `router.dart` in full.
  - **Not checked:** citations outside these ranges were not reopened this round. External links, third-party plugin behaviour and phone browsers were not checked. No commands or tests were run.

### Round 2 required edits

All six are present in the current files and match the requested text or its exact meaning.

| # | Edit | Disposition |
|---|---|---|
| 1 | D7 Tab order without access includes Return | Confirmed, `design.md:185`. The added citations support it: `gate_page.dart:350-360` and `openspec/specs/web-session/spec.md:592-595`. |
| 2 | D7 `http://localhost` controls include Return | Confirmed, `design.md:187` |
| 3 | Both `native-session` scenarios include any eligible Return action | Confirmed, `specs/native-session/spec.md:45,68` |
| 4 | Proposal's additional states include Return | Confirmed, `proposal.md:39` |
| 5 | C18 keeps the return out of the router | Confirmed, `design.md:248`. The destination requirement now states the rule at `specs/native-session/spec.md:198`. |
| 6 | D3 redirect citation | Confirmed, `design.md:85`. `connected_account.dart:1235-1244` disables redirects and `:1264-1267` discards a 3xx reply. |

### Round 2 suggestions

All four were adopted, with matching delta scenarios. They are consistent with the rest of the design.

| # | Edit | Result of the check |
|---|---|---|
| S1 | Revoke an issued but unadopted credential | `design.md:129`, `specs/native-session/spec.md:217-220`. One bounded attempt at the original server, never for an adopted credential, and it does not block a new start. The existing sign-out route accepts the exact bearer (`sso_route.dart:1581-1586`). The remaining case, a lost reply or failed revocation, is stated. |
| S2 | Disabled sign-in reports unavailable | `design.md:105`, `specs/native-session/spec.md:136-140`. The cited handler does return 404 for every SSO path (`sso_route.dart:209-214`). Only the exact probe changes to 503, so the in-force rule that a disabled callback fails without reflecting its parameters still holds (`openspec/specs/self-host-stack/spec.md:95-97`). |
| S3 | Sign-out when neither local store accepts a change | `design.md:73,249`, `specs/native-session/spec.md:108-111`. The ordinary sign-out scenario is now limited to a writable eligibility record, so the two scenarios do not conflict. The restart limit is stated as a deliberate gap with one destination, ADR 0026. |
| S4 | Focus returns to the initiating control | `specs/native-session/spec.md:150`, which now agrees with the accessibility requirement at `:274`. |

## Findings

### Critical (blocking)

None.

### Moderate

None open. Round 2 findings M1, M2 and M3 are fixed.

### Suggestions

None.

## Verdict

The six required edits are applied, and the four further edits introduce no contradiction with the revised design, the deltas or the in-force rules checked. The owner's acceptance of the same-device risk on 2026-12-16 is recorded consistently in `proposal.md:49`, `design.md:139` and `design.md:396`. This verdict covers the current contents, including those four edits.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

These are the round 2 changes, all confirmed as applied. No new change is required.

1. Applied: `design.md` D7, "Without access" bullet, includes Return in the Tab order.
2. Applied: `design.md` D7, ordinary `http://localhost` bullet, names Check again, Sign out and any eligible Return.
3. Applied: `specs/native-session/spec.md`, "An unsaved pilot has no access" and "Local development is explicit", include any eligible Return action.
4. Applied: `proposal.md`, "Additional states for review", keeps any eligible Return action ahead of the warning.
5. Applied: `design.md` Carried constraints, C18.
6. Applied: `design.md` D3, corrected redirect citation.

CHANGES_APPLIED: yes

## Rebuttals

None. Every round 2 finding was fixed rather than rebutted.