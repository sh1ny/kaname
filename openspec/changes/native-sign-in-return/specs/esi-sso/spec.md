## MODIFIED Requirements

### Requirement: Connected sign-in verifies the consenting browser

The server SHALL bind each connected attempt to its initiator before identity, session or vault changes and use it once. A web attempt SHALL be bound by the attempt cookie and finish on the callback; a permission or add-character write SHALL run for the session that started it, under that write's locks. A native attempt SHALL need the app's proof and a single-use code from the approving browser. An admitted completion SHALL keep its attempt slot until it settles, even past expiry.

#### Scenario: Web and native connected completion

- **WHEN** the callback for a live web attempt arrives with the attempt cookie of the browser that started it, or a native app presents the completion code returned from the callback browser automatically or by explicit request together with the matching attempt proof
- **THEN** the server completes that attempt once: every web attempt on the callback, and a native attempt in the app's completion reply, with no web session credential in the redirect URL, the callback page or a JSON reply

#### Scenario: The starting session ends before the write is admitted

- **WHEN** the session that started a web permission or add-character attempt is signed out, unlinked or expired before the callback's write passes its admission check
- **THEN** the write grants and links nothing, and the callback page says the permission wasn't granted or the character wasn't added

#### Scenario: The starting session ends after the write is admitted

- **WHEN** that session is revoked after the callback's write passed its admission check
- **THEN** the write settles under its existing rules, and the revoked session admits no further work

#### Scenario: The character changed EVE accounts

- **WHEN** a web permission or add-character callback finds that the character's EVE owner has changed
- **THEN** the server records the transfer as a native completion would, grants or links nothing, and the page says it wasn't granted or added without saying nothing changed

#### Scenario: A forwarded authorization link cannot yield a session

- **WHEN** a user approves a forwarded CCP authorization link in another browser that lacks the attempt cookie, or a native app lacks the code issued to the consenting browser
- **THEN** no session is issued, no grant is activated and no character is linked, even if the initiator can prove it started the attempt

#### Scenario: A callback from the wrong browser does not use the attempt up

- **WHEN** a callback for a live web attempt arrives with a valid state but another browser's attempt cookie, and the browser that started the attempt then completes its own callback
- **THEN** the first callback is refused before the attempt is claimed and exchanges no code, and the second finishes the attempt

#### Scenario: One client cannot fill the global attempt capacity

- **WHEN** one client reaches its limit for live or completing connected attempts and tries again
- **THEN** it receives a fixed busy result while a second client can still start a sign-in if a global slot is free

#### Scenario: Held completions retain their attempt slots

- **WHEN** valid completions are held at the existing attempt limit and those attempts pass their expiry
- **THEN** another begin at that limit gets busy, and replaying a consumed proof or callback starts no second write
- **AND** as soon as a completion settles, its slot can admit a new attempt

### Requirement: Connected sessions have a fixed lifetime

A new connected session SHALL expire 30 days after issuance by database UTC unless ended earlier. Use SHALL NOT renew it. An upgrade SHALL preserve credentials, signers and deadlines. At eight live sessions per signing character, another sign-in SHALL end that character's least recently used session by approximate activity, unknown first and oldest first on ties. Native apps SHALL resume a saved session only after confirmation by its server.

#### Scenario: An active browser and app both reach expiry

- **WHEN** a pilot uses each session just before its own 30-day deadline and again at the deadline
- **THEN** each admits the earlier use and denies the later one without extending the deadline

#### Scenario: Upgrade with an existing credential

- **WHEN** the server upgrades with a connected session due to expire in one hour
- **THEN** the same credential identifies the same signing character until the original deadline and cannot sign in after it

#### Scenario: Another sign-in reaches the limit

- **WHEN** a ninth session starts for one character while an alt also has a live session
- **THEN** that character's least recently used session ends and the alt's session stays live

#### Scenario: An active browser survives native restarts

- **WHEN** a pilot uses the browser every day and signs in to the native app after each of eight daily restarts, leaving the earlier app sessions unused
- **THEN** the browser stays signed in and the longest unused app session ends

#### Scenario: Unknown activity and equal times

- **WHEN** the limit is reached with two sessions of unknown activity and six with known activity
- **THEN** the older of the two with unknown activity ends, even if a session with known activity was created earlier
- **AND** when all activity times are known and the earliest times tie, the older of those tied sessions ends

