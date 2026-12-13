# esi-sso Specification

## Purpose
Connect an EVE character to Kaname through CCP sign-in. Use one active ESI holder and limit access to the scopes allowed for that character and mode.

## Requirements

### Requirement: Each mode signs in through its own CCP registration

The server SHALL use a confidential authorization code exchange and keep its client secret server-side. Native desktop solo SHALL use authorization code with S256 PKCE and an owner-provided client ID, without a client secret or server connection for standalone sign-in. Each callback SHALL match the registered redirect and a live, unconsumed attempt bound to the initiator.

#### Scenario: Confidential browser sign-in

- **WHEN** CCP returns a valid code and state to the self-host's registered HTTPS callback
- **THEN** only the server exchanges the code using its registration and secret; a web attempt finishes only in the browser that started it, and a native attempt only in the app that started it

#### Scenario: Native desktop sign-in

- **WHEN** CCP sends a valid code and state to `http://localhost:48175/auth/esi/callback` for a solo attempt
- **THEN** the app exchanges the code with its own client ID and verifier, sends no client secret, and does not need a Kaname server

#### Scenario: Replayed, misrouted or abandoned callback

- **WHEN** a callback has missing, duplicated, invalid, expired or spent state, a different destination, or no matching live attempt
- **THEN** it creates no identity or authorization, and it does not exchange a code

#### Scenario: User cancels or callback cannot listen

- **WHEN** the user cancels at CCP or the native loopback listener cannot bind
- **THEN** the app shows a fixed cancellation or callback failure and does not activate a new holder

### Requirement: Connected sign-in verifies the consenting browser

The server SHALL bind each connected attempt to its initiator before identity, session or vault changes and use it once. A web attempt SHALL be bound by the attempt cookie and finish on the callback; a permission or add-character write SHALL run for the session that started it, under that write's locks. A native attempt SHALL need the app's proof and a single-use code from the approving browser. An admitted completion SHALL keep its attempt slot until it settles, even past expiry.

#### Scenario: Web and native connected completion

- **WHEN** the callback for a live web attempt arrives with the attempt cookie of the browser that started it, or a native app presents the completion code the user obtained in the callback browser together with the matching attempt proof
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

### Requirement: Accept only validated CCP character identity

Both modes SHALL accept only a correctly signed CCP access JWT verified against CCP's JWKS. They SHALL check the allowed signing algorithm, issuer, EVE Online audience, exact registration client ID, expiry and character subject. The server SHALL resolve the Kaname account from the verified character and owner. Each session SHALL identify that account and remain bound to its signing character. A CCP access token SHALL NOT serve as a Kaname session credential.

#### Scenario: Valid identity signs in again

- **WHEN** separate valid authorizations identify the same character and owner in the connected flow and the character is still linked to the same account
- **THEN** they resolve to the same Kaname user account and signing character, and privileges come only from server policy

#### Scenario: Invalid signature, key or claims

- **WHEN** a token has an invalid signature, an unsupported algorithm, an unknown key after a bounded JWKS update, an invalid issuer, wrong or missing audience, expired validity, malformed subject or missing owner identity
- **THEN** neither mode establishes identity, activates a credential or sends ESI work using it

#### Scenario: Connected proof expires before committing a mutation

- **WHEN** a sign-in or scope attempt, or the CCP identity it proved, expires before admission to commit
- **THEN** the server refuses it and leaves the session, account, membership, exclusion, grant and holder assignment unchanged

#### Scenario: Fresh scoped authorization commits the grant and holder together

- **WHEN** a valid scoped attempt matches the live signer and policy, and its proof is still fresh at commit admission
- **THEN** the encrypted grant and matching holder assignment commit together, or neither changes

#### Scenario: Owner conflict proof expires before the identity can be blocked

- **WHEN** a verified owner conflict from sign-in, linking, scope authorization or refresh expires after transfer work starts but before admission to commit
- **THEN** the owner, membership, main, connected sessions, opt-ins and holder assignment remain unchanged, and a browser proof also leaves the vault unchanged
- **AND** a definitively rejected refresh grant still follows the existing vault retirement rules; the refresh never accepts its replacement bearer

#### Scenario: CCP rotates its signing key

- **WHEN** a valid token uses a new key that CCP publishes in its JWKS
- **THEN** verification can accept the token after refreshing known keys without accepting an unverified token

#### Scenario: Known character presents another owner

