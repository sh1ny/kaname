# app-corp Specification

## Purpose
Let access administrators manage groups and rights under Corp, and let delegated managers maintain the membership of their own groups without learning other account details.

## Requirements

### Requirement: Corp opens only for a confirmed viewer

Corp SHALL have two pages. Groups and access SHALL open for an access administrator or a manager of an active group, and Sharing policy for a holder of *Manage sharing policy*. A direct address SHALL keep its destination while access is checked, refused or unavailable. The app SHALL reveal no page or group details until authorized, and SHALL close questions and clear protected data and actions when authority becomes uncertain or changes.

#### Scenario: An address opens before access is known
- **WHEN** a signed-in pilot opens a Corp destination before the server confirms access
- **THEN** the app announces the check once and shows no previous content, group name or enabled command
- **AND** a later confirmation opens the requested destination without another press

#### Scenario: The check fails or takes over ten seconds
- **WHEN** the server cannot confirm access within ten seconds, including on a return to the foreground
- **THEN** the app shows the unavailable state and Try again at the same address, without claiming the viewer lacks rights
- **AND** a delayed response cannot replace a newer check

#### Scenario: No Corp right
- **WHEN** a pilot admitted elsewhere has neither access administration, delegation nor *Manage sharing policy*
- **THEN** Corp is absent from navigation and its address explains the missing right and offers the start page without naming the destination

#### Scenario: Rights change with a question open
- **WHEN** a read, write or recheck finds that the viewer lost Corp access while the page was open
- **THEN** the app removes the question, suggestions, names, controls and pending feedback and announces the loss if the viewer is still admitted elsewhere
- **AND** it shows the no-access page instead if the account no longer has access to Kaname

#### Scenario: A group cannot be opened
- **WHEN** an admin opens a missing or archived group, or a manager with other groups opens a missing, archived or undelegated group
- **THEN** an admin learns that the group is absent and a manager gets the same refusal for all three cases
- **AND** either can return to Groups and access, with no stale group contents

#### Scenario: One of the two pages
- **WHEN** a pilot holds only *Manage sharing policy*, or only manages a group
- **THEN** Corp is listed and opens the page they may see, the sidebar lists only that page, and the other page's address gives the ordinary refusal

### Requirement: Group lists and panels follow the viewer's role

The app SHALL show current groups in server order and each group's member count. Admins SHALL see what each group allows in action words, open its members and managers and edit ordinary groups. Managers SHALL see only their delegated groups and those groups' members. The app SHALL NOT show account, corporation or alliance IDs, raw capability keys, future pages or controls for unshipped rights.

#### Scenario: Administrators and ordinary groups
- **WHEN** an access admin opens Corp
- **THEN** Administrators comes first with every right, followed by ordinary groups in name order with their actions or an indication that they give no rights
- **AND** the admin can open either of two older groups with the same name independently and can create a group even when Administrators is the only one

#### Scenario: A manager opens Corp
- **WHEN** a delegated manager opens the list and selects a group
- **THEN** neither view offers other groups, rights, managers, creation, renaming or archiving
- **AND** a named member shows only the portrait and name of the character used to add the account, without an alt label
- **AND** the heading says that the viewer manages the group and gives only the member count, with no hint of other managers

#### Scenario: A group has no members, managers or rights
- **WHEN** an admin opens a new or emptied ordinary group
- **THEN** the page shows the current counts and explains how to add people, choose rights and delegate management in the corresponding sections
- **AND** once an ordinary group loads, the admin sees manager and member counts rather than names. These include unnamed accounts, survive list failures and change on confirmed Add, Undo or removal

#### Scenario: Load groups in parts
- **WHEN** the viewer opens the list and more than 50 groups are available
- **THEN** the app starts from a fresh page, offers Show more while another page exists and moves focus to the first newly shown row after success
- **AND** failure leaves already shown groups intact and offers retry on the failed part

#### Scenario: Two panels open for the first time
- **WHEN** a database barrier releases two concurrent first reads through the same session
- **THEN** both receive authorized data without a context creation error and selections from either remain usable by that session

#### Scenario: Group data competes for admission
- **WHEN** an admin opens a group with members and managers and a group read receives a busy refusal
- **THEN** the app loads detail, members and managers in order with at most one group read in flight, retries the refused read once after the summary delay, then offers manual retry if still busy
- **AND** a changed viewer or group cancels the queued retry and no search or write is repeated

