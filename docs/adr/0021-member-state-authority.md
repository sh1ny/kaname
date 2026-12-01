# 0021. Member-state authority

- Status: accepted (2026-11-29)
- Date: 2026-11-29
- Supersedes: none.
- Chosen by: owner (`member-states`, item 145).

## Context

Administrators classify CCP affiliation as member, guest or none. An account can have characters in different organisations. A change to affiliation or a transfer must not leave a second copy of the account state granting stale authority.

## Decision

Postgres derives state on read using the startup policy, the stored public affiliation observations, and the account's current links. Only unblocked linked characters contribute. The account takes the strongest state, member before guest before none, independently of main selection, sign-in character and roster page. Do not store the derived result or copy it into a session claim. Later capability checks use the server read, not a roster response.

A failed, omitted or superseded reply does not replace the observation. A verified owner transfer changes the account link, not public affiliation. A transferred character cannot contribute to the old account after detachment. Its latest accepted observation can contribute to the new account once ordinary sign-in attaches it there.

The own-account roster reads its full account state and the visible affiliations in the same exact-session snapshot. The resulting state is for display, not a client grant. State does not change sign-in eligibility, token holders or ESI scopes. [ADR 0022](0022-account-capabilities.md) defines how selected member states grant module capabilities. Cross-account sharing is a separate change.

## Consequences

A new read after a committed affiliation change or detachment reflects that change. During an ESI outage, the last accepted observation remains in use. Settings shows its observation time. An unavailable database read is not a state of none.
