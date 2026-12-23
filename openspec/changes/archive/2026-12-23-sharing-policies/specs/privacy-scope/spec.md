# Spec Delta

## MODIFIED Requirements

### Requirement: Without a policy a viewer sees own data and org records
Until members can agree to share, the scope SHALL allow personal data only when it belongs to the viewer's own account, and org records to anyone the capability gate admits. This SHALL hold for administrators too, whatever audience a saved policy names. A reply SHALL leave out another account's personal data, with no marker, count or error that reveals it. The one exception is the link refusal after fresh EVE proof, which tells the prover only that their own character is on another account.

#### Scenario: Own call log only
- **WHEN** an administrator reads their call log while other accounts have receipts in the same period
- **THEN** only receipts of the administrator's own account are returned

#### Scenario: A cursor from another member
- **WHEN** a member who has rows of their own pages their call log or either roster read with a cursor copied from another member's reply
- **THEN** the reply holds only the member's own rows or a denied result, and none of the other member's rows

#### Scenario: Another account's characters
- **WHEN** a member reads the roster while another account holds characters in the same corporation
- **THEN** the reply holds only the member's own account's characters, and its counts include none of the other account's

#### Scenario: Skills for a character outside the account
- **WHEN** a member asks for the skills of a character that is not linked to their account
- **THEN** the read is refused with the existing `notAuthorized` result and no EVE request is made

#### Scenario: Link refusal needs fresh proof
- **WHEN** a member asks to link a character that sits on another account holding more than one character, once with fresh EVE proof of that character and once by naming it without proof
- **THEN** the proven request gets the existing "on another account" refusal, and the unproven one learns nothing about the other account

#### Scenario: Proven link of a standalone account
- **WHEN** a member links, with fresh EVE proof, a character that is the only character of an eligible standalone account
- **THEN** the link succeeds as today: the character moves, the standalone account is retired and the reply says it was absorbed

#### Scenario: Org records
- **WHEN** a member with the right capability reads the installed organisation tree or group list
- **THEN** the org records are returned as before

#### Scenario: A saved audience is not permission
- **WHEN** the saved policy makes every kind Required for administrators and every member, and an administrator reads the roster, the call log and another member's skills
- **THEN** each reply is the same as under the same levels with empty audiences, and holds nothing of another account