- **WHEN** a fresh verified authorization for a known character proves a different owner hash and the transfer commits
- **THEN** the authorization cannot claim the previous account, reuse its grant, clear a device assignment or expose its private call history

#### Scenario: Definitive refresh verification rejection

- **WHEN** CCP returns a refreshed grant that definitively fails verification for the current authorization
- **THEN** the old authorization cannot supply a bearer or refresh again and requires re-login, even if the server cannot commit a transfer
- **AND** an unverifiable grant is not proof of another owner and cannot transfer the character

### Requirement: Configured scope policy fails closed

Each authorization SHALL request only scopes declared by enabled modules and permitted by the configured policy for the character and mode. Optional classes SHALL require an applicable recorded opt-in. Missing policy or opt-in SHALL grant no scope for that class. A callback or refresh SHALL NOT extend the allowed grant, and a policy or opt-in change SHALL require reauthorization before affected access resumes.

#### Scenario: Enabled module and permitted classes

- **WHEN** an enabled module declares scopes for a required class and for an optional class with a recorded opt-in for the same character and policy revision
- **THEN** the request contains those scopes exactly once and excludes disabled-module and never-requested scopes

#### Scenario: Missing policy or optional opt-in

- **WHEN** policy has no rule for a declared class, or marks it optional without a matching recorded opt-in
- **THEN** neither mode requests or exercises its scope

#### Scenario: Unconfigured solo signs in without skills access

- **WHEN** a desktop user signs in before enabling local skills access, then explicitly enables it for their validated character and authorizes again
- **THEN** the first request contains no skills scope, and only the second request after recording the local policy and opt-in may ask for `esi-skills.read_skills.v1`

#### Scenario: Grant differs from the permitted request

- **WHEN** a signed access token contains an unrequested scope, or a granted scope becomes forbidden before use
- **THEN** the server or native runtime refuses to use that authorization and does not dispatch the scoped call

### Requirement: An active holder can read character skills

The connected and desktop solo modes SHALL allow a signed-in viewer to request their own skills using the generated `GET /characters/{character_id}/skills` operation through the existing scheduler and the active vault credential. The operation SHALL use only the viewer's validated character and the applicable skills scope. A connected app SHALL NOT attempt ESI itself, even if the server is unavailable.

#### Scenario: Scoped read in both modes

- **WHEN** a viewer asks to read skills in connected mode or desktop solo mode and that mode holds a current grant for `esi-skills.read_skills.v1`
- **THEN** the appropriate scheduler admits the generated request for that character and the app can show the typed result

#### Scenario: No authority or no scope

- **WHEN** the requester is signed out, scope is missing, the grant is stale, the other mode holds the character, or the connected server cannot be reached
- **THEN** no ESI request leaves the wrong mode and the app shows a fixed reason without secrets

#### Scenario: The scheduler refuses a skills read

- **WHEN** the connected or solo scheduler refuses to send a skills request
- **THEN** the app explains the refusal using its stable reason and shows the retry time when one is known
- **AND** if the deadline is unknown, the app does not invent one or retry automatically

### Requirement: Handoff parks the source before activating the destination

Kaname SHALL require explicit handoff and confirmed source parking before the destination can activate. Take SHALL require fresh CCP authorization for the same character and ownership generation. After transfer, ordinary Return of a completed reservation can record parking without proving the former owner still owns the character. To activate server ESI, the current owner SHALL separately authorize a fresh grant. Handoff SHALL NOT transfer CCP credentials or bypass a known assignment.

#### Scenario: Take a server-held character solo

- **WHEN** the signed-in character takes the token holder from the server to a desktop device and completes native PKCE for that character and owner
- **THEN** the server stops dispatching and parks its credential before the device can dispatch; later connected requests do not use a server bearer for that character

#### Scenario: Fresh native activation confirms the saved Take

- **WHEN** the original desktop gets fresh native CCP authorization for a completed Take
- **THEN** it activates the grant only after the originating server confirms the exact proof, assignment and current ownership generation under a live session for that character
- **AND** the check does not change the assignment or send a CCP token

#### Scenario: The origin cannot confirm fresh native activation

- **WHEN** the desktop cannot get confirmation of a saved Take, including when the server is offline or does not support the check
- **THEN** it cannot activate or replace the native grant, and it keeps the saved evidence for ordinary Return
- **AND** standalone native authorization and existing native refresh do not require this check

#### Scenario: Cancel or session loss wins before native activation

