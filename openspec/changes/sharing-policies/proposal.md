# Proposal

## Why

An organisation can't yet decide what its members share. The privacy scope (ADR 0027) lets each viewer see only their own data, and one server setting, `KANAME_ESI_SCOPE_POLICY`, decides which EVE permissions Kaname asks for. Only the person who runs the server can change that setting, it has no history, and it can't say who may see what. `member-consent`, the next change, needs a saved, numbered policy that a member can agree to.

This is M4 change 10 (`sharing-policies`). It advances M4's exit criterion: "An organisation sharing policy sets, per data class, required, optional or never requested, who may see it and how long it is kept. Policy revisions are versioned. Login and permission requests follow the policy, and never-requested classes get no permission. (agent)". The part "how long it is kept" moves to M5, where a stored class first has a lifetime worth choosing (S4). This change shows the lifetimes as facts, and the roadmap lines say so. The owner's walkthrough step 5 needs `member-consent` as well, so it is judged at the milestone close.

## What Changes

- Store one **sharing policy** as numbered versions. A version sets, for each of the five shareable kinds of data, whether Kaname asks for it (Required, Optional or Never) and who besides the member may see it: administrators, every member, chosen groups, or nobody.
- Add a **Sharing policy** page under Corp. It shows the current policy, how long each kind is kept, and earlier versions. A person with the new *Manage sharing policy* right can edit it, review the changes and save.
- Add the **Manage sharing policy** capability. Administrators hold it. An administrator can give it to a group with a checkbox.
- **Permission requests follow the saved policy.** It replaces `KANAME_ESI_SCOPE_POLICY`. On an install that uses the setting, the first start copies it into version 1. Permissions already given stay valid, and the setting is ignored from then on. A new install starts with no policy and asks for no EVE permission.
- **Nobody sees another member's data yet.** The policy records who may see each kind, and the page says plainly that members have to agree first. The privacy scope stays own-data-only until `member-consent`.
- Fix two findings deferred from PR 91, before any live topic carries personal data: the check just before a stream sends now notices a character that left and rejoined the same account, and sign-out and revocation now wake the account's streams so they close at once.

## Capabilities

### New Capabilities

- `sharing-policies`: the versioned policy, who may read and change it, how saves behave when two people edit, how permission requests follow it, how an existing install moves over, and the Corp page.

### Modified Capabilities

- `esi-sso`: the saved policy, not a server setting, decides which permissions may be requested.
- `app-corp`: Corp has a second page, opens for a person who holds only the new right, and shows two rights that a group can be given.
- `app-shell`: Corp is listed for a person who holds only the new right.
- `groups-and-capabilities`: the protected Administrators group also grants *Manage sharing policy*.
- `privacy-scope`: the own-data rule holds whether or not a policy is saved, until members can agree.
- `realtime-bus`: a session end wakes the account's streams, and the send-time check covers account membership.

## Impact

- Server: a `sharing` module (store, import, reads and save), four methods on the existing `accessControl` endpoint, one capability, one new table with one migration, and policy reads inside the existing grant and roster transactions. A policy change during a token refresh no longer marks the permission as rejected. The privacy module's session-end and wake code changes.
- `kaname_esi_sso`: `ScopePolicy` gains a constructor from a revision and a level, and lets both be read. The desktop's own local policy is untouched.
- App: the Corp page, its editor, and the rights list in Groups and access.
- Operators: `KANAME_ESI_SCOPE_POLICY` is read once and then ignored. `deploy/README.md` gets an upgrade section. `deploy/.env.example` drops the setting. `deploy/compose.yaml` keeps passing it, so an upgrade can still copy it.
- Docs: ADR 0028, the architecture table entry, the roadmap lines for retention.
- No new dependency, background job, lock or setting.

Branch gate: the workspace already had `feat/sharing-policies`. The gate stops on "not on main" in a worktree, so this ran as its "resume the existing branch" case (owner, 2026-12-22). The tree was clean at `40c1ce1`, and no active or archived change of this name exists. The branch moved on to `1b447c7` before the plan was committed. The workspace-local Specwright binary is the pinned 0.39.1 (interface 3), the same file as in the main checkout.

### Size

One change. The estimate is 6 task groups, 29 tasks, 1 new and 6 modified capabilities. Hand-written code is about 3,200 lines, tests about 3,600 and planning about 1,600, together near 400 KB and 130,000 review tokens. Generated protocol code adds about 1,500 lines, and the migration snapshots about 300 KB that reviewers skip. Every number is under the limits for a split (40 tasks, 8 groups, 3 new capabilities, 1 MB, 250,000 tokens), so no split is proposed. If the hand-written diff passes 9,000 lines during apply, the builder stops and asks.

During apply it passed that limit: about 5,650 lines of code and 4,100 of tests. The app's page states took more code than estimated. On 2026-12-23 the owner decided to keep one change and one pull request. The builder now stops and asks above 11,000 hand-written lines or 250,000 review tokens.

### Review scope

It does:

- store the policy per data class with its versions;
- let someone with the new capability edit it under Corp;
- feed the policy to the privacy scope;
- replace `KANAME_ESI_SCOPE_POLICY`, with a path for an install that already uses it;
- fix the two deferred findings.

We defend against:

- a signed-in member or guest who tries to see another member's data that the policy does not let them see, through any screen, address, stream or search;
- a signed-in person without the capability who tries to read the editor or change the policy;
- a session that keeps receiving data after sign-out, revocation, or loss of the right.

We are not building:

- anything from change 11, `member-consent`: consent per member, re-consent and its grace period, a member revoking consent, optional opt-ins, the view audit, the Privacy and sharing page in Settings;
- the local store and sync (changes 12 and 13);
- the bypass-check hardening list in the archived privacy-scope proposal. This change is correct without any entry of it;
- defences against the server's operator, someone with database access, or our own code misusing an internal API.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: What a saved policy does before members can agree

- **Choice:** It decides only which EVE permissions Kaname asks for. Who may see each kind is saved, and the page says that nobody sees another member's data until members can agree.
- **Rejected:** Showing required data to the chosen people at once, because members would be exposed without having agreed. Holding this change until `member-consent` is ready, or merging the two, because it makes one very large change.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** user (owner, 2026-12-22, Q1 A)

### S2: Which kinds of data the page lists

- **Choice:** The five shareable classes that exist today: Characters and alts; Corporation and alliance; Member state and groups; EVE request history; Skills. A fixed line says that signed-in devices and EVE permissions are never shared. Later features add their own rows.
- **Rejected:** Only Skills, because the other four classes exist and `member-consent` needs a rule for each. Greyed rows for planned features, because they promise things that don't exist.
- **Reversal cost:** low
- **Important:** yes, changes what users see
- **Chosen by:** coordinator (2026-12-22, Q2 A), shown to the owner as an assumption

### S3: Who can be chosen to see a kind

- **Choice:** Any combination of administrators, every member and chosen groups. The member always sees their own. Administrators see data only when they are ticked.
- **Rejected:** Leaving out "every member" or groups, because either makes a common policy impossible. Directors as a choice, because Kaname doesn't read EVE roles.
- **Accepted consequence:** a group's manager can widen a kind's audience by adding people to the group.
- **Reversal cost:** medium
- **Important:** yes, changes what users see
- **Chosen by:** user (owner, 2026-12-22, Q3 A)

### S4: How long data is kept

- **Choice:** The page states the lifetimes as facts: request history for 7 days, everything else only as it is now. The setting itself moves to M5, and the roadmap's M4 criterion, its change 10 line and M5 say so.
- **Rejected:** A choice of 7, 14, 30 or 90 days for request history, which only the member sees today. Settings for the other kinds, which would do nothing.
- **Reversal cost:** low
- **Important:** yes, moves part of a roadmap criterion
- **Chosen by:** user (owner, 2026-12-22, Q4 A)

### S5: What a change of the Skills level does to permissions already given

- **Choice:** Any change of the Skills level stops the old permissions, and each pilot allows Skills again. Putting the level back restores a permission given under it. The review step warns before saving. Changes to other kinds, or to who may see Skills, stop nothing.
- **Rejected:** Keeping permissions between Required and Optional and stopping them only at Never, because a permission would then outlive the terms it was given under.
- **Reversal cost:** medium
- **Important:** yes, changes what users see
- **Chosen by:** user (owner, 2026-12-22, Q5 A)

### S6: Who may change the policy

- **Choice:** Administrators first. They can give the right to a group.
- **Rejected:** Administrators only, because a large corp splits this work. Nobody at first, because someone would have to grant it before the page is any use.
- **Reversal cost:** low
- **Important:** yes, a new right
- **Chosen by:** user (owner, 2026-12-22, Q6 A)

### S7: Moving an existing install over

- **Choice:** The setting becomes version 1 on the first start, and permissions already given stay valid. The production install is live since 2026-12-22 with Skills at Required, so the upgrade runs with real pilots. Design D4 lists what the operator does. Going back is supported only while the site is closed for the upgrade. After it opens, a fault is repaired with a corrected build, so a serious one can't be undone quickly. A new install starts with no policy. An invalid setting makes no version and is logged.
- **Rejected:** Asking an administrator to enter the policy again, because every given permission would stop in the meantime. Keeping the setting as an override, because then two places decide. Going back after the site has opened, because removed rights and sessions would come back with the backup.
- **Reversal cost:** medium
- **Important:** yes, changes a running install
- **Chosen by:** agent, shown to the owner as an assumption. The limit on going back and its cost: user (owner, 2026-12-22, Q9)

### S8: Fix the two stream findings first, and keep live topics public

- **Choice:** The first task group fixes both. No live topic becomes scoped in this change.
- **Rejected:** Leaving them to the first change with a scoped topic, because the owner asked for them before that.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (task brief, 2026-12-22)

### S9: Earlier versions show the date, not the person

- **Choice:** Each version shows when it was saved and what changed. The server doesn't store who saved it.
- **Rejected:** Storing the editor's name, because it is personal data that needs its own class, visibility rule and removal path. The view audit in `member-consent` is the place to decide about it.
- **Reversal cost:** low, though versions saved before a later change stay without a name
- **Important:** yes, changes what users see
- **Chosen by:** agent, shown to the owner as an assumption

### S10: CI time

- **Choice:** Leave the CI file alone. The server job's limit went from 20 to 30 minutes in PR 94, merged before this plan. New server tests stay cheap by layer (design D10).
- **Rejected:** Splitting the settlement tests, or keeping 20 minutes and rerunning by hand.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** user (owner, 2026-12-22, Q8 A)