#### Scenario: A group read fails
- **WHEN** the first list read fails after the server confirmed support and access
- **THEN** the page reports that it could not load groups, offers Try again and shows no cached groups or ID controls
- **AND** if the group itself fails to load, its heading, breadcrumb and phone title say "Group" unless opened from the current list with a known name. Both roles see "Kaname couldn't load this group." and Try again without details or counts. The phone offers Back to Groups and access
- **AND** a failed people list keeps its heading without a count, names the failed section and offers Try again. Add and other sections remain usable
- **AND** each read announces loading once and alerts on failure without taking focus. Retry keeps focus until success moves it to the relevant heading

#### Scenario: A new client reaches an older server
- **WHEN** a server confirms the viewer may manage groups but does not support the new group protocol
- **THEN** the list and every group address explain in place that the server needs an update and groups and rights stay unchanged, without an alert, retry or group controls
- **AND** a viewer without the right gets the ordinary unnamed refusal instead

#### Scenario: Page members and managers independently
- **WHEN** an admin opens a group with more than five members and more than five managers
- **THEN** each section starts with five rows and its count, Show all opens up to 50 and Show more fetches subsequent pages of up to 50
- **AND** failure in one section leaves its loaded rows and the other authorized sections usable, with retry for that part

#### Scenario: Admins see accounts and managers see only available names
- **WHEN** an admin reviews assignments and a delegate reviews the same members
- **THEN** the admin sees each available main, portrait and account member state, with accounts without characters identified separately
- **AND** the manager sees the same unnamed row and generic picture for every missing name, never a reason or a substitute main
- **AND** admins see "Neither member nor guest" for that standing in rows, search results and questions that repeat them, regardless of the install's organisation or whether its name is known

#### Scenario: Two rows in a list have the same displayed name
- **WHEN** an admin lists members, managers or administrators, or a manager lists members with the same displayed name
- **THEN** each named duplicate shows its position among equals in assignment order and their count across this list, even behind Show all or Show more
- **AND** the number stays with a pinned row, distinguishes the spoken Remove buttons and disappears when only one remains
- **AND** unnamed rows and a single visible name shared only outside this list have no number

#### Scenario: A group gives both ordinary rights
- **WHEN** an admin opens the list and a group that gives *Manage static data* and *Manage sharing policy*
- **THEN** the row names both actions, and the group page shows one checkbox for each right the server offers, with Administrators listing both among its rights

### Requirement: Each group edit changes only what the admin chose

An admin SHALL be able to create a named group, rename it, change one ordinary right or archive it. Names SHALL be trimmed and validated before sending. The app SHALL preserve input after rejection and distinguish a refused change from an unknown outcome. It SHALL NOT repeat an uncertain command automatically or offer a blind repeat.

#### Scenario: Create a group
- **WHEN** the admin submits a valid new name
- **THEN** the dialog prevents duplicate submission while saving and opens the new empty group after confirmation

#### Scenario: Invalid, unchanged or taken name
- **WHEN** the admin enters a blank name or more than 80 Unicode scalar values after trimming, or saves an unchanged name
- **THEN** the app sends no change, explains invalid input and closes an unchanged rename without an error
- **AND** if the server refuses a name as taken, the typed value stays and editing clears that error

#### Scenario: Rename without changing rights
- **WHEN** the admin opens Rename, edits the selected name and saves
- **THEN** confirmation updates the name without replacing rights, members or managers and returns focus to Rename

#### Scenario: Create or rename did not finish visibly
- **WHEN** the reply to a name change is lost
- **THEN** Check resolves a creation to the created group or confirms it was not created, and resolves a rename from the group's current name
- **AND** another failed check keeps the uncertain state, whereas a confirmed failure permits correction or retry

#### Scenario: Archive a group
- **WHEN** the admin chooses Archive group
- **THEN** the question uses this group's member and manager counts, explains permanent deletion of the lists and loss of grants through this group only, and omits inapplicable rights and manager lines
- **AND** it focuses Cancel and sends nothing before confirmation
- **AND** confirmation prevents a second submission, returns to the list on success and keeps the group with retry on a definite failure

#### Scenario: Archive reply is lost
- **WHEN** the admin checks an uncertain archive or closes its question
- **THEN** the app says the group may already give nobody rights, Check reads whether that group still exists and Close reloads the list without repeating the archive

#### Scenario: Change a right
- **WHEN** the admin toggles Manage static data or Manage sharing policy
- **THEN** the box shows the proposed value at once, the app saves only that right and the boxes wait for confirmation before accepting another toggle
- **AND** success leaves Saved in place until the next change, while a definite temporary failure restores the confirmed value and allows retry