- **WHEN** the user cancels or loses the captured connected session before the native vault write starts, even if the server already admitted or answered confirmation
- **THEN** a late success cannot activate or replace a native grant, and the original proof and generation remain available for ordinary Return

#### Scenario: Return a device-held character to the server

- **WHEN** the selected desktop device parks its credential and completes ordinary Return with the matching proof and generation, and the current owner completes fresh confidential scoped authorization for the same character
- **THEN** only the server can dispatch once activated and the device cannot continue as a solo holder

#### Scenario: Mismatch, replay or competing destination

- **WHEN** a stale handoff, another device, a different character or an owner outside the required context attempts activation
- **THEN** that attempt cannot activate and cannot consume another destination's authorization

#### Scenario: Interruption at handoff

- **WHEN** parking cannot be confirmed, or the app restarts or the network fails after source parking and before destination activation is confirmed
- **THEN** the destination does not dispatch without confirmed authority, the source does not reactivate on timeout, and resuming cannot create two active holders

#### Scenario: Original device cannot prove it parked

- **WHEN** the server still has a device assignment and the original device or its durable release proof is lost
- **THEN** no login or admin action can reclaim the holder before M7, and the connected app reports that the original device must park before the server can take over

#### Scenario: A standalone device joins the server

- **WHEN** a desktop holds a character solo, the server has no holder assignment for it, the device records its join intent and parks its credential, and the same character and owner complete confidential authorization
- **THEN** the server activates only after that sequence, and refuses this path for a character with any existing assignment

### Requirement: Sign-in and handoff keep credentials out of diagnostics

Kaname SHALL keep bearer and refresh tokens, session credentials, authorization codes, PKCE verifiers, client secrets and vault keys out of logs and error responses. Persisted credentials SHALL be encrypted or stored only as non-reversible verifiers. Public responses SHALL use fixed failure classes. The app's own session SHALL reach a web browser only as an HttpOnly cookie, and a native app only in its completion reply.

#### Scenario: Successful login and later refresh

- **WHEN** the app completes sign-in, rotates a refresh token and performs a scoped call
- **THEN** inspecting persisted records and logs reveals no plaintext credential or key, and the connected app receives no CCP token

#### Scenario: Secret-bearing upstream or malformed input

- **WHEN** a malformed callback or upstream failure contains a secret sentinel in a URL, body, error or header
- **THEN** no sentinel appears in a stored record, log line or public error response

#### Scenario: Web script cannot read the session

- **WHEN** a web sign-in finishes and the app then calls the server
- **THEN** no reply body, page or URL carries the session value, and the session cookie is HttpOnly

### Requirement: The desktop restores local state after a definitively refused take

The desktop SHALL restore prior state only after a definitive refusal. During recovery it SHALL also require saved prior state and proof that the exact intent was never accepted and can no longer be accepted. When the outcome is uncertain, including after an ownership change, it SHALL keep the pending Take and original proof. A refusal SHALL NOT authorize a desktop holder. A pre-transfer Take cannot reopen an old reservation for the new owner.

#### Scenario: A definitive refusal restores the desktop state

- **WHEN** the server definitively refuses a new take before reserving the holder for that device proof
- **THEN** the desktop restores the character state and selection from before the take, and reports the existing blocked notice
- **AND** Return sends no take for the refused intent, and while the same connected session reports a server holder for that character, native skills authorization is blocked

#### Scenario: Recovery restores a refused take after interruption

- **WHEN** the desktop saved a recoverable take and reopens after losing the refusal or exiting before committing its rollback
- **AND** the source confirms that the exact intent was never accepted and a delayed copy cannot be accepted
- **THEN** the desktop restores the previous row or removes only the temporary row, restores the previous selection if the intent still owns it and the prior selection is still valid, and explains in Settings that the take did not go through and a new Take can start under the existing holder rules
- **AND** proof cleanup starts only after the local transaction commits. If the delete cannot be confirmed, the unused proof stays tracked for cleanup without changing the new-Take notice. A failed transaction leaves the intent and proof available and does not show that notice.

#### Scenario: Reconciliation and a delayed take cannot both win

- **WHEN** reconciliation of an exact intent and a delayed take for that intent reach the source in either order under an unchanged ownership generation
- **THEN** if reconciliation confirms non-acceptance first, the delayed take cannot park or reserve the holder
- **AND** if the take committed first, the source does not confirm non-acceptance and the original proof can resume parking or recover its matching reservation

#### Scenario: An uncertain take keeps the original proof

