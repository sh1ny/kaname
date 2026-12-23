# sharing-policies Specification

## Purpose
The organisation's sharing policy: which kinds of member data Kaname asks for, who may see each kind once members agree, how the policy is changed and kept in numbered versions, and the Corp page where it is read and edited.

## Requirements

### Requirement: The policy is kept in numbered versions
The server SHALL keep the sharing policy as numbered versions that never change once saved. The highest number SHALL be the current policy. A version SHALL hold, for each shareable kind of data, a level (Required, Optional or Never) and an audience, and the time it was saved. The server SHALL NOT store who saved it. An install with no version has no policy.

#### Scenario: Save a second version
- **WHEN** an editor saves a changed policy on an install at version 1
- **THEN** version 2 is current and version 1 keeps its original content and time

#### Scenario: A kind missing from an older version
- **WHEN** the current version was saved before a kind of data existed
- **THEN** that kind counts as Never, visible only to the member

#### Scenario: Saving what is already current
- **WHEN** an editor saves content equal to the current version
- **THEN** no version is added and the reply names the current version

### Requirement: Rules cover shareable kinds and allowed audiences
A policy SHALL cover exactly the shareable kinds: characters and alts, corporation and alliance, member state and groups, EVE request history, and skills. An audience SHALL be any union of administrators, every member and up to 20 active ordinary groups. A kind at Never SHALL have an empty audience. The server SHALL refuse anything else and save nothing. Signed-in devices and EVE permissions SHALL NOT be shareable.

#### Scenario: Union of audiences
- **WHEN** an editor saves Skills as Optional for administrators and two active groups
- **THEN** the saved version holds that level and exactly those audiences

#### Scenario: Refused content
- **WHEN** a save repeats a kind, leaves one out, gives a kind at Never an audience or names 21 groups
- **THEN** the server refuses it as invalid and the current version is unchanged

#### Scenario: A chosen group is not active
- **WHEN** a save based on the current version, with content that differs from it, names a group that is archived, doesn't exist or is the Administrators group
- **THEN** the server refuses it, names the kinds of data it affects, and saves nothing

#### Scenario: A group is archived after the save
- **WHEN** a group in the current policy is archived
- **THEN** the policy keeps its version number, reads report the group as archived with its last name, and nobody is in that audience through it

### Requirement: Only holders of the right read or change the policy
Reading the policy, its versions and the group choices, and saving, SHALL each require *Manage sharing policy*, checked in the same transaction as the read or write. A refusal SHALL be the same whether or not a policy exists. The group choices SHALL hold only the ID and name of active ordinary groups, and a place among groups of the same name, never members, managers or how many there are.

#### Scenario: Member without the right
- **WHEN** a signed-in member, guest or group manager without the right calls any of the four operations
- **THEN** each is refused with the same reply on an install with a policy and on one without, and nothing is saved

#### Scenario: Right removed before a save
- **WHEN** an editor's right is removed and the removal commits before their save is checked
- **THEN** the save is refused and no version is added

#### Scenario: Editor who is not an administrator
- **WHEN** a person who holds only this right asks for the group choices
- **THEN** the reply holds the active ordinary groups' IDs and names in name order, 50 at a time, a place such as 1 of 2 where names are equal, and no person or number of members

### Requirement: A save never replaces a change the editor has not seen
A save SHALL name the version it was based on. When its content equals the current version, the server SHALL report success and add nothing. Otherwise, when another version has been saved since, the server SHALL save nothing and return the current policy.

#### Scenario: Two editors save from the same version
- **WHEN** two editors save different policies based on version 3 at the same time
- **THEN** one becomes version 4, and the other is told that the policy changed and gets version 4

#### Scenario: Save repeated after a lost reply
- **WHEN** a save based on version 3 commits as version 4, its reply is lost, and the same save is sent again
- **THEN** the reply says version 4 is saved and no version 5 exists, even if a chosen group was archived in between

#### Scenario: The first policy races the copied setting
- **WHEN** an editor who saw no policy saves one while the server setting has just become version 1
- **THEN** equal content is reported as saved in version 1, and different content as changed, with version 1 returned

### Requirement: Permission requests follow the current policy
The server SHALL decide from the current version whether an EVE permission may be requested or used, reading it in the transaction that decides. A kind at Never, or no policy, SHALL give no permission. A changed Skills level SHALL stop permissions given under the earlier one, and restoring it SHALL make those still saved usable again. Other changes SHALL stop none. A read already admitted MAY finish.

