# Review

## Metadata

- **Round:** 2
- **Prior round:** round 1, REVISE, with four Critical and six Moderate findings. Same reviewer and model.
- **Reviewer:** Cross-model CLI (OMP, `openai-codex/gpt-6.3-astra`, `omp/19.8.9`, 2026-12-22) for both rounds. Its last verdict was `REVISE`. The verdict below is the user's (USER_OVERRIDE).
- **Reviewed:** `proposal.md`, `design.md`, `tasks.md`, all seven specification deltas, project instructions, current `esi-sso`, `app-shell`, `privacy-scope` and `realtime-bus` specifications, the cited server, permission, vault and app sources, relevant existing tests, `deploy/compose.yaml` and `deploy/README.md`. Read-only design review. No implementation or tests run.

## Findings

### Critical (blocking)

**C1. Fixed.** D8 and tasks 1.3, 1.5 and 1.6 cover `CharacterRead.write`, refresh-discovered transfer, absorption, rollback and publication after commit.

**C2. Not fixed. (a)** The revised Check is truthful, but a failed retry can still produce a false answer through POL23.

Send A from version 3, lose the reply, and let Check read version 3 while A is pending. Press Save policy again. The retry fails before writing, so POL23 says "The policy wasn't saved." The original request then commits version 4. A confirmed failure of the retry proves nothing about the first request.

Keep the qualification about the first request in the retry failure text. Also distinguish an unconfirmed database commit from `unavailable` in D5, as `access_group_store.dart:1175-1186` already does for group edits. Task 2.4 names a lost commit acknowledgement but D5 doesn't specify its reply.

**C3. Fixed.** D3 distinguishes policy drift at the pin from EVE rejection and preserves a verified rotation after exchange. The vault's existing temporary-failure and success paths support both outcomes.

**C4. Fixed.** D2 names the decision transactions, moves the approval and join checks inside them, and defines admission for scheduled reads. Task 3.1 covers changes on both sides of those decisions. The specification wording still needs the qualification below.

**Upgrade: D4 permits restoring revoked access after reopening the site. (b), (c)**

1. Back up the database at step 3 with a live session belonging to an administrator.
2. Complete step 6. Remove that administrator and revoke their session.
3. Follow D4's late rollback procedure, restoring the backup and previous builds.
4. The former administrator's unexpired session and group membership work again. The live capability check now confirms both.

D4 acknowledges this consequence, but acknowledging it doesn't preserve revocation. This is a former administrator using an ordinary session after the operator follows the documented recovery procedure, not an attack by the operator.

The existing guide also says not to restore an older roster under "Upgrading account actions". The desktop-holder safeguard addresses a different risk.

Limit the documented backup rollback to before reopening the site. After reopening, require a corrected build that retains current account and session state. If late rollback with restored authority must remain supported, refer that risk to the owner under rule 4.

### Moderate

**M1. Fixed.** D3 retains the parsed revision and level. Task 3.1 checks pre-upgrade fingerprints at revisions 1 and 37, including Optional with its existing opt-in.

**M2. Not fixed. (a)** D5 now has the right precedence, but the delta's unconditional "A chosen group is not active" scenario still requires refusal of the identical archived-group retry that "Save repeated after a lost reply" requires to succeed. Restrict the former to different content on the current base. Align the Administrators-group result too: the delta says `invalid`, D5 step 6 says `refused`.

**M3. Fixed.** D7 and the privacy delta compare empty and widest audiences at equal levels, preserving the roster's own permission state and pagination fingerprint.

**M4. Fixed.** D8, the failure table, the realtime delta and task 1.3 now agree with the publisher's account-and-class failure handling and cover partial failure.

**M5. Fixed.** The shell delta, D9 and tasks 5.1–5.2 cover policy-only admission, losing the last Corp right and signed-out destination naming.

**M6. Not fixed. (a)** The warning conditions and duplicate labels are specified, but POL19 still says every permission stops and each pilot must approve again. A pilot whose Required permission remains saved through Optional regains it on the return to Required. Also, the group-choice requirement forbids counts while D6 and "Choose groups" require the duplicate-name count. Qualify POL19 by the level the permission was given under, and permit duplicate-name position and count while excluding all people counts.

**The `esi-sso` delta contradicts two revised decision rules. (a)**

