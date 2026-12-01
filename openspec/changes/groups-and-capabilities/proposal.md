# Groups and capabilities

## Why

M3 needs one server-side decision for module permissions. Today the static-data controls depend on the character that signed in. This change adds grants from account state and groups, and makes static-data administration a module permission. The owner's local-stack walk stays at M3 close so the owner can verify sign-in, affiliation, and a live grant and revocation together.

## What Changes

- Let compiled-in modules declare capabilities. Compute effective account grants on the server from the current member state and explicit group membership. Check the exact live signing session and enforce module permissions through one server check. Add an architecture test for bypasses.
- Let access administrators manage manual groups and their grants. A delegated group manager can add or remove members of their assigned groups, but cannot change grants or delegate management.
- Move Update now, Roll back and auto-update to the static-data administration capability. Status, operation progress and report reads stay public. The configured CCP character IDs can establish the first administrator once; they do not remain a source of authority. ESI grants, opt-ins and holder authority stay with the signing character.
- Move the ESI call-log route totals off the interim scope. Only the protected Administrators group grants the new totals capability. The privacy rules for those totals and for individual receipts stay unchanged.
- Add connected access management under Settings. Use a target's Kaname account ID, supplied by that account, rather than listing all accounts on the install. Keep smart groups in M6, role tokens in M5, and organisation sharing and consent in M4. Solo mode is unchanged.

## Capabilities

### New Capabilities

- `groups-and-capabilities`: compiled-in declarations, effective grants, manual groups, delegated membership management and first administrator setup.

### Modified Capabilities

- `esi-sso`: keep character-specific ESI authority and remove the interim administrator scope.
- `static-data-admin`: require the static-data administration capability for mutations and preserve public reads.
- `static-data-settings`: show mutation controls from current capability information rather than an administrator scope.
- `esi-call-log`: require the protected route-totals capability instead of the interim admin scope.
- `member-accounts`: let the viewer obtain their own account ID for explicit group assignment. Keep durable access assignments with the original account when a character moves.
- `member-states`: distinguish derived state from deployment policy that grants capabilities to a state.

## Impact

Server capability checks, Postgres migrations, connected Settings and deployment configuration. Existing bearer sessions keep their signers. No new CCP registration, scopes or secrets.

## Decision Making

DECISION_MAKING: all
Source: setting

### S1. State grants

- Choice: Configure grants at deployment and apply them on restart, alongside member-state rules. Default to no state grants. Only member and guest can give implicit grants. An account with state none receives no implicit grant but can receive an explicit group grant.
- Rejected: Edit state grants in the app now; forbid explicit group grants to all accounts without state.
- Reversal cost: Medium.
- Important: yes (operator contract and grant behavior).
- Chosen by: user (item 222, event `e6023`), “Yes, config at restart (recommended)”.

### S2. Delegated groups

- Choice: Access administrators configure manual groups, grants and delegation. Managers can add and remove members only in groups assigned to them. They cannot change grants or delegation or manage the protected administrator group. Delegating membership trusts the manager to assign that group's existing permissions.
- Rejected: Let a manager edit grants and delegate within a grant ceiling.
- Reversal cost: Medium.
- Important: yes (grant authority).
- Chosen by: user (item 222, event `e6023`), “Yes, members only (recommended)”.

### S3. First administrator

- Choice: The first eligible ordinary CCP sign-in from `KANAME_ESI_SSO_ADMIN_CHARACTERS` claims a persistent, account-bound grant for this database once. It grants access and static-data administration. Removing the environment entry after the claim leaves the recorded grant intact. Later sign-ins, including a transferred character's sign-in to a new account, cannot claim it again. Administrators can hand over authority explicitly.
- Rejected: Keep every configured character as a permanent administrator, which conflicts with the M3 roadmap.
- Reversal cost: High after installs have assigned authority.
- Important: yes (upgrade and administrative authority).
- Chosen by: user (item 222, event `e6023`), “Yes, one-time claim (recommended)”.

### S4. Owner walk

- Choice: Add a small connected access-management page under Settings. Use exact account IDs instead of an install-wide account directory. For the live walk, use the static-data auto-update switch to demonstrate grant and revocation without starting an import. Keep the live walk at M3 close.
- Rejected: Require privileged RPC calls and deployment instructions without a group editor in the app.
- Reversal cost: Low.
- Important: yes (member-facing Settings and M3 acceptance).
- Chosen by: user (item 222, event `e6023`), “Yes, a Settings page (recommended)”.

### S5. ESI route totals

- Choice: Give route totals a separate module-declared capability reserved to the protected Administrators group. A grant for static-data administration never grants route totals. Keep individual receipt scope, contributor thresholds and release windows unchanged.
- Rejected: Allow ordinary groups or member-state rules to grant route totals, which would widen access to diagnostics.
- Reversal cost: Medium.
- Important: yes (access to aggregate diagnostics).
- Chosen by: user (item 222, event `e6053`), "Admins only (recommended)".

## Branch gate

Orca created `feat/groups-and-capabilities` before the branch gate ran. The dispatch directed a manual check if the gate refused the worktree. The checksum-verified Specwright 0.39.1 binary and licence notice were installed only in this worktree. The binary reported interface 3 and a clean checkout. OpenSpec resolved to the same checkout. The branch matched freshly fetched `origin/main` at `3e65a3e`, which contained all four M3 prerequisite archives. Local `main` lagged; neither main ref contained this change's archive. No branch was switched or recreated.

## Release Notes

Kaname now checks permissions from the signed-in account's current groups and member state.

### Added

- Access administrators can grant module permissions through manual groups and delegate each group's membership management. Install operators can also configure grants from member state.

### Changed

- Static-data updates, rollback and auto-update use the live account capability. Configured EVE characters can establish the first administrator once. Static-data reads stay public.
- Only access administrators can read ESI route totals. Access to individual ESI receipts is unchanged.
- Archiving an ordinary group removes its permissions, members and managers.