#### Scenario: Skills set to Never
- **WHEN** an editor changes Skills from Required to Never
- **THEN** the next skills read is refused without a request to EVE, and a pilot who tries to allow Skills is refused before being sent to EVE

#### Scenario: Skills level changed and put back
- **WHEN** Skills goes from Required to Optional and back to Required, and a pilot's saved permission wasn't replaced or removed in between
- **THEN** the pilot's permission is unusable at Optional and usable again at Required without another approval

#### Scenario: Another kind changes
- **WHEN** an editor changes the level of EVE request history and the audience of Skills
- **THEN** permissions given for Skills keep working

#### Scenario: Policy changes while a pilot is at EVE
- **WHEN** the Skills level changes after a pilot was sent to EVE to allow Skills and before they return
- **THEN** the returned permission is refused and not saved

#### Scenario: Policy changes during a token refresh
- **WHEN** the Skills level changes while an admitted skills read is refreshing its token, and the level is then put back
- **THEN** the pilot's permission is still saved and works, and at no time counts as rejected by EVE

#### Scenario: No policy
- **WHEN** an install has no version and no server setting
- **THEN** sign-in works, no skills permission can be requested, and the account page says that this Kaname hasn't chosen which EVE permissions to ask for

### Requirement: The server setting becomes the first version once
When no version exists and `KANAME_ESI_SCOPE_POLICY` holds a valid policy, the server SHALL save it as version 1 at start, with the Skills level it sets, every other kind at Never, and permissions already given still valid. Until that save succeeds the setting SHALL keep deciding permissions. Once any version exists the setting SHALL have no effect, and the server SHALL log that it can be removed.

#### Scenario: First start after the upgrade
- **WHEN** an install whose setting has revision 37 and makes Skills required, or optional with a pilot's recorded opt-in, starts for the first time with this change
- **THEN** version 1 has that Skills level and every other kind at Never, and a permission given before the upgrade still reads skills, also after its token is refreshed, without another approval

#### Scenario: The setting is removed after the upgrade
- **WHEN** version 1 was copied from the setting and the server starts again without the setting
- **THEN** version 1 decides and permissions given before the upgrade still read skills

#### Scenario: The setting stays
- **WHEN** the setting is still present, or was changed, and the server starts with a version saved
- **THEN** no version is added, the saved policy decides, and the log says the setting is ignored and can be removed

#### Scenario: Invalid setting
- **WHEN** no version exists and the setting is malformed
- **THEN** the server starts, saves no version, grants no permission and logs that the setting is invalid without printing its value

#### Scenario: The copy fails at start
- **WHEN** the database refuses the copy at start
- **THEN** the server keeps running with the setting's rules, logs the failure, and copies it on the next start or when an editor opens the policy

#### Scenario: Two servers start together
- **WHEN** two servers with the setting start against the same database
- **THEN** exactly one version 1 exists and both servers use it

### Requirement: The page states the policy and what it does not do yet
The Sharing policy page SHALL show each kind of data with its level, who may see it and how long it is kept, and the current version's number and time. It SHALL say that nobody sees another member's data until members can agree. It SHALL list signed-in devices and EVE permissions as never shared. With no policy it SHALL say what that means and offer Make a policy.

#### Scenario: Policy in use
- **WHEN** an editor opens the page on an install with a policy
- **THEN** every kind shows its level, audience and lifetime, with EVE request history at 7 days, and the notice about other members' data is visible without an action

#### Scenario: No policy yet
- **WHEN** an editor opens the page on an install without a version
- **THEN** the page says Kaname asks for no EVE permissions and offers Make a policy

#### Scenario: Version taken from the server's settings
- **WHEN** the current version was copied from the server setting
- **THEN** the page says so with the date instead of saying it was saved

#### Scenario: The policy does not load
- **WHEN** the read fails after access was confirmed
- **THEN** the page says it couldn't load the policy, offers Try again and shows no edit command

### Requirement: Editing reviews every change before saving
The editor SHALL keep changes on the device until the person confirms them in a review that lists each change in words. When the change stops permissions already given, the review SHALL say so. Cancel with changes SHALL ask first. Going to another page and back SHALL keep them. Reviewing with no change SHALL send nothing.

