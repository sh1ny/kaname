# Member states

## Why

M3 needs a member state that changes when a character's corporation or alliance changes, and an account state that reflects all its linked characters. This change tests that behavior with fake CCP responses. The owner's local-stack check stays at M3 close because it also proves granting and removing a group capability.

## What Changes

- Let the install administrator configure affiliation rules at deployment and apply them on server restart. Resolve exact corporation rules before exact alliance rules, then the optional in-tree rule. Unmatched characters have no state. Only an in-tree character can be a member. An outside character can be a guest only by an explicit match.
- Derive account state from its strongest linked, unblocked character in the order member, guest, none. Neither main selection nor the signing character affects the result.
- Show the account state and each character's corporation and alliance in the existing connected ESI Settings roster. Do not add a new screen or show another account's roster.
- Leave ESI lookup cadence, sign-in, character transfer, token holders, groups, capability checks, organisation sharing and solo mode unchanged.

## Capabilities

### New Capabilities

- `member-states`: deploy-time affiliation rules and server-derived character and account states.

### Modified Capabilities

- `member-accounts`: show the derived account state and own character affiliation in connected Settings.
- `org-affiliation`: allow the existing account roster to deliver its own characters' observations under the viewer's privacy scope.

## Impact

Deployment configuration, the server's account roster and member-state reader, and connected ESI Settings on web and native. No new ESI calls or CCP scopes.

## Decision Making

DECISION_MAKING: all
Source: setting

### S1. Admin rule management

- Choice: Deployment configuration applied at startup, like `KANAME_ORG_TREE`.
- Rejected: A live editor with persisted rules, which would need an administrator permission model before `groups-and-capabilities`.
- Reversal cost: Medium.
- Important: yes (operator contract).
- Chosen by: user.

### S2. Rule matching and defaults

- Choice: Opt in to state assignment. Exact corporation overrides exact alliance, then an optional in-tree rule applies. Default to none. Only an in-tree character can be a member; an outside character can be a guest only through an explicit match.
- Rejected: Automatically make all in-tree characters members before the administrator enables a rule.
- Reversal cost: Medium.
- Important: yes (state behavior and future consumers).
- Chosen by: user.

### S3. Account state

- Choice: Take the strongest state across all linked, unblocked characters: member, guest, none. Ignore which character is main or signed in.
- Rejected: Use the main character's state, which ignores a qualifying alt and can change when only the main designation changes.
- Reversal cost: Medium.
- Important: yes (derived account state and future consumers).
- Chosen by: user.

### S4. Member view

- Choice: Show the account state and each character's corporation and alliance in the existing connected ESI Settings roster. Add no screen.
- Rejected: Ship only a server read and defer the display needed for the M3 local-stack check.
- Reversal cost: Low.
- Important: yes (member-facing Settings and M3 acceptance).
- Chosen by: user.

## Branch gate

Orca created `feat/member-states` before the gate ran. The owner-authorized manual check used the checksum-verified, worktree-local Specwright 0.39.1 binary, interface 3. OpenSpec resolved to this worktree. The worktree was clean, and neither local `main` nor freshly fetched `origin/main` contained a `member-states` archive. The existing branch fast-forwarded from local `main` at `de89577` to the fetched `origin/main` tip at `3cf2a77` before scaffolding. Both main refs contained the three prerequisite archives.
