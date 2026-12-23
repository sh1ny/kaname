# 0029. Sharing policy versions and permission requests

- Status: accepted (owner approved `sharing-policies`, 2026-12-22).
- Builds on [ADR 0027](0027-privacy-scope-and-data-classes.md). Replaces the server setting `KANAME_ESI_SCOPE_POLICY` as the source of permission requests.
- Chosen by: owner for what a policy does now, the audiences, retention, what a changed Skills level does, who may edit, and the limit on going back after an upgrade. Agent for the storage, the reading points, the save rules and the missing name of the editor, shown to the owner.

## Decision

### One policy, kept as numbered versions

An installation has at most one sharing policy. The table `sharing_policy_version` holds it as versions. The highest number is the current policy. Rows are only added, never changed or deleted, so a member's later consent can name the version number it was given under.

A version holds one rule for each of the five shareable data classes of ADR 0027. A rule says whether Kaname asks for the data (Required, Optional or Never) and who besides the member may see it: administrators, every member, chosen groups, in any mix, or nobody. A class that an older version doesn't list reads as Never with nobody. The rules are stored as one JSON list, because every reader needs the whole version.

A save names the version it started from. The unique number lets one of two saves from the same version win, and the other learns that the policy changed. A save with the same content as the current version adds nothing. There is no lock.

### A saved audience is not permission

The policy records who may see a class. It doesn't show anybody anything yet. Nobody sees another account's data until that member's consent is recorded, which is the next change, `member-consent`. The privacy scope doesn't read audiences until then, for administrators too, and a test compares replies under empty and widest audiences.

When audiences are enforced, "every member" means accounts whose member state is Member. An archived group means nobody.

### Permission requests follow the current version

The server reads the current policy inside the transaction that decides: starting an approval, saving it, the opt-in, admitting a skills read, pinning a token refresh, a handover to or from a computer, and the account reads that show the rule. There is no cache. A read that was admitted before a change may finish.

A stored permission is tied to a fingerprint of a revision number and the Skills level. Every new version copies the revision from the one before. A change to another class, or to an audience, therefore keeps every permission. Any change of the Skills level stops the permissions given under the old level, and putting the level back restores them.

A policy change is never treated as a rejection by EVE. When the policy no longer fits at the start of a token refresh, the server doesn't call EVE and keeps the credential. A token that EVE has already renewed is saved, even if the level changed meanwhile.

### The setting becomes version 1

`KANAME_ESI_SCOPE_POLICY` decides only while no version exists. After start, and before an editor reads or saves the policy, the server copies a valid setting into version 1 with the same revision and Skills level, so permissions already given stay valid. If the copy fails, the setting keeps deciding and the copy is tried again later. An invalid setting makes no version.

Going back to an older release with the backup is supported only while the site is still closed for the upgrade. After it opens, a corrected build repairs a fault. Restoring the backup then would bring back rights and sessions that were removed since. The accepted cost is that a serious fault found after opening can't be undone quickly.

A new installation has no policy and asks for no EVE permission until someone saves one.

### Who may change it

The capability `sharing-policy.manage` covers reading and saving the policy. Administrators hold it and can give it to a group. A person with only this right sees the names of all active groups, because they choose audiences from them. They see no members, managers or counts.

## Deliberate gaps

- The server doesn't store who saved a version, only when. The name is personal data that would need its own class, visibility rule and removal path. The view audit in `member-consent` is the place to decide about it.
- How long data is kept isn't part of the policy until M5, when a stored class first has a lifetime worth choosing. Until then the page states the lifetimes as facts.

## Rejected

- Showing required data to the chosen people at once: members would be exposed without having agreed.
- Keeping permissions when the level changes between Required and Optional: a permission would outlive the terms it was given under.
- The version number as the revision in the fingerprint: any save would stop every permission.
- A cached policy: a missed invalidation would keep asking for a permission the organisation stopped, and one indexed read costs little.
- Copying the setting inside the migration: SQL can't read the server's environment. Refusing to start when the copy fails: sign-in would stop for a setting that still works.
- A default policy for a new installation: the server would ask members for data before anyone in the organisation decided to.

## Consequences

`member-consent` refers to version numbers and adds the audience rule to the privacy scope. A new shareable data class needs a kind in the policy, and a test fails without one. An administrator who changes the Skills level makes every pilot who allowed Skills under the old level allow it again, so the page warns before saving.
