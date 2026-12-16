# 0025. Finding people for group assignments

- Status: accepted (owner approved `corp-groups-access`, 2026-12-15).
- Qualifies [ADR 0006](0006-privacy-in-the-data-access-layer.md), [ADR 0021](0021-member-state-authority.md) and [ADR 0022](0022-account-capabilities.md) for assignment reads only.
- Chosen by: owner for account-wide assignment, discovery limits and the disclosure risks below.

## Decision

Find a person by a registered character on this installation. The assignment belongs to the account, not to the character. Store the character used to add the person. A transfer never carries the assignment to another account. Never guess which character an older assignment used.

The server checks the exact session, active group and assignment role before returning any names. An access administrator can search from three characters at the start of any word. Return up to five matches with portraits, main characters and member states. Distinguish identical names by position among all characters with that exact name. Never include affiliation, an account number or a total for the whole query.

A delegated manager can search only for members of a group they manage. Require the exact name, ignoring case. Refuse ambiguous matches without a count. Return only the matching name and portrait, membership in this group and the means to act on that result. In the member list, show the recorded character only while it belongs to the assigned account. Otherwise show an unnamed member without a reason. Number repeated names within the authorized list only.

Allow 30 searches in any 60 seconds per searching account, across groups, roles and devices. Keep the admission times, not the queries or results. Do not log searches or save another person's data on the device. Keep portraits in the current view only, outside the browser and shared image caches.

## Consequences

An administrator can discover who is registered. A manager can sometimes infer that two characters share an account: if the only member appears as one character and a search for another says they are already a member, the two names identify the same account. The owner accepted both risks. Copying account numbers instead would make pilots exchange identifiers and leave managers unable to recognize the people they manage.

No other caller inherits this exception. The own-account roster stays private. `privacy-scope` takes over these reads without widening them. Assignment views are not audited until `member-consent` introduces the view audit. Neither an assignment nor a search grants permission to read EVE data.
