# Proposal

## Why

M4 change 5 gives a signed-in pilot one place to add an alt, choose a main, see who reads each character and remove a permission. It advances the chip, problem count and hidden-ID exit criteria. The owner checks the menu-to-permission journey at M4 close, on the same self-host stack as the rest of the milestone. Tests here cover that journey without live EVE approval.

## What Changes

- Open Account and characters from the chip, Settings or search. Move the connected roster and signed-in devices there. Keep the end date on this session and the confirmation for signing out everywhere else.
- Show the main in the chip, the signing character on its card, and the pilot's actual access. Show names, portraits, logos, reading controls and a separate warning when EVE stops accepting a grant.
- Explain EVE's character picker before adding an alt. Offer Undo for each new link. Reuse permission and device safeguards for removal. Report a completed local deletion even when sign-out prevents sending the unlink (#79).
- Copy the account ID without displaying it. Mask group assignment and let an admin find a match among loaded rows before removing one.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `member-accounts`: ordered pages, cards, exact link outcomes, Undo, main, removal, copy and the new home of session controls.
- `member-states`: explain actual contributors and the effect of removing one.
- `groups-and-capabilities`: own memberships and masked assignment review.
- `app-shell`: chip, menu, account destination and renewal problems.
- `app-command-palette`: account page and character actions.
- `web-session`: the no-access gate, starting-tab outcomes and recovery.
- `esi-sso`: renewal evidence and last successful read time.
- `web-build`: permit only public EVE portraits and logos outside the install on the first screen.

## Impact

The server, generated client, session-bound account queries, link and unlink transactions, migration, localized Flutter controls and tests change together. Keep the old RPCs and completion responses for installed clients. The server resolves public organisation names through its ESI scheduler. EVE’s image host can see the pilot’s IP address, the requested character, corporation and alliance IDs and possibly the address of the Kaname install. Send no Kaname credentials. Clarify ADR 0005 and amend `openspec/architecture.md:48` to allow this one direct image exception. Keep application assets local and ESI server-side.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

The owner approved the account page and menu on 2026-12-13. Decisions attributed to Ormy below are the coordinator's, not the owner's. The separate design and build gates still apply.

### S1: One connected account page

- **Choice:** Use the approved menu, cards and device controls. Keep the existing desktop frame without a server. Leave Today, the Settings and Admin split, native return and persistence, privacy, sharing and consent to their own changes.
- **Rejected:** Combining the next changes would make the account work depend on new navigation and login behaviour.
- **Reversal cost:** medium
- **Important:** yes, changes the signed-in frame.
- **Chosen by:** user

### S2: Order and pictures

- **Choice:** Serve 50 characters at a time with the total, main first, then those needing sign-in, then by name. Load portraits and corporation and alliance logos directly from EVE’s image host only, without Kaname credentials. Use initials or tickers while loading and on failure.
- **Rejected:** Sorting only loaded rows can hide a problem on the next page. Omitting web pictures (B) loses part of the layout. Serving them through the install (C) shields the pilot’s address but adds a cache, scheduler work and outgoing traffic. See D4 for sizing.
- **Reversal cost:** medium
- **Important:** yes, binds the server contract and exposes image requests to EVE.
- **Chosen by:** user. The owner approved this design and chose “Straight from EVE” on 2026-12-13. This is the only exception to the connected network rule in ADR 0005 for this change.

### S3: Exact membership actions

- **Choice:** Keep the eligible one-character account exception. Undo a new link without restoring a retired account or deleting permissions. Ordinary removal offers deletion, initially selected, subject to control and approval checks. Omit the deletion claim when a computer might retain access.
- **Rejected:** Refusing all existing links strands pilots who signed in with their alt first. Treating Undo as ordinary removal could erase an existing permission.
- **Reversal cost:** high
- **Important:** yes, affects membership and irreversible changes.
- **Chosen by:** user

### S4: Find without displaying IDs

- **Choice:** Copy only. Find the pasted ID in loaded assignments. Allow removal without a match after a warning, until the next change brings names.
- **Rejected:** Visible IDs expose unrelated accounts. Requiring a match makes it impossible to remove someone who cannot supply an ID.
- **Reversal cost:** low
- **Important:** yes, affects admins and delegated managers.
- **Chosen by:** user

### S5: A changing roster and older installations

- **Choice:** Ormy chose a session-bound snapshot check and restart on change. Settings keeps the entry point. Copy is on the account and no-access pages only. Preserve the older Add flow without Undo only on confirmed old servers. Keep the no-access gate and add copy there, not Add.
- **Rejected:** Merging inconsistent pages loses or repeats characters. Retrying a failed write on a legacy route risks a second change.
- **Reversal cost:** medium
- **Important:** yes, affects upgrades and session boundaries.
- **Chosen by:** agent (Ormy, 2026-12-13)

### S6: What the pilot can act on

- **Choice:** Ormy chose eight active seconds for Undo, with a five-minute server maximum. Count only server renewals in the ordered reply. Qualify known counts until all pages load. Add known local rejections on this computer for loaded assignments, without sending IDs or moving cards. Open renewal directly from a flagged menu row. Name up to three contributors and six active groups. Give counts for the rest.
- **Rejected:** A server deadline of eight seconds can expire before the pilot returns. Sending a list of rejected local grants discloses private information and makes the list depend on local storage.
- **Reversal cost:** medium
- **Important:** yes, changes notices and what the app discloses.
- **Chosen by:** agent (Ormy, 2026-12-13)

### S7: Issues in scope

- **Choice:** Ormy included #79. Keep #74 closed: connected sessions fixed both tab races. Leave #77 separate: returning during a pending device-list read can still require Try again, and bulk sign-out remains available.
- **Rejected:** Carrying device rows between views to avoid a busy response risks showing a previous viewer's sign-ins.
- **Reversal cost:** low
- **Important:** yes, defines sign-out feedback.
- **Chosen by:** agent (Ormy, 2026-12-13)