#### Scenario: The server no longer accepts a right
- **WHEN** the server rejects an ordinary right that the page offered
- **THEN** the app reloads current rights, drops any unavailable control and restores focus to the box or to the heading if the box disappeared

#### Scenario: The right might have changed
- **WHEN** the toggle reply is lost
- **THEN** the control shows and announces an unknown state, cannot be toggled and offers Check until a read establishes the current value

#### Scenario: Losing a right is named in the question
- **WHEN** the admin removes a person from, or archives, a group that gives *Manage sharing policy*
- **THEN** the question names changing the sharing policy among the things that people may lose

### Requirement: Search belongs to one assignment

The app SHALL search only within an authorized group and role. A selection SHALL apply to the whole account. Changing the query, target, role, viewer or server SHALL discard prior matches and prevent their late arrival from enabling an action. Group assignment search SHALL be separate from the shell search and from EVE requests.

#### Scenario: Admin starts a search
- **WHEN** an admin opens Add a member, Add a manager or Add an administrator and types a name
- **THEN** the app explains account-wide assignment, sends nothing below three trimmed characters and waits for a pause before searching
- **AND** typing again invalidates the old answer, Escape clears the query and cancelling a manager search restores its button

#### Scenario: Admin sees a main and an alt
- **WHEN** matching registered characters include two from one account
- **THEN** each has its own row showing the matching name and portrait, main or alt relationship and account member state
- **AND** a match already assigned in this role through any character has a role-specific label instead of Add

#### Scenario: A character name matches two accounts
- **WHEN** the same name belongs to two accounts
- **THEN** the admin can choose by portrait, main or alt and member state, with the exact-name position and count in the row and its spoken Add label
- **AND** a manager sees an ambiguity alert instead of any row, portrait, count, membership or Add, including when a second match appears after Find but before Add

#### Scenario: An exact duplicate falls outside the five suggestions
- **WHEN** one shown admin result has another exact match beyond the result limit
- **THEN** its label still counts both, and one explanation per shared name suggests searching for another character before the general more-results line
- **AND** the announcement distinguishes the number shown from a search total, mentions the shared names and never gives a total for the whole query

#### Scenario: More results or none
- **WHEN** the admin receives a partial result or no results
- **THEN** the app asks for more letters without a query total or paging, or explains the absence of a local match without claiming that the name is absent from EVE

#### Scenario: A manager enters a name
- **WHEN** a manager types and then presses Find or Enter with at least three trimmed characters
- **THEN** there are no suggestions or requests while typing, and the explicit search offers one exact name and portrait or no selectable person
- **AND** a partial name gives no longer-name hint and existing membership does not name the character used

#### Scenario: A search fails or reaches its limit
- **WHEN** the server cannot search or refuses further searches for now
- **THEN** the app distinguishes failure from the limit, retains the query and offers manual retry without searching again by itself

### Requirement: Add and Undo apply to the intended person

The app SHALL disable duplicate submission, report whether the assignment succeeded and distinguish a changed match from a definite failure and a lost reply. Only an ordinary membership or delegation newly created by this press SHALL offer Undo, for eight seconds. Undo SHALL target that insertion alone.

#### Scenario: Add a member or manager
- **WHEN** the server confirms a new member or manager
- **THEN** the field clears, results close, the affected row appears first until reload and the app announces the result and offers Undo
- **AND** a concurrent Add that finds the assignment already present shows the same success notice without a duplicate row or Undo

#### Scenario: A later assignment replaces the addition
- **WHEN** someone removes and re-adds the same account before Undo, or the Undo period ends
- **THEN** the replacement remains and an expired action cannot remove anyone

#### Scenario: The search match changed
- **WHEN** the selected character left or changed accounts before Add
- **THEN** the app reports that nobody was added and offers a fresh search of the same name without automatically selecting another result

#### Scenario: The server refuses Add or does not answer
- **WHEN** the server confirms no change or the answer is lost
- **THEN** only a definite failure offers immediate retry, and an unknown result offers Check even if the search is closed
- **AND** Check reads this assignment alone, offers no Undo for a found row and permits Add again only on confirmed absence with a still valid match

### Requirement: Confirm removals and administrator changes

The app SHALL confirm adding an administrator and removing any assignment other than Undo. Cancel SHALL have initial focus. Questions SHALL identify the selected role, group and person as far as the viewer may see them, explain the account-wide effect and describe rights from this group without promising that other access ends. No administrator change or confirmed removal SHALL offer Undo.

