# Proposal

## Why

Today a pilot has to send an account ID to someone who can assign it, and that person has to check a masked row. M4 change 7 finishes the Settings split: pilots find people by character name, the rail shows Corp only to people who can use it, and Settings holds personal pages. Tests cover these exit criteria. The owner checks that static data is under Admin and groups under Corp at M4 close, as part of the same local installation walkthrough as sign-in and sharing.

## What Changes

- Move Groups and access to Corp. Old links still work. Describe rights as actions and keep Admin separate.
- Let access administrators find registered characters by name, see each account's main and member state, and assign the whole account. Limit delegated managers to exact names and their own groups.
- Remember the character used to add each person. Keep existing assignments even when there is no name to show. Refuse an Add if the match changed accounts.
- Remove Copy account ID and the masked assignment controls together. A signed-in pilot without access can check again without signing in again.
- **BREAKING**: retire the group management calls that accept or return account numbers and replace the combined name and rights edit. Update the app and server together to manage groups.

## Capabilities

### New Capabilities

- `app-corp`: enter Corp, manage groups and rights, find people, confirm changes and check uncertain results.

### Modified Capabilities

- `groups-and-capabilities`: authorize each group operation, limit searches and disclosures, preserve account assignments and protect administrators.
- `app-shell`: gate Corp, move the destination and preserve old links.
- `app-settings`: remove the Corp section and its access check.
- `app-admin`: keep delegation separate from Admin access.
- `app-command-palette`: list the authorized Corp page once, including for old search terms.
- `member-accounts`: retire the account ID exchange. Keep the roster private while permitting the admin assignment view to show another account's member state, never its affiliation.
- `member-states`: keep the access explanation and retry without the copy action.
- `web-session`: name only Corp at sign-in and let a pilot without access check again.

## Impact

The change affects the Flutter shell, access and account pages, the Serverpod access endpoint and generated client, Postgres assignments, and operator instructions. It needs a migration. It neither requests EVE permissions nor adds a public directory.

Branch gate: the workspace already had `feat/corp-groups-access`. Before creating this change, the manual check found a clean tree, no active or archived change of this name, and HEAD, main and freshly fetched origin/main at `e6bc565`. The workspace-local Specwright binary matched the published checksum for 0.39.1 and reported interface 3.

### Review scope

The review covers the behavior this change adds or changes for real users and callers. That includes capabilities, who can search, which people each role can see, session changes, revoked access and data from EVE. Extra safeguards against hypothetical misuse of internal APIs by our own code are advisory.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: Ship one change to group management

- **Choice:** One PR and one cutover. Ship only Groups and access under Corp. Keep the device list issue #77 separate. Leave native sign-in return, general privacy controls, sharing and consent to their roadmap changes. Exclude organisation and rule editing, group purpose, history and other Corp pages.
- **Rejected:** A server-first release would leave the current app without working assignment controls. Unshipped pages would give the rail destinations nobody can use.
- **Reversal cost:** medium
- **Important:** yes, changes what users see.
- **Chosen by:** user (owner)

### S2: Find a character and assign the account

- **Choice:** Remove ID exchange, including for pilots without access. An access admin can see the main and state. A group manager sees only the matched name and portrait and later the character used to add that member, even if it was an alt.
- **Rejected:** Assigning one character would change who gets access. Showing the main to a manager could reveal a private link between characters.
- **Consequence accepted by the owner on 2026-12-15:** A manager can infer that two names belong to one account. If the list shows just one member, X, and searching for Y says the person is already a member, X and Y share an account. Removing X and looking up Y again can confirm that link in a larger group. Hiding the main and alt labels does not prevent this.
- **Reversal cost:** high
- **Important:** yes, binds stored data and limits on disclosure.
- **Chosen by:** user (owner)

### S3: Limit who can look people up

- **Choice:** An admin gets up to five suggestions from three letters and chooses between identical names by main and portrait. A manager gets at most one exact match, ignoring case, and cannot choose between accounts. No totals or next page. Allow 30 searches in any 60 seconds per searching account across groups, roles and devices. The owner accepts that an admin can discover who is registered by trying letters.
- **Rejected:** Fifteen searches would interrupt admins typing several names. Refusing every duplicate would prevent admins from picking a person they can identify.
- **Reversal cost:** medium
- **Important:** yes, changes what users see and binds the later privacy scope.
- **Chosen by:** user (owner)

### S4: Replace the old assignment calls

- **Choice:** Retire the old calls. Keep old page addresses. Tell authorized viewers when group management needs a server update, separately from a failed access check.
- **Rejected:** Accepting account numbers would bypass search checks. A partial client showing group names alone would still require an upgrade to act.
- **Reversal cost:** high
- **Important:** yes, changes the client contract.
- **Chosen by:** agent (Ormy)

### S5: Keep changes and warnings specific

- **Choice:** Match admin searches at the start of any word. Reserve group names ignoring case, keep existing duplicates and save names separately from rights. Offer Undo only for a member or manager this press added. Confirm administrator changes and every ordinary removal. Describe what the group gives without promising which other rights end. Only admins learn when an account has no characters. Let pilots check newly granted access.
- **Rejected:** Replacing name and rights together loses concurrent edits. Undo on an existing row could revoke someone else's work. Predicting every loss requires a second policy calculation. Explaining missing names to managers would disclose account changes.
- **Reversal cost:** medium
- **Important:** yes, changes what users see.
- **Chosen by:** agent (Ormy)

### S6: Distinguish shared names in each context

- **Choice:** Number identical names for sighted and screen-reader users. In admin search count all registered characters with that exact name, even beyond the result limit. In a list count only its visible names across all pages. Repeat the selected label in the question. A manager's search reports ambiguity without a count.
- **Rejected:** Portraits alone cannot distinguish spoken choices. Counting other registered characters in a manager's list would reveal information outside that group.
- **Reversal cost:** medium
- **Important:** yes, changes what users see.
- **Chosen by:** agent (designer and Ormy). The owner approved the labels with the design on 2026-12-15.
