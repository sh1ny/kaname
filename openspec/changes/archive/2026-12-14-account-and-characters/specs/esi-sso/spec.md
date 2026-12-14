## MODIFIED Requirements

### Requirement: Skills results belong to the current session and character

Keep Skills count, total SP and time in memory only for the current character and session. A failed retry SHALL NOT advance the time. On EVE rejection keep only the time for the same linked character and permission. Removal, transfer, loss of authority or session change SHALL clear stored results and times and fence late replies. Call metadata retains its own lifetime and visibility.

#### Scenario: A temporary failure after a successful read

- **WHEN** a pilot reads an alt's skills successfully, then a later retry is temporarily refused under the same authority
- **THEN** the app can show the earlier numbers and the time of that success separately from any supplied retry deadline
- **AND** a later success replaces both the numbers and their timestamp

#### Scenario: No success in the current context

- **WHEN** a first read fails, the app restarts or another session opens the same character
- **THEN** no previous numbers or last good read time appear, even if a call receipt exists

#### Scenario: Access ends while a read is outstanding

- **WHEN** removal is confirmed or the app learns of lost authority while an earlier Skills response is still in flight
- **THEN** it discards the previous result and the delayed response cannot restore it
- **AND** the app does not delete or change call metadata when it clears the result

#### Scenario: EVE rejects a previously successful grant

- **WHEN** a definite rejection follows a successful Skills read on the same permission
- **THEN** the card can show how long ago that success happened but neither old result number remains available
- **AND** another permission, character, session or restarted app cannot inherit that time

## ADDED Requirements

### Requirement: Renewal indicators reflect a rejected grant, not temporary trouble

Only a confirmed EVE rejection for the applicable grant SHALL count as needing sign-in again. Keep the connected session. Recheck the target before asking for the same permission with fresh approval. Apply existing authority, assignment and owner checks. Mark permission changes, temporary failures and blocked characters separately without misrepresenting them as EVE rejection.

#### Scenario: The main is not the affected character

- **WHEN** EVE rejects the alt's current server grant and the pilot selects that alt's renewal
- **THEN** approval targets the alt, not the main or signer, explains the Skills request and preserves the session including when the alt is the signer
- **AND** a refusal or approval for the wrong character cannot clear another character's warning

#### Scenario: Policy drift, unavailable evidence or a temporary EVE failure

- **WHEN** a saved grant needs new policy consent, policy is unavailable or disabled, EVE is busy, the network fails or current grant state cannot be established
- **THEN** those conditions alone never mark the grant as rejected, add to the count or start an approval

### Requirement: A computer checks renewal on loaded assignments only

Only the original computer SHALL add its own verified rejections to the known renewal count as their rows load. Check each local assignment independently. No list of local IDs or evidence SHALL go to the server. Neither cards nor menu rows change order for local evidence. Independent reading stays local.

#### Scenario: The original computer observes rejection beyond page one

- **WHEN** the original computer loads the next page with a matching assignment whose local grant EVE rejected
- **THEN** only then does the rejection count once on that computer, with a warning on the card, in details and on its menu row when present
- **AND** renewal uses the original assignment and local proof, never a typed code, implicit move or change of solo selection

#### Scenario: Local check fails or returns too late

- **WHEN** local storage cannot check one permission, or its reply follows a change of viewer, target, grant or assignment
- **THEN** no stale or unchecked grant contributes to the number and no list load waits on the check
- **AND** a current failure uses the ordinary details-load failure on that card only, with locked-keyring advice confined to details

#### Scenario: Another device or independent reading

- **WHEN** the journal belongs to another origin, the assignment changed, the character is read independently or a different device opens this account
- **THEN** the app does not expose a rejected local grant as a connected renewal there, transmit local character IDs for ordering or infer another computer's activity