#### Scenario: Protected group and active administrators
- **WHEN** an admin opens Administrators
- **THEN** the page describes managing groups and access, managing static data, seeing install health and its rules and tree, and seeing EVE request totals without names
- **AND** it offers no ordinary group edits or managers, marks accounts that cannot sign in and warns when only one can

#### Scenario: Appoint an administrator
- **WHEN** the admin selects Add on a prospective administrator
- **THEN** the question explains that the whole account gets every right, including removing the acting administrator, and waits for confirmation
- **AND** adding stays in the dialog until resolved and a refusal for lack of an eligible signer explains why the account was not added
- **AND** for a shared name the question repeats the selected portrait and second line, including the same number and spoken description, without enabling Undo

#### Scenario: Remove one of several named duplicates
- **WHEN** the viewer selects a numbered row for removal
- **THEN** the question repeats the selected portrait and list label, including the state only for an admin, and the same distinguishing line remains in failure and uncertain-result feedback
- **AND** the selected assignment stays the target even if another row moves or its number changes

#### Scenario: The group gives no rights or the account has other ways in
- **WHEN** an admin opens the removal question for a member of an ordinary group
- **THEN** a group with no grants has no loss-of-entry warning and a group with rights describes only its own contribution
- **AND** for a named account with rights through this group, only state none gets a conditional warning about losing entry

#### Scenario: Remove a manager, administrator or the viewer
- **WHEN** an admin considers removing a manager, an administrator or their own assignment
- **THEN** a manager's separate membership is unaffected, an administrator's rights through this group are listed without predicting every loss, and self-removal addresses the viewer directly
- **AND** a named account with neither member nor guest standing gets the applicable conditional entry warning, including for self-removal

#### Scenario: Missing names and restricted warnings
- **WHEN** an admin selects an account without characters or a manager selects any unnamed member
- **THEN** only the admin learns that the account cannot be found by name or added back and sees no sign-in warning for an empty account
- **AND** the manager learns only that an admin may be able to identify the member, receives the same general warning about access as for a named member and needs a full character name to add them back
- **AND** the manager's later confirmation, failure and Check refer to this member without identifying them

#### Scenario: Remove a named or unnamed person
- **WHEN** the viewer selects Remove for a member, manager or administrator
- **THEN** the question distinguishes the viewer's own assignment, uses only the authorized description for a missing name and applies to that row even among identical rows
- **AND** Cancel makes no change and confirmation prevents repeated submission

#### Scenario: The last eligible administrator
- **WHEN** the server refuses to remove the last administrator who can sign in
- **THEN** the row stays and the app explains that another active administrator is needed, mentioning other inactive administrators only if present

#### Scenario: Removal succeeds or fails
- **WHEN** the server confirms removal or reports that the assignment was already absent
- **THEN** the row disappears and the app announces the outcome once
- **AND** a definite failure instead leaves the row and permits retry, including a failed Undo above the list

#### Scenario: Removal is uncertain
- **WHEN** the removal reply is lost and the viewer closes the question
- **THEN** Check replaces Remove for that row until its membership is known
- **AND** Check or reopening reads current data, drops an absent row and never silently removes a replacement

#### Scenario: An administrator removes their own rights
- **WHEN** the viewer removes their administrator assignment
- **THEN** the app rechecks standing and rights before showing further protected data
- **AND** a remaining delegation opens the managed groups view, an admitted viewer without Corp sees the lost-right state, and a viewer without any access sees the no-access page

### Requirement: Corp works on desktop and phone

The page SHALL use the app's light and dark themes, keyboard and screen-reader conventions. A phone SHALL show a single page title and keep primary actions reachable. Page changes SHALL move focus to the destination without painting a control ring on static headings. Status, errors and unavailable names SHALL be understandable without relying on color or portraits.

#### Scenario: Narrow window, long text and failed portraits
- **WHEN** a pilot opens the list, a group and a question at 390 logical pixels or with enlarged text in either theme
- **THEN** titles are not duplicated, names and actions remain readable without horizontal scrolling and missing portraits do not hide the permitted name or supply a forbidden one

#### Scenario: Phone group controls
- **WHEN** an admin opens an ordinary group on a phone
- **THEN** members come first, followed by rights and managers, with Rename and Archive group last

#### Scenario: Keyboard operation and announcements
- **WHEN** a pilot searches, adds, removes, cancels, loads more or encounters a failure using the keyboard
- **THEN** the affected control, new content or appropriate return control receives focus, progress and results are announced once, and errors are announced as alerts
- **AND** the accessible labels disclose no more personal data than the visible controls