- **WHEN** the original outcome is unconfirmed, including after a lost or malformed reply, timeout, generic refusal, later authentication rejection, wrong source, or a source that cannot prove what happened to that intent
- **THEN** the desktop keeps the pending take and original proof across restart, and does not activate a desktop grant
- **AND** any resume uses the same proof; only the ownership generation that began the Take can recover a committed reservation through replay

#### Scenario: A pending recovery explains what a retry may not settle

- **WHEN** the desktop retries an epoch-bound take through Take or Return and receives the source's pending reply
- **THEN** Settings explains that the take remains unconfirmed and another retry may not settle it
- **AND** it offers no reset and retains the journal and original proof

#### Scenario: A pre-upgrade take cannot fabricate prior state

- **WHEN** the desktop opens a pre-upgrade journal without a saved prior state for a pending take
- **THEN** it retains the original row and proof and does not fabricate a previous character or selection
- **AND** under an unchanged ownership generation it can recover a matching reservation as before

### Requirement: An inconclusive viewer refresh preserves the last known holder

When a connected viewer refresh cannot establish the holder state, the app SHALL keep the last verified viewer for the same session and apply the existing desktop holder check to it. An inconclusive reply SHALL neither sign the viewer out nor grant desktop authorization. The viewer route SHALL report a temporary session lookup error as unavailable, not as sign-in required, and SHALL NOT expose the error or a credential.

#### Scenario: The holder check survives a failed refresh

- **GIVEN** the last verified viewer has a holder for the selected desktop character and the desktop has no matching reservation
- **WHEN** a viewer refresh after Take or Return fails or the reply cannot establish the viewer's holder state
- **THEN** the connected viewer and last known holder stay available, and the desktop does not start native skills authorization for that character

#### Scenario: A confirmed viewer update replaces the holder view

- **WHEN** a viewer refresh verifies a new holder state for the current session, including a viewer with no holder assignment
- **THEN** the desktop applies its holder check to the new state instead of the previous one

#### Scenario: A confirmed invalid session ends the connected view

- **WHEN** the viewer route confirms that the current session is no longer valid
- **THEN** the app signs the connected viewer out and no longer uses that session's holder information

#### Scenario: A temporary lookup error is not session invalidation

- **WHEN** the viewer route cannot complete the session lookup because of a temporary error
- **THEN** the route reports unavailability without reporting that sign-in is required or exposing the lookup error or a credential

#### Scenario: Sign-out wins over an in-flight refresh

- **WHEN** the user signs out before a viewer refresh completes
- **THEN** the app clears the connected viewer and the late reply cannot restore it or its holder information

### Requirement: The desktop removes unreferenced handoff proofs safely

The desktop SHALL track handoff proofs still referenced at upgrade or created afterward. It SHALL remove tracked proofs only after no committed character journal or take rollback snapshot references them, and retry on reopen if cleanup did not finish. Cleanup SHALL NOT change holder state, delete untracked legacy entries, or disclose proofs or keyring errors. This guarantee covers the journal and exact-key requests, not interruption inside the secure-storage backend.

#### Scenario: A finished transition leaves an unused proof

- **WHEN** a committed take rollback or reservation leaves a tracked proof unreferenced
- **THEN** the proof is absent from the keyring by the next successful credential-store reopen with working secure storage
- **AND** the committed character, selection and holder outcome do not change during cleanup

#### Scenario: Cleanup is interrupted or the keyring refuses deletion

- **WHEN** the app exits after SQLite drops the last reference but before cleanup finishes, or the keyring refuses deletion
- **THEN** the committed journal outcome stands and, once keyring calls return, cleanup failures do not prevent reopening an otherwise usable credential store
- **AND** when secure storage permits deletion on a later open, the desktop removes the unused proof or confirms it is already absent, without exposing the proof or raw keyring error

#### Scenario: A live or pending journal still needs its proof

- **WHEN** cleanup encounters a proof referenced by a character journal or take rollback snapshot, including a pre-upgrade pending journal without a snapshot
- **THEN** the desktop keeps the proof, journal and snapshot unchanged
- **AND** a later resume or confirmed rollback can use the same proof as before cleanup

#### Scenario: A legacy key has no known journal reference

- **WHEN** the desktop upgrades a journal that shares secure storage with a proof that was already orphaned before upgrade
- **THEN** cleanup leaves that key and all non-proof keys untouched while tracking proofs the journal still references

#### Scenario: An unverified store deletes nothing