- If the startup copy fails, D4 requires the valid setting to keep deciding permissions. "Missing policy or optional opt-in" instead forbids requests whenever no policy is saved. Specify that missing means neither a saved policy nor a valid upgrade fallback. Preserve the desktop's independent local policy.
- Admit a Skills read, change the level to Never while it waits for dispatch, then release it. D2 permits completion, but "Grant differs from the permitted request" still forbids dispatch if the scope became forbidden before use. Say "before admission" for the connected read. Keep rejection of unrequested token scopes unchanged.

**D3's holder comparison needs a narrower definition. (a), (c)**

A refresh can be exchanging a token while a desktop reconciles an unused Take epoch. `sso_sessions.dart:145-183` distinguishes dispatch from mutation, and `sso_handoff.dart`'s `_closeTake` can update `takeClosures` and `lastTakeClosureAt` without changing the grant or holder.

Comparing the entire holder row after that exchange would refuse a valid rotation that main accepts. Specify comparison of the pinned authorization, holder phase and generation, grant fingerprint and scopes, not unrelated Take bookkeeping. Preserve the existing owner and vault generation checks.

### Suggestions

- Move the readable parser fields from task 3.2 ahead of the import implementation in 2.5. The store needs the original revision before it can copy the setting.
- Make D4 step 5 explicit about a failed copy: leave the setting in place and do not proceed on the assumption that version 1 exists. Specify the missing-setting log that the operator is told to look for.
- In task 6.4, update the existing "Managing groups" sentence that says only access administrators and group managers see Corp.
- Task 1.3 says four session-end rows, but its test map now has five.

#### What can we delete?

Delete the late backup rollback as a supported recovery path unless the owner accepts its consequences. Delete the speculative CI timing estimate in D10. The brief does not require either. Keep the upgrade fallback, version history and both stream fixes. No new storage, lock, background job or request identifier is needed for the corrections above.

## Verdict

The reviewer returned `REVISE` in round 2, the second in a row, and did not approve this plan. The findings went to the owner on 2026-12-22. The owner chose to have every finding fixed in the plan and checked by its author, with no further reviewer run, and accepts the plan although the last review verdict was `REVISE`. The coordinator relayed the owner's answer:

> "fix everything and check it yourself, with no further reviewer run. The owner accepts the plan although the last design review verdict was REVISE."

> "Going back to the previous version is supported only while the site is still closed for the upgrade. After it reopens, a fault is repaired with a corrected build. Record the accepted cost: a serious fault found after opening can't be undone quickly."

The two findings that were open as Critical when the owner decided, and how the author closed each:

1. **C2, a false "wasn't saved" after a failed second try.** While an earlier try is unconfirmed, a failed save now says "The policy isn't saved yet. This try failed, but the first one may still arrive." (POL23). D5 gives a lost commit answer its own reply, `unconfirmed`. The scenario "Refused for now" and tasks 2.4 and 6.1 cover both.
2. **Upgrade, restoring the backup after the site has opened brings back removed rights and sessions.** D4 and S7 now support going back only while the site is closed. After that a corrected build repairs a fault. The accepted cost is recorded in D4: a serious fault found after opening can't be undone quickly.

The author checked these edits and the ones listed under Rebuttals against the cited code. No reviewer has checked them.

VERDICT: USER_OVERRIDE

## Required Changes

None from the reviewer beyond the findings above. The pre-ship review still runs on the finished change.

CHANGES_APPLIED: n/a

## Rebuttals

None of the findings was rejected. The author fixed the rest of round 2 as follows:

- **M2:** the scenario "A chosen group is not active" covers only different content on the current version. The Administrators group as a chosen group is `refused` in both the spec and D5.
- **M6:** POL19 speaks of permissions given under another choice. The group choices may show a place among equal names, and never how many members a group has.
- **esi-sso, missing policy:** the scenario now also requires that no valid server setting waits to be copied.
- **esi-sso, forbidden scope:** the scenario now says "before the read is admitted".
- **D3, what is compared after the exchange:** the fields are named, and the bookkeeping of an unfinished handover is left out. Task 3.1 tests it.
- **Suggestions:** the readable revision moved to task 2.2. Step 5 of D4 names the failed copy and the missing setting. Task 6.4 covers "Managing groups". Task 1.3 counts five rows. The CI estimate in D10 stays, because the task brief asks for it.
