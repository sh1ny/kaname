# Proposal

## Why

A pilot can sign in as any linked character but must switch sign-ins to manage an alt's EVE permissions. The server currently uses the signer for both account access and the EVE request. Those roles need to be separate.

## What Changes

- **BREAKING** Replace signer-only EVE authority with checks on both the live session and the selected character. Sign-in and linking still ask for identity only.
- Open permissions, reading controls and Read skills from the existing Settings roster. Check control before unlinking. Offer to erase saved access when possible. Keep the assignment even when the original computer erases its permission. An unconfirmed move permits unlink without any promise of removing access.
- Clear the in-memory Skills result on removal or loss of authority. Keep the existing seven-day read window and pruning rules for call metadata. A receipt contains no Skills result.
- Move reading for an alt between the server and a connected desktop without moving credentials. Clear the server’s saved consent when the handover commits, including on upgrade for confirmed handovers only. Keep interrupted moves recoverable.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `esi-sso`: target-bound approval, removal, reading and desktop handoff.
- `member-accounts`: character details, unlink choices and direct moves between accounts.
- `esi-call-log`: attribute each call to the character whose grant served it.
- `web-session`: report and reconcile a target-specific approval under the initiating session.

## Impact

Changes the identity schema, authenticated routes, unlink contract, server and desktop vault operations, connected app state and localized Settings. Record ADR 0024 and update the architecture index. The menu, palette command and account page follow in `account-and-characters`. No change to native session persistence, Admin, sharing or consent policy.

Orca holds `main` in another worktree. I checked both worktrees were clean, local and fetched main matched the PR #76 merge `104cae7`, and there was no matching branch or archive. I created `feat/account-character-authority` from that tip and verified the base before scaffolding with the pinned workflow.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: One sign-in, separate EVE authority

- **Choice:** Use the selected linked character's own grant, policy and assignment for Skills. Require fresh EVE proof as that character and owner to grant or renew. Attribute the read to the target.
- **Rejected:** Switching sign-ins to manage an alt. The session identifies the account, not the subject of every read.
- **Reversal cost:** high.
- **Important:** yes, binds future reads.
- **Chosen by:** user (item 389, 2026-12-13).

### S2: Remove access in Kaname

- **Choice:** Remove saved server access without new EVE proof, even for a required permission or a blocked character. Erase consent and the credential, stop new reads and reject older approvals. Do not send EVE a revocation request.
- **Rejected:** Turning off optional consent alone. Required grants would remain usable.
- **Reversal cost:** high.
- **Important:** yes, changes access.
- **Chosen by:** user (item 389, 2026-12-13).

### S3: Ask at unlink

- **Choice:** Let the pilot choose whether to erase the character's EVE permissions when unlinking. Undo after adding an alt always keeps them. A direct, eligible move from a one-character account also preserves server permissions. The receiving account manages them.
- **Rejected:** Always keeping or always erasing permissions on ordinary unlink. Neither gives the pilot a choice.
- **Reversal cost:** high.
- **Important:** yes, deletion needs fresh approval to reverse.
- **Chosen by:** user (item 389, 2026-12-13).

### S4: Keep the original computer in control

- **Choice:** Allow desktop moves for alts with source parking, original proof, fresh destination approval and recovery. No phone or browser takeover and no lost-computer reset before M7.
- **Rejected:** Recovering by timeout or sign-in. Neither proves the old reader stopped.
- **Reversal cost:** high.
- **Important:** yes, binds durable assignments.
- **Chosen by:** user (item 389, 2026-12-13).

### S5: Approved Settings flow

- **Choice:** Use the approved per-character details and approval flow. Only the initiating app may name a mistaken approval by another character on the same account. The EVE tab sends the pilot back to Kaname without a name. Otherwise say “another character”.
- **Rejected:** Naming every character returned by EVE. It could identify someone outside this account.
- **Reversal cost:** medium.
- **Important:** yes, controls disclosure.
- **Chosen by:** user (item 389, 2026-12-13). Ormy specified the unnamed callback and the separate wording in the initiating app.

### S6: Start unlink with removal selected

- **Choice:** Start the confirmation with removal selected. Explain that another computer keeps its permission. The original computer stays in control after unlink, so offer the chance to cancel and give reading back first. When a move is unresolved on this computer, allow unlink without a permission choice and warn that access may stay. Otherwise, when parking is known, removal can still erase remaining server access.
- **Rejected:** Starting unchecked could leave an unmanaged grant. Blocking unlink on an uncertain move could prevent removal of the character indefinitely.
- **Reversal cost:** low.
- **Important:** yes, changes the default.
- **Chosen by:** agent (Ormy, for the owner to see at design approval).

### S7: Skills in the existing roster

- **Choice:** Ship only Skills and Read skills. One local approval uses the native browser return without a typed code. Native clients still use a code when granting access to the server. Keep successful results and their time only in memory for the same character and session.
- **Rejected:** Adding unshipped permissions or saving private results to disk. Neither is needed for this read.
- **Reversal cost:** medium.
- **Important:** yes, sets the app boundary.
- **Chosen by:** agent (Ormy).

### S8: Restrict changes to the controller

- **Choice:** Allow removal even without usable permission rules. Offer Remove for remaining server access during parking and for consent alone. Clear server consent when the computer takes control. Apply the same cleanup to existing confirmed handovers, never to unfinished moves or characters under server control. Only the original computer can erase local permissions. Keep the proof and assignment when it does. A blocked server target cannot be released. A local block alone does not prevent Return. Elsewhere report control, not remote activity.
- **Rejected:** Treating removal as Return could release an assignment without proof of parking. Retaining server consent after handover would give the pilot a second record to manage even though returning control needs fresh approval.
- **Reversal cost:** high.
- **Important:** yes, binds desktop recovery.
- **Chosen by:** agent (Ormy).

## Release Notes

One sign-in lets you manage Skills access for each linked character in Settings.

### Changed

- Open **Details** beside any linked character in Settings to see who can read its skills. Manage that character’s permission or continue an interrupted move on the original computer.

- A temporary Skills failure keeps the last successful result and its time for the same character and permission. Changing accounts or losing that permission clears the result.

- Approve Skills on a connected desktop with one trip to EVE. Remove the permission there without giving control back to the server.

- Move Skills reading to the original computer or back to the server for a linked character. Returning control requires a fresh EVE approval before the server reads again.

- Read a linked character's skills without switching sign-ins. Call history shows the character whose permission you used.

- Approve Skills as the selected character on EVE. If you choose a different character, retry the permission request without signing in to Kaname again.

- Removing Skills access stops new server reads and clears the server's copy of the permission and consent. It does not revoke access at EVE or delete existing call history.

- Update the app when the server is upgraded. Unlink now checks the selected character's permissions before asking what to remove. An older app calling the retired unlink operation may sign you out without removing the character. Sign in again with the updated app to check your account.