- **WHEN** the install key does not verify, the journal schema is unsupported, or migration fails
- **THEN** the store does not open and cleanup neither writes nor deletes any secure-storage entry

#### Scenario: A proof that was never committed is removed later

- **WHEN** a new proof is tracked but the handoff journal never commits a reference to it, whether or not the keyring write finished
- **THEN** on the next open with working secure storage, the desktop removes the proof or confirms it is already absent, and stops tracking it
- **AND** if the keyring cannot establish absence, the desktop keeps tracking it without blocking access to an otherwise usable journal once the call returns

### Requirement: Windows secure-storage mutations preserve committed credentials

On a local Windows store under the installation lock, a process exit during an exact-key write or deletion SHALL leave the complete old or new credential set, with unrelated entries intact. The desktop SHALL read existing data without migration. Unreadable, undecryptable, or undecodable data SHALL cause failure without deletion, overwrite, or secret disclosure. This excludes power loss, restored backups, and writers that bypass the lock.

#### Scenario: A Windows mutation publishes a complete credential set

- **GIVEN** a Windows desktop has an existing encrypted credential set with an install key and handoff proofs
- **WHEN** the app successfully writes or deletes one entry and reopens secure storage
- **THEN** it reads the complete new set, including each unrelated entry unchanged

#### Scenario: Windows exits during a credential mutation

- **GIVEN** a Windows desktop holds a committed set of credentials
- **WHEN** its process exits during an exact-key write or deletion, before or after publishing the new set
- **THEN** on reopen the desktop reads the complete old set before publication or the complete new set after publication
- **AND** it reads credentials only from the committed file. A staged file, complete or not, is never read or promoted to the committed file, even when no committed file exists

#### Scenario: An unreadable Windows credential file stays intact

- **WHEN** the committed Windows credential file cannot be read, decrypted, or decoded
- **THEN** the operation fails without deleting or overwriting that file, treating it as empty, or exposing a credential in the result or diagnostics

### Requirement: The source bounds closures of unused desktop take epochs

Unused Take epochs SHALL close at most once per 60 seconds per character. Measure at the holder row lock just before writing; lock wait does not count, and time before commit acknowledgment may count. The limit SHALL survive restart. It SHALL NOT apply to prepare, an eligible start or a reply from committed evidence. Closure and proof of non-acceptance SHALL require the intent's ownership generation. Otherwise the source SHALL NOT confirm non-acceptance.

#### Scenario: A new closure can commit at the cooldown boundary

- **GIVEN** an authenticated viewer's character remains server-held after a previous epoch closure
- **WHEN** the viewer's eligible reconciliation obtains the holder row lock at or after 60 seconds from the previous closure's guarded write time
- **THEN** the source can close that epoch without changing holder generation, phase or proof and can confirm its non-acceptance

#### Scenario: Repeated closures cannot advance the current epoch during the cooldown

- **WHEN** one or more requests would close a new unused epoch for the same character before the cooldown ends, including after a server restart
- **THEN** the source does not write a closure or advance the epoch and reports pending for that intent
- **AND** another character can still close its own eligible epoch

#### Scenario: Waiting for the holder row does not consume the cooldown

- **WHEN** a closure waits for the holder row lock before making its guarded write
- **THEN** the next closure cannot write until 60 seconds after the first operation obtained the lock, even if its request began earlier

#### Scenario: A lost closure reply can be retried during the cooldown

- **WHEN** a proven closure's reply is lost and the same intent retries while the committed epoch still proves its non-acceptance under the current ownership generation
- **THEN** the source confirms the exact non-acceptance without another closure write

#### Scenario: The cooldown does not block an eligible start

- **WHEN** an eligible start arrives for the current epoch while further closure writes are limited
- **THEN** the source does not prevent the start from parking the source and reserving its holder under the existing rules
- **AND** a later reconcile does not close or cancel the accepted take

#### Scenario: Only committed evidence confirms non-acceptance

- **WHEN** a reconcile or start arrives for an epoch-bound take intent
- **THEN** the source first answers from matching committed evidence for that intent and current ownership, before it checks the cooldown or writes a closure
- **AND** a cooldown, ownership change or guarded write that matches no row leaves the outcome unproven, so the source reports pending and does not confirm non-acceptance
- **AND** a database error also never confirms non-acceptance; the route answers it as unavailable, and the desktop keeps the take and its original proof

### Requirement: Connected authority follows the signing character

