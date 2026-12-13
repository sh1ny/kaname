## MODIFIED Requirements

### Requirement: Receipt ownership and aggregate eligibility follow recorded activity

Each receipt SHALL keep the account, target character whose grant served the call, its ownership generation and the account’s exclusion status from one live admission snapshot. Link and unlink SHALL NOT reattribute receipts. For a fixed release window, the server SHALL exclude from private threshold qualification every account sharing a recorded character with another account in the window. Once a route qualifies, its totals SHALL count its attributed receipts.

#### Scenario: Independent accounts qualify the route despite other overlapping accounts
- **WHEN** five accounts with no shared recorded character and two accounts with a shared recorded character contribute attributed receipts to one private route in the release window
- **THEN** the private route qualifies and its row includes all its attributed calls

#### Scenario: One character recorded under several accounts cannot meet the threshold
- **WHEN** the only activity on a private route comes from the same character under five account IDs in one release window
- **THEN** the route is suppressed under the threshold of five

#### Scenario: Sharing observed on another route affects private qualification
- **WHEN** five apparently separate accounts contribute to a private route in one release window, and receipts on a different route show that two of the accounts shared a character in that window
- **THEN** the first route is suppressed because only three of its contributors qualify

#### Scenario: A delayed receipt keeps its admission snapshot
- **WHEN** an admitted request is held while membership changes, and another request is admitted afterward
- **THEN** the held request's receipt keeps its original account, target character and exclusion stamp
- **AND** the later receipt uses its own live admission snapshot

#### Scenario: An alt's grant serves another signer's request

- **WHEN** a pilot signed in as the main reads a linked alt's skills and then unlinks the alt before the receipt arrives
- **THEN** the receipt names the admitted account, the alt and its ownership generation and the account's exclusion at admission, never the main in place of the alt
- **AND** neither the former account while the alt is detached nor a different account the alt joins can see that individual receipt

#### Scenario: A linked target's receipt is visible

- **WHEN** the alt stays linked and unblocked under the same ownership generation and a live session on the same account reads its history
- **THEN** the history includes the alt's eligible receipt regardless of which linked character signed in

### Requirement: A transfer keeps past owners' individual receipts private

Kaname SHALL advance ownership generation on transfer and stamp every attributed receipt at ESI admission. Own reads SHALL also match the character's current generation. Existing identities and receipts SHALL start at zero. Transfer SHALL NOT rewrite, reattribute or prune receipts or change aggregate qualification or sealed windows. The existing first-exclusion rule SHALL apply to accounts the detached character starts or joins.

#### Scenario: New ownership records a readable receipt without carrying history over
- **WHEN** the transferred character completes ordinary sign-in, gets a new scoped grant and makes an ESI call
- **THEN** its new account can read the new receipt, and it cannot read individual receipts from the previous owner

#### Scenario: A transferred character rejoins a former account
- **WHEN** the character is eligible to link after transfer and rejoins a Kaname account that previously recorded receipts for it
- **THEN** the next own-history read returns only eligible receipts of the current ownership generation
- **AND** changing the hash back in a later verified transfer does not make an older generation visible again

#### Scenario: A call admitted before transfer records its receipt late
- **WHEN** a call admitted for the previous owner settles and records its receipt after transfer
- **THEN** the receipt keeps the old account, target character, exclusion stamp and ownership generation from admission, and no new owner can read it

#### Scenario: Transfer retains the existing aggregate exclusion rule
- **WHEN** a transferred character starts or joins an account before a release cutoff
- **THEN** the first exclusion follows the same rule as other detachment, and the earlier receipts keep their original attribution and retention
- **AND** a sealed window retains the same count after restart

#### Scenario: An upgrade keeps own receipts of unchanged characters visible
- **WHEN** an existing live account reads its own eligible receipts after the upgrade with no transfer for those characters
- **THEN** the page still includes those receipts
