## ADDED Requirements

### Requirement: Connected Settings shows the viewer's account identifier

Connected Settings SHALL let a signed-in viewer copy their exact Kaname account ID for explicit group assignment. It SHALL NOT use a CCP character ID in its place or show the account ID after sign-out, session invalidation or a server change.

#### Scenario: Main and alt share one assignable identifier

- **WHEN** a member uses two independent sign-ins with different linked characters of one account
- **THEN** Settings shows the same copyable account ID in both sign-ins, distinct from the signing character's ID

#### Scenario: The viewer changes while opening Settings

- **WHEN** a connected account reply arrives after sign-out or a server change
- **THEN** Settings does not show the old account ID

## MODIFIED Requirements

### Requirement: Only an eligible standalone account can supply an already linked alt

Fresh link proof for a character already on the source account SHALL leave membership unchanged. A character on another account SHALL move only if it is the sole linked character and the account has no durable account-owned product data, including group membership, delegated management or administrator authority. Diagnostic receipts SHALL stay with their original account and SHALL NOT prevent linking. The move SHALL end the old account's sessions atomically. Refusal SHALL NOT expose information about the other account.

#### Scenario: A previously signed-in alt joins from its standalone account

- **WHEN** a member completes a fresh signed-in link for a verified character on an eligible standalone account
- **THEN** the character joins the source account as an alt, its old sessions can no longer authorize requests, and a later sign-in through the alt reaches the source account

#### Scenario: An alt cannot be taken from another multi-character account

- **WHEN** the member completes CCP proof for a character on another account with a second character attached
- **THEN** the link is refused without moving characters, changing either main or disclosing the other account

#### Scenario: A singleton account with product data cannot be absorbed

- **WHEN** the member completes fresh CCP proof for the only character on another account that still owns durable product data, including a group membership, delegation or administrator assignment
- **THEN** the link is refused, and that account retains its main, sessions and product data

#### Scenario: Competing accounts try to link the same character

- **WHEN** two accounts complete fresh link attempts for the same alt concurrently
- **THEN** at most one account gains the alt, and the losing attempt neither moves an already linked character into its account nor revokes sessions belonging to the winner

#### Scenario: An archived group no longer prevents absorption

- **GIVEN** a standalone account's only durable assignments belong to one ordinary group
- **WHEN** an administrator archives that group and the account's character completes an otherwise eligible link to another account
- **THEN** the former account can be retired and no grant or management authority follows the character

#### Scenario: An assignment and standalone retirement race

- **WHEN** a group assignment and an eligible link that would retire its target account contend
- **THEN** if the assignment commits first, the link is refused and the target account keeps its sessions and assignment
- **AND** if retirement commits first, the old account ID cannot receive the assignment