#### Scenario: Review and save
- **WHEN** an editor changes one level and one audience, reviews and confirms
- **THEN** the review names both changes, a second press while saving sends nothing, and the page then shows the new version and says it was saved

#### Scenario: Skills level warning
- **WHEN** Skills goes from Required to Optional or back, or from either to Never
- **THEN** the review warns that permissions given under another choice stop and that one still saved from this choice works again, or at Never that Kaname stops reading skills for everyone and that saved permissions work again if the choice is put back

#### Scenario: Never hides the audience
- **WHEN** an editor sets a kind to Never
- **THEN** its audience choices are replaced by a sentence that only the member sees it, and choosing another level again in the same edit restores what was ticked

#### Scenario: Nothing changed
- **WHEN** the editor chooses Review changes with nothing changed
- **THEN** the page says there is nothing to save and sends nothing

#### Scenario: Cancel with changes
- **WHEN** the editor chooses Cancel with changes
- **THEN** a question that starts on Keep editing asks whether to discard them

#### Scenario: Another page and back
- **WHEN** an editor with unsaved changes opens another page and returns while signed in with the right
- **THEN** the form shows those changes and says they aren't saved

#### Scenario: Choose groups
- **WHEN** the editor adds a group to an audience on an install with more than 50 groups
- **THEN** the list loads in parts, keeps ticks across parts, and a failed part offers Try again without losing them
- **AND** two active groups with the same name are told apart by their place and count, in the list, the review and the versions

### Requirement: The editor knows whether a save happened
The app SHALL tell apart a saved policy, a refused save, a policy that is now different and an unknown outcome. It SHALL keep the editor's changes in every case but the first, and SHALL NOT let them be edited while the outcome is unknown. It SHALL NOT repeat a save on its own.

#### Scenario: Refused for now
- **WHEN** the server answers that it couldn't save
- **THEN** the review stays open with the changes, says so and offers Try again
- **AND** while an earlier try is unconfirmed, it says that the first try may still arrive

#### Scenario: Reply lost
- **WHEN** no reply to a save arrives
- **THEN** the review says it isn't clear whether the policy was saved and offers Check, which reads the current policy
- **AND** Check says that the policy is saved when the content is equal, that it isn't saved yet when the version hasn't moved, and otherwise that the policy is different now, without claiming that the save failed

#### Scenario: A slow save commits after Check
- **WHEN** Check found the old version, and the first save then commits
- **THEN** saving the same content again reports success with no second version, and saving other content reports the policy as changed

#### Scenario: Someone else saved first
- **WHEN** the server reports a newer version
- **THEN** the editor can open the new version, which drops their changes, or keep their changes and review them against the new version

#### Scenario: A chosen group was archived
- **WHEN** the save is refused because a chosen group is no longer active
- **THEN** the editor returns to the form with that group removed and a message that names it

### Requirement: Earlier versions are readable
The page SHALL list earlier versions newest first, 20 at a time, each with its number, time and what changed from the version before it. The first version SHALL be labelled as the first. Group names SHALL be current names, with archived groups marked.

#### Scenario: Read the history
- **WHEN** an editor opens earlier versions on an install at version 25
- **THEN** 20 are listed with their changes in words, Show more adds the rest, and the last one is labelled as the first policy or as taken over from the server's settings

#### Scenario: A part does not load
- **WHEN** a further part of the history fails
- **THEN** the listed versions stay and that part offers Try again

### Requirement: The page closes when the right is lost
The page SHALL show nothing of the policy before the server confirms the right. When a check or a refused read or save finds the right gone, the app SHALL remove the policy, the editor, the review and unsaved changes, and say that rights changed. A recheck that confirms the same person still holds the right SHALL keep unsaved changes.

#### Scenario: Opened without the right
- **WHEN** a signed-in person without the right opens the page's address
- **THEN** they see the ordinary refusal, which doesn't name the page, and the start page is offered

#### Scenario: Right lost while editing
- **WHEN** the right is removed while the editor or the review is open and a check or save finds out
- **THEN** the page shows that rights changed, and no kind, level, group or unsaved change remains on screen

#### Scenario: Recheck while editing
- **WHEN** the app returns to the foreground, the check confirms the same account and right, and changes are unsaved
- **THEN** the editor returns with those changes