The server SHALL derive ESI grants, opt-ins and holder authority from the session's own verified signing character. A link or main change SHALL NOT grant ESI authority held by another character on the same account. Serverpod authentication SHALL NOT grant the former administrator scope. Module capabilities follow the live account rules in `groups-and-capabilities`.

#### Scenario: The opted-in alt keeps its own policy

- **WHEN** an alt with an applicable opt-in joins an account and signs in through that alt
- **THEN** the alt retains that opt-in and its existing holder rules, and the account's other characters do not receive the alt's opt-in

#### Scenario: An unlisted alt signs in to an account with an allowlisted main

- **WHEN** a character outside the bootstrap list signs in to an account whose main already established the first administrator
- **THEN** neither linked sign-in has a Serverpod administrator scope, and both can use the account's module capabilities while their signing sessions remain live
- **AND** the alt's ESI scope and holder checks still use the character that signed in

### Requirement: Connected operations recheck the signing session at admission

Connected admissions SHALL require a live signing session. Expired, revoked, blocked or detached sessions SHALL NOT start ESI work, change holders or authorize static-data writes. Work already admitted SHALL follow its existing rules. At or after expiry by database UTC, the admission read SHALL deny access. The server SHALL delete the exact session and commit before confirming expiry. That deletion SHALL stay final. On commit failure the server SHALL NOT admit work or confirm expiry.

#### Scenario: Expiry recorded at admission survives a backward clock step

- **WHEN** a protected admission read reaches the exact session's expiry and commits its deletion, then the database clock steps back and the server restarts
- **THEN** the former bearer cannot admit work, even if the caller never received the expiry reply
- **AND** other sessions that have not expired can still admit work

#### Scenario: The database clock steps back before expiry is recorded

- **WHEN** the database clock crosses a session's expiry and steps back before any expiry deletion commits
- **THEN** the next admission uses the current database time. It does not treat the unrecorded crossing as a terminal expiry

#### Scenario: An expiry deletion does not commit

- **WHEN** a protected admission read finds the session expired but cannot commit deletion
- **THEN** the request starts no protected work, and the explicit viewer check reports unavailability rather than confirmed expiry

#### Scenario: Work already admitted can finish after unlink

- **WHEN** unlink commits after the signing session passed the protected admission check for an ESI call
- **THEN** the call follows its existing completion rules, and the revoked session cannot admit another call

#### Scenario: Unlink wins before holder admission

- **WHEN** a holder request reaches its admission check after its signing session was revoked by unlink
- **THEN** it neither changes the assignment nor confirms a holder transition using that former session

#### Scenario: Unlink wins before static-data mutation admission

- **WHEN** a static-data mutation reaches its admission check after unlink revoked its allowlisted signing session
- **THEN** the mutation is denied, without acquiring durable job ownership or writing the setting

#### Scenario: A competing static-data mutation reserves while authority is checked

- **WHEN** one valid admin request is checking its live session and a distinct request reserves the job slot
- **THEN** the first request uses the existing busy or running response, without another reservation or an invariant failure

#### Scenario: An admitted refresh observes a signed owner conflict after unlink

- **WHEN** a refresh begun before unlink later returns verified claims for a different owner, its pinned ownership and vault grant generations are still current, and the proof is fresh at transfer admission to commit
- **THEN** the server rejects the grant and applies the transfer without restoring membership or changing the holder assignment

#### Scenario: Scoped completion or a skills read refuses after transfer

- **WHEN** scoped completion or a connected skills read returns a refusal that can follow a verified transfer
- **THEN** the app checks the captured viewer and drops it and its private views only on confirmed revocation
- **AND** a live or temporarily unavailable viewer check keeps the same session and mounted private views, even if it reports a different holder

### Requirement: Verified transfer removes prior server ESI authorization

Kaname SHALL require fresh CCP proof and the proofs for the connected operation that supplied it. In the same commit as the owner, membership and session changes, Kaname SHALL delete the character's server opt-ins and erase its server vault credentials and refresh lease. It SHALL retain a credential-free vault record if one exists and ensure former grants cannot match a later authorization. It SHALL NOT install a grant during transfer.

#### Scenario: Transfer clears existing ESI authority

- **WHEN** a verified transfer commits for a character with server opt-ins and a vault credential
- **THEN** those opt-ins and the encrypted credential and lease are absent, the old grant cannot produce an access token, and the new session requires fresh scoped authorization and any applicable opt-in before server ESI