#### Scenario: Restart a connected native app

- **WHEN** a native app saves a session, exits and reopens before the end of the session
- **THEN** it can resume the same confirmed session without a new issuance, eviction or change of deadline

### Requirement: Fresh approval names one linked character

A grant or renewal SHALL require fresh EVE approval for the selected character and owner under the original live session. It SHALL NOT change the signing character or main. The approved permissions SHALL exactly match the request and current policy. A stale approval SHALL NOT restore access after removal, detachment, transfer or replacement of that grant.

#### Scenario: A native server approval returns the wrong character or too little access

- **WHEN** a pilot approves server access from a native app, and EVE returns another character or omits the requested permission
- **THEN** the browser page gives that outcome without naming the approved character and delivers a refusal-only code by the chosen method, and the server keeps no CCP credential from that approval
- **AND** redeeming the code in the initiating app reports the specific outcome under the original session and offers a fresh attempt, with no change to a grant, consent, assignment or membership
- **AND** a refusal code cannot authorize a write, be replayed or reveal a name to a different session

#### Scenario: The native refusal page tells the pilot to enter the code

- **WHEN** the pilot chose typed return and the server returns a refusal code after verifying an approval for another character, even if Skills is also missing
- **THEN** above the code the page says "You approved as another character. Enter this code in Kaname, then try again there."
- **AND** for the selected character with missing Skills it says "EVE didn't give Kaname the Skills permission. Enter this code in Kaname, then try again there." instead

#### Scenario: The main approves an alt's permission

- **WHEN** a pilot signed in as the main explicitly allows the alt's Skills request, completes EVE approval as the alt with its verified owner and still has authority
- **THEN** only the alt receives the requested grant, and the existing session and main stay the same

#### Scenario: EVE approves the wrong character

- **WHEN** EVE returns a valid proof for a different character, even one on the same account
- **THEN** the server installs nothing, changes no membership and reports a mismatch rather than replacing either character

#### Scenario: Target eligibility changes while EVE is open

- **WHEN** the target becomes blocked, transfers, is unlinked or is unlinked and linked back before approval is admitted
- **THEN** the old attempt cannot install a grant, restore a link or change a later owner's authority

#### Scenario: The target's own fresh proof reveals a transfer

- **WHEN** a current target approval verifies a different EVE owner for that same character under a still-authorized attempt
- **THEN** the normal verified transfer removes prior authority and records the ownership change, without installing a grant, attaching the new owner or changing the unrelated signer's membership

#### Scenario: The signer is revoked while EVE is open

- **WHEN** the original session expires or is revoked before its web callback or native completion gains admission, even if a replacement signs in through the same character
- **THEN** the attempt changes no grant, assignment or membership and cannot act as the replacement

#### Scenario: The connected app approved the wrong alt

- **WHEN** the verified approval identifies a different character and the original session still has that character on its account
- **THEN** the app names the approved character and the intended one and offers a fresh attempt as the intended character

#### Scenario: The approved character is outside this account

- **WHEN** the verified character is not linked to the account, leaves before disclosure or the app cannot confirm the same membership
- **THEN** the app says “another character” without exposing that character's ID or name, and a replacement session sees no notice

### Requirement: A connected desktop can move reading for a linked character

A connected desktop MAY move reading for a linked, unblocked character other than the signer. Each move SHALL name one target. The original computer SHALL keep the move proof for that server and target. Apply parking, recovery and replay independently per character. Only fresh approval for the correct destination, target, owner and assignment SHALL start reading. A move SHALL NOT sign in another character or send a refresh token between readers.

#### Scenario: Take an alt to this computer

- **WHEN** a pilot signed in through the main confirms a move of an alt with server access to the connected desktop and the server confirms the reservation
- **THEN** the server has stopped reading the alt, and the desktop requests one scoped approval using its own registration, PKCE and local browser return without a typed code or a separate identity sign-in
- **AND** the desktop verifies the approved character, the owner's fingerprint and the original assignment with the server before activation; it does not change the main's authority

#### Scenario: The wrong approval returns to the computer

- **WHEN** a desktop receives a callback for another character, an owner that does not match the reservation, incomplete scopes or an expired request
- **THEN** it cannot install the credential or release the reservation, and it cannot use that callback to change the server's account membership

