Both fixes are checked against the worktree, and the complete round 7 review follows.

# Review

## Metadata

- **Round:** 7 (recheck of round 6's M1 and M2 only)
- **Prior round:** Round 6, PR feedback round 1: `APPROVE_WITH_CHANGES`, `CHANGES_APPLIED: no`, with M1 and M2 open.
- **Reviewer:** Claude Opus 5.5 (`claude-opus-5-5`), read-only tools
- **Reviewed:**
  - **Change files:** `openspec/changes/account-and-characters/review.md` (round 6, as data) and D7 in `openspec/changes/account-and-characters/design.md`.
  - **App code:**
    - In `app/lib/esi_sso/logic/`: `sign_in.dart`, `character_access.dart`, and the relevant parts of `account.dart` and `session_gate.dart`
    - In `app/lib/esi_sso/ui/`: `character_membership.dart`, `character_unlink_dialog.dart`, and the callers in `member_roster_panel.dart` and `account_page.dart`
    - `app/lib/esi_sso/data/session_credential.dart` and `app/lib/shell/logic/session_actions.dart`
  - **Tests:**
    - `app/test/shell/character_menu_test.dart`
    - `app/test/esi_sso/character_access_notifier_test.dart`
    - `app/test/esi_sso/write_outcome_test.dart`
    - The removal cases in `app/test/esi_sso/character_actions_test.dart`
    - The support files `gate_support.dart` and `test_sessions.dart`
  - **Limits:** I read the code and tests but ran no tests, analysis, builds or OpenSpec validation. I did not review other worktree edits, including the `app-shell` and `app-command-palette` deltas.

## Findings

### Critical (blocking)

None.

### Moderate

None open. Both round 6 findings are resolved.

**M1. Account removal during an unsettled web approval: resolved.**

- **Shared rule:** `accountBusyProvider` is true while a connected tab's sign-in flow is starting or holds any attempt, shown or hidden (`app/lib/shell/logic/session_actions.dart:12-23`).
- **Button:** Remove from account is disabled while that rule is true (`app/lib/esi_sso/ui/character_membership.dart:173-181`).
- **Final confirmation:** The confirm button watches the same rule (`app/lib/esi_sso/ui/character_unlink_dialog.dart:212`). `_send` reads it again before it calls `unlink` (line 123), so neither the membership request nor a local deletion can start.
- **Other entry point:** The legacy list opens the same dialog, so it gets the same final check (`app/lib/esi_sso/ui/member_roster_panel.dart:115-120`).
- **Design:** D7 now names Remove from account among the actions unavailable until settlement or expiry (`design.md:134`).
- **Test of the user path:** The test presses Add, continues to EVE, cancels and opens an alt's details. Remove from account is disabled, then enabled after a late `notLinked` result settles the attempt (`app/test/shell/character_menu_test.dart:234-271`).

**M2. Late permission result after sign-out: resolved.**

- **Fix:** After the permission callback returns, `_settleWrite` runs `checkViewer()` when the attempt's recorded session differs from the shown one (`app/lib/esi_sso/logic/sign_in.dart:626-635`). A signed-out tab therefore adopts the browser's new session on the same focus.
- **Test of the user path:** The new test starts through `CharacterAccessNotifier.allowWeb`, so it uses the real `onPermission` callback that the round 6 test missed. It cancels, signs out, installs a replacement session and returns `notGranted`. One check adopts "Next pilot", clears the attempt and leaves no notice, details or result (`app/test/esi_sso/character_access_notifier_test.dart:238-259`).
- **Trigger used:** The test calls `signIn.check()` directly. Window focus calls the same method (`sign_in.dart:317`), so this covers the required logic.

**Permission results stay bound to the session that started them.**

- **Original session captured:** `allowWeb` records the acting session in its operation. The callback returns at once unless the current origin and credential still match (`app/lib/esi_sso/logic/character_access.dart:172-175,498-499`). For web tabs, the credential is compared by session reference.
- **Order is safe:** The callback runs before the replacement is adopted, and `_settleWrite` then returns without creating a notice. The old result cannot be applied to the new session.
- **Changes during settlement:** `_settle` checks the original session again after reloading the viewer and before changing membership or view state (`character_access.dart:311-333`).
- **Replacement already shown:** An attempt from another session is parked. Its result is still read, but it does not block the new session's controls (`sign_in.dart:397-409`).
- **Same session:** When the recorded session is still shown, the new viewer check is skipped and existing behavior is unchanged.

### Suggestions

- **S1. Test the final confirmation check directly.** The M1 test covers the details button, but no test I read makes an approval pending while the removal dialog is open. A small widget test could do this and assert that no removal request is sent. The code is correct by inspection, and round 6 did not require this test.

### Decision history

- **Design approval:** On 2026-12-13 the owner approved the design ("Yes, approve it") and chose direct EVE pictures ("Straight from EVE").
- **Sign-out after Cancel:** The owner chose immediate sign-out on the web. The hidden attempt stays bound to its original session, and competing changes wait for it to settle or expire. Both fixes follow that choice.
- **Earlier rounds:** Round 5 closed round 4's fixes with nothing open. Round 6 reviewed the later amendments and left only M1 and M2 as required changes.
- **Round 6 suggestions:** S1 (older sign-out scenarios) and S2 (whether Make main should wait) were optional and outside this recheck. This round does not decide either one.

## Verdict

Both required changes from round 6 are in the worktree, and each has a test that follows the reported user path. No new owner decision is needed.

VERDICT: APPROVE_WITH_CHANGES

## Required Changes

These are round 6's items. Both are applied and rechecked, and nothing is outstanding.

1. **M1, block account removal while a web approval is unsettled.** Applied in the details button, the final confirmation, D7 and `app/test/shell/character_menu_test.dart`.
2. **M2, check the viewer after a late permission result from an ended session.** Applied in `_settleWrite` and covered through `CharacterAccessNotifier.allowWeb`.

CHANGES_APPLIED: yes

## Rebuttals

None. The author's fixes for M1 and M2 are accepted by the reviewer.