#### Scenario: Failure rolls the transfer back

- **WHEN** a transfer fails before commit after attempting to write the changed owner, membership or authorization
- **THEN** no partial transfer commits, no new session is returned, and no replacement token from the failing proof becomes usable
- **AND** a refresh whose returned grant was definitively rejected still follows the existing vault retirement rules

#### Scenario: Transfer orders with an old opt-in or scoped grant write

- **WHEN** a write from the prior signing session races with a transfer
- **THEN** if the write commits first, transfer removes the saved opt-in or grant
- **AND** if transfer commits first, the former session cannot save either, even if it passed an earlier check

#### Scenario: A legacy blocked identity needs a new mismatching proof

- **WHEN** the upgrade finds an identity that was already blocked for an owner conflict
- **THEN** the upgrade does not transfer or unblock it, and a proof matching its stored owner cannot sign in
- **AND** a fresh verified proof for a different owner can transfer it through the normal path

### Requirement: Delayed proof cannot reverse a committed transfer

Kaname SHALL order browser attempts by start and sample that order under the character write lock before committing a transfer. On commit, the fence SHALL refuse proofs from attempts at or below the sample for that character only. A refused proof SHALL NOT change ownership, issue a session or remove new authority. A refresh SHALL remain bound to the ownership generation it observed before the exchange.

#### Scenario: Two connected browser attempts complete out of order

- **WHEN** a browser attempt for the former owner starts at or before another attempt samples the character's transfer fence, and submits its still-valid proof after that transfer commits
- **THEN** the former attempt cannot change the owner, detach the character again, sign into the old or new account, or remove the new owner's authority
- **AND** a separate character's pending attempt can complete

#### Scenario: A browser attempt starts after the transfer fence is sampled

- **WHEN** an ordinary connected sign-in starts after the character's transfer fence is sampled but before the transfer commits
- **THEN** the committed fence does not by itself refuse the later attempt
- **AND** once the transfer commits, a fresh verified proof of a different owner can apply another transfer

#### Scenario: An old refresh completes after transfer

- **WHEN** a refresh from an old generation completes after a transfer, whether it reports the old or the new owner hash
- **THEN** that refresh cannot change either owner's Kaname identity or publish or erase a grant for the new generation

#### Scenario: A later CCP sign-in can verify another transfer

- **WHEN** a new ordinary sign-in starts after a transfer and CCP freshly proves a different owner, including a previously observed hash
- **THEN** Kaname can apply another transfer without reusing either earlier account or ownership generation

### Requirement: Transfer preserves a known device holder

Transfer SHALL NOT change the holder assignment, generation or proof. The server SHALL keep ESI blocked while a device assignment remains or a move to that device is unresolved. A Take SHALL authorize only the ownership generation that initiated it. A completed reservation can be returned only through ordinary Return with a live character session and the original device's proof that it parked. Kaname SHALL NOT offer verified reclaim of these assignments before M7.

#### Scenario: A transferred character signs in while the original device holds it

- **WHEN** the new owner signs in and a device assignment still exists
- **THEN** sign-in succeeds without a server grant, and scoped authorization or a different device cannot take or reset that assignment

#### Scenario: The original device completes ordinary Return after transfer

- **WHEN** the original desktop saved its completed reservation before transfer, parks its credential, and uses the saved proof and generation with a live connected session for the character
- **THEN** ordinary Return can release the assignment, and only a fresh scoped authorization may enable server ESI afterward
- **AND** a blocked native grant after a verified owner mismatch does not stop the original device from parking and returning the saved assignment

#### Scenario: The hash matches a previous ownership generation

- **WHEN** a character has transferred away and back to the same CCP owner hash, and the desktop attempts fresh activation with the reservation saved before those transfers
- **THEN** the server refuses confirmation even though the owner fingerprint and saved proof match
- **AND** ordinary Return remains available with its original proof and assignment generation

#### Scenario: An old Take is retried after transfer

- **WHEN** a pre-transfer Take intent or reservation is replayed with a new owner's session
- **THEN** it cannot park a newly installed server grant or authorize a device for the new owner
- **AND** Kaname reports pending rather than non-acceptance where it cannot establish whether the old Take committed

#### Scenario: The original device cannot complete ordinary Return

- **WHEN** the original device or proof cannot complete Return for a remaining device assignment or unfinished transfer to the device
- **THEN** Kaname leaves the assignment in place and server ESI remains blocked

#### Scenario: Transfer wins before the final Take reservation write