#### Scenario: Reservation confirmation loses authority

- **WHEN** the session ends or the target loses eligibility before the desktop confirms a reservation after EVE approval
- **THEN** that attempt cannot start reading on the computer and the original computer keeps its recovery proof

#### Scenario: Move back under a different signer

- **WHEN** the original computer parks an alt's local authority, and a pilot signed in as another character on the alt's current account returns the completed reservation with its original proof
- **THEN** the server accepts only the matching target, proof and generation and still cannot read until fresh server authorization as the alt
- **AND** the connected native app uses the native return flow for that approval, with a typed code only if the pilot asks for one

#### Scenario: Wrong computer or server

- **WHEN** a browser, phone or another computer can see a device assignment, or the original computer connects to a different server
- **THEN** the app offers no way to use that device grant, remove it remotely or take over its assignment
- **AND** neither an account session nor a proof issued for a different target grants the server authority to read

#### Scenario: Lost move response and restart

- **WHEN** a press to move a linked character loses the response and another character is selected before recovery
- **THEN** the app does not infer a reader from the timeout, retry the move for the new selection or delete the original proof
- **AND** after restart the saved journal reconciles only its own server, character, proof and epoch under a currently eligible session

#### Scenario: A desktop removes a local permission

- **WHEN** the original computer removes Skills while holding an alt's grant
- **THEN** it stops admitting reads for that grant and discards the local opt-in and credential, without releasing the assignment to the server
- **AND** neither an older approval nor a late refresh can restore it

#### Scenario: An older client records consent while a computer controls the character

- **WHEN** any client asks the server to record Skills consent for a character with a confirmed device assignment
- **THEN** the server refuses, saves no opt-in and leaves the assignment, proof and authority revision unchanged

#### Scenario: Confirmed handover ends server consent

- **WHEN** the server has parked the credential and confirms the handover to the original computer
- **THEN** the assignment and deletion of that character’s server Skills consent commit together, preserving the proof, generation and ability to recover a lost confirmation
- **AND** neither the original computer nor another client shows a second server permission, and giving control back requires fresh EVE approval before server reading resumes

#### Scenario: A handover fails to commit

- **WHEN** the assignment compare fails or deletion of saved consent fails during confirmation
- **THEN** neither change commits, the server cannot dispatch, and the original computer can retry with the same proof

#### Scenario: Existing assignments on upgrade

- **WHEN** an upgrade encounters saved server consent for a confirmed device handover, a move still parking, a server-controlled character, a returned character and one with no assignment
- **THEN** it deletes only consent for the confirmed device handover and advances only that affected revision
- **AND** every proof, generation and interrupted journal remains usable, and a second cleanup changes nothing

#### Scenario: Return wins before an old confirmation arrives

- **WHEN** a delayed handover retry arrives after the original computer has returned control and a fresh server approval has committed
- **THEN** the retry cannot remove the new server consent or change control

#### Scenario: Registration change while another character is controlled here

- **WHEN** the pilot saves a different registration while this computer controls or is moving a character that is not selected
- **THEN** the app refuses the change and keeps that character's existing registration, grant, journal and proof usable for recovery

## ADDED Requirements

### Requirement: Native return has a fixed destination

The server SHALL accept exactly one explicit native return choice when the attempt starts: its fixed HTTP IPv4 loopback path on an unprivileged port, its fixed phone link or a requested code page. It SHALL construct the destination itself, confirm the choice to the app and never accept a replacement from the browser. The web return address SHALL NOT select a native destination.

#### Scenario: An app names a return

- **WHEN** a connected app starts sign-in, a link or permission approval with a valid return choice
- **THEN** the server confirms the choice for that attempt and delivers only to that destination, including when EVE cancels or refuses
- **AND** no native callback issues a session cookie or admits a membership or grant write

#### Scenario: The return is ambiguous or unsafe

- **WHEN** a start omits the native choice, repeats a field, supplies an address, mixes modes, names an unknown choice, gives a port outside 1024 through 65535 or gives a port for a non-desktop choice
- **THEN** the server refuses before reserving an attempt or launching EVE and returns no location, distinguishing a client needing an update from invalid input

#### Scenario: A callback asks for another target

- **WHEN** a callback adds a destination, repeats state or mixes approval with an error
- **THEN** the server neither redirects nor opens an app link, reflects no supplied value and performs no exchange or write

