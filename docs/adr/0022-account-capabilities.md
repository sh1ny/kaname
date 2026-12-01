# 0022. Account capabilities

- Status: accepted (item 222, event `e6135`).
- Supersedes: [ADR 0018](0018-scoped-static-data-administration.md).
- Qualifies: [ADR 0020](0020-character-ownership-and-account-data.md) and [ADR 0021](0021-member-state-authority.md).
- Chosen by: owner for access policy and bootstrap; Ormy for the delegated implementation decisions in `groups-and-capabilities`.

## Decision

Compiled-in modules declare the capabilities they protect. A single server check uses the exact live signing session and the account's current grants in one Postgres snapshot. A client claim, roster reply or Serverpod scope cannot grant a capability. Refuse work if authority cannot be confirmed. Apply row privacy and character ESI rules separately; a module capability never grants another account's records or extends a character's ESI authority.

An account gets ordinary capabilities from its current derived state and its active manual groups. `member` and `guest` grant only what the operator sets at startup. `none` has no implicit grant. Group administrators control group definitions and grants. A delegated group manager can read their group's members and add or remove members, but cannot edit privileges or delegate that power. Archiving a group removes its grants, members and managers in the same commit.

On an eligible ordinary verified sign-in, a deployment-listed signing character can claim the protected Administrators group once. The initial assignment and the sign-in commit together. The protected group grants access management, static-data administration and ESI route totals. State and ordinary groups may grant static-data administration, but they cannot grant access management or route totals. Appoint a second active account before removing the first. A removal must leave an active administrator. A verified transfer is never blocked by that rule: it may leave the installation with no active administrator. No automatic reset or repeat claim is available.

Group assignments belong to the stable Kaname account and reference it through restrictive foreign keys. A transfer never carries an assignment to the new owner's account. A singleton account with assignments cannot be absorbed. After archive removes those assignments, ordinary absorption rules apply.

## Consequences

A grant or revocation takes effect on the next admission after it commits, including for a session that signed in before the change. Revocation does not cancel already admitted work. Static-data status, operation and report reads stay public. This change adds no smart groups, EVE role tokens, authority over organisation data or bootstrap reset.