- **WHEN** a Take has entered parking, but transfer commits before the server can record the device reservation
- **THEN** the former Take obtains no completed reservation or owner fingerprint; the holder remains unresolved, and ordinary Return cannot release it

#### Scenario: The device reserve commits first but its reply is lost

- **WHEN** the server commits the reservation but the reply is lost before the original desktop saves it, and that desktop reopens its `taking` journal after transfer
- **THEN** transfer leaves the committed assignment intact and the desktop's Take replay stays pending without a new owner fingerprint
- **AND** the desktop keeps its original proof and sends no release on Return. Server ESI stays blocked.

### Requirement: Sign-in requests identity only

A connected or native sign-in, and a link of another character, SHALL request no ESI scope from CCP. Only a separate permission request for an enabled module SHALL request scopes, under the configured policy.

#### Scenario: Plain sign-in

- **WHEN** a pilot starts sign-in on the web or in a native app
- **THEN** the CCP authorization URL names no scope

#### Scenario: A sign-in token carries a scope

- **WHEN** a sign-in's verified token lists any scope
- **THEN** the server refuses it as granting more than requested and creates no session

### Requirement: The web callback route keeps the attempt guarantees

Web attempts SHALL keep the earlier guarantees on the callback route: the attempt cookie binds the attempt to its browser, a callback is used once, an attempt expires five minutes after it starts, the global and per-client attempt limits and the exchange limit apply, the callback and its replies are not logged, and every reply is sent with `Cache-Control: no-store` and `Referrer-Policy: no-referrer`.

#### Scenario: A second callback with the same state

- **WHEN** a callback for a web attempt that has already been claimed arrives again, even with the right cookie
- **THEN** it is refused with the fixed failure and no second exchange or session is made

#### Scenario: An expired attempt

- **WHEN** the callback for a web attempt arrives five minutes or more after the attempt started
- **THEN** it is refused, exchanges no code and sets no session cookie

#### Scenario: Exchanges at their limit

- **WHEN** the server is already exchanging the maximum number of codes and another callback arrives
- **THEN** that callback gets the fixed busy page and its attempt stays unclaimed

#### Scenario: Nothing on the callback is logged

- **WHEN** a callback with a code, state and cookie is handled, whether it succeeds or fails
- **THEN** no request or session log entry records its URL, cookie or reply

#### Scenario: Callback replies are neither cached nor referred

- **WHEN** the callback replies with a page, success or failure
- **THEN** the reply carries `Cache-Control: no-store` and `Referrer-Policy: no-referrer`

#### Scenario: The proxy logs no cookie

- **WHEN** requests carrying a session cookie and a callback code pass through the shipped proxy, including one the server behind it fails
- **THEN** no proxy log line holds the cookie value, the code or the callback URI

### Requirement: Connected sessions have a fixed lifetime

A new connected session SHALL expire 30 days after issuance by database UTC unless ended earlier. Use SHALL NOT renew it. An upgrade SHALL preserve credentials, signers and deadlines. At eight live sessions per signing character, another sign-in SHALL end that character's least recently used session by approximate activity, unknown first and oldest first on ties. Native apps SHALL keep the credential only in memory.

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

- **WHEN** a native app exits and reopens before the end of the session
- **THEN** it has no saved credential to resume that session

### Requirement: Session descriptions protect device privacy

The server SHALL keep only browser or app and OS families as labels, never raw user agents, addresses, computer names or device IDs. Labels SHALL NOT affect authorization. Unknown details SHALL remain unknown. Approximate use belongs to a session, not a device. After releasing admission locks, the server SHALL sample use in a separate transaction. Sampling failures SHALL NOT change authentication or call results.

#### Scenario: Activity cannot be recorded

- **WHEN** an authenticated call is admitted and its activity update then fails or times out
- **THEN** the call returns its own result, the session stays live and its stored activity is unchanged

#### Scenario: Browser and connected app use the same character

- **WHEN** a browser signs in and a connected app later signs in and uses its session
- **THEN** each session has its own client description and activity, with no browser version, system version, device identifier or network address

#### Scenario: Old or unrecognised client

- **WHEN** no trustworthy family can be inferred or an older session lacks a usage time
- **THEN** the session remains manageable without echoing supplied text or fabricating details

#### Scenario: A session is denied

- **WHEN** a caller supplies a revoked credential or names a session that differs from its cookie
- **THEN** the call cannot update another session's activity or revive the revoked session