#### Scenario: No live return remains

- **WHEN** a native callback is repeated, arrives at or after expiry, or arrives after server restart or successful release
- **THEN** it gives a fixed finished-or-ended page with no code, redirect, action or claim of success and exchanges nothing

### Requirement: Only the initiating app can redeem a returned answer

An automatic return SHALL carry only a random attempt identifier and single-use completion code as variable data. The server SHALL require the original app proof, matching attempt and action, valid code and any required live initiating session. Five minutes after start it SHALL admit no new completion. A refusal SHALL use a code that cannot authorize a write. Neither polling nor possession of a return address SHALL confer authority.

#### Scenario: Intercept or substitute an answer

- **WHEN** another app receives the link or local request but lacks the app proof, or a caller swaps attempts, actions, codes or acting sessions
- **THEN** it gets no private result, session, membership or permission, and cannot use a refusal to perform a write
- **AND** an incorrect proof or code does not consume a correct pending answer
- **AND** with the correct proof, a wrong code on a live automatic or typed attempt is reported as incorrect, distinct from an ended attempt

#### Scenario: Only the initiating app releases a pending attempt

- **WHEN** the server receives a release request for a native attempt with its ID and the original app proof before completion is admitted
- **THEN** it frees the attempt slot once, discards any held answer and prevents a late EVE exchange from returning or storing a new answer
- **AND** a different proof, a web attempt or a repeated release changes nothing and gets the same acknowledgment

#### Scenario: Release races completion

- **WHEN** a valid release arrives after completion has claimed the attempt but before its write settles
- **THEN** the server keeps the slot through settlement, does not interrupt the write and returns no completion information to the release caller

#### Scenario: Redeem at most once

- **WHEN** two matching completions arrive together, or a pilot retries after losing the first response
- **THEN** at most one completion can issue the session or commit the change, no later reply discloses the issued credential and the admission limits still apply

#### Scenario: Correctable entry versus gone

- **WHEN** the initiating app submits a wrong typed code while its attempt is live, then asks after expiry or consumption
- **THEN** the first answer allows correction, the second reports the attempt gone and neither reveals the expected code

#### Scenario: The refusal reaches the app

- **WHEN** the browser cancels, EVE is unavailable, proof verification fails or the verified grant is unsuitable
- **THEN** on automatic return the initiating app can redeem the specific safe result once, without retaining an EVE grant from the refusal
- **AND** the app does not take a reason, name or success claim from the link itself

### Requirement: Native browser pages describe only confirmed facts

Native pages SHALL use responsive light and dark colors, one hashed style, no script, external requests, caching or referrers. Treat names, EVE errors and app links as untrusted. Escape names. Never reflect upstream text or expose proofs, bearers or EVE tokens. Neither Kaname nor its proxy SHALL log sensitive URLs, redirects, headers, bodies or answers. A phone page SHALL NOT claim that approval opened Kaname or signed the pilot in.

#### Scenario: The computer answers the browser

- **WHEN** the browser reaches the listening app with the right answer
- **THEN** the page names a confirmed sign-in, guest or no-access result, addition or grant only after confirmation, otherwise distinguishes cancellation, failure, uncertainty or an ended wait and tells the pilot to return to Kaname
- **AND** an invalid host, path, method, parameter set or unsolicited request cannot disclose a result or displace the real answer

#### Scenario: The phone browser stays open

- **WHEN** EVE approves a phone attempt and the server verifies the identity
- **THEN** the page says Approved rather than Signed in, tries the link once and keeps Open Kaname available as a full-width link at least 44 pixels high if the browser requires a press
- **AND** a refusal explains what happened without naming a wrong character and provides the return link without claiming the app opened

#### Scenario: A requested code is shown once

- **WHEN** a pilot approves a fresh typed-code attempt
- **THEN** the browser shows approval, a selectable code and a warning to enter it only in the initiating app, and reloading cannot show it again
- **AND** cancellation or failed verification gives no code or link and directs the pilot to cancel in the app

#### Scenario: Unsafe content reaches the callback

- **WHEN** a verified name includes markup, an upstream failure includes sensitive text or the proxy cannot reach the server
- **THEN** no supplied markup executes, the error reflects no sensitive value, no secret appears in logs, and every native page and redirect forbids caching and referrers
