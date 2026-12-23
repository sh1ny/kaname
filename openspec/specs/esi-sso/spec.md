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

- **WHEN** a valid scoped attempt matches the selected linked character, its owner, the initiating live session and policy, and its proof is still fresh at commit admission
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

Authorization SHALL request only enabled modules' declared scopes allowed by the organisation's saved sharing policy. Optional classes require matching recorded consent. An explicit Allow for one connected target MAY record consent on that attempt alone. Only success commits it for reads. Missing policy or consent grants nothing. Callback or refresh SHALL NOT extend the allowed grant. Changed policy or consent requires fresh approval for affected access.

#### Scenario: Enabled module and permitted classes

- **WHEN** an enabled module declares scopes for a required class and for an optional class with a recorded opt-in for the same character and the same Skills level
- **THEN** the request contains those scopes exactly once and excludes disabled-module and never-requested scopes

#### Scenario: Missing policy or optional opt-in

- **WHEN** no policy is saved and no valid server setting waits to be copied, or the policy in force has no rule for a declared class, or marks it optional with neither a matching recorded opt-in nor an explicit Allow on this attempt
- **THEN** neither mode requests its scope
- **AND** no read exercises an optional scope without a matching committed opt-in

#### Scenario: Unconfigured solo signs in without skills access

- **WHEN** a desktop user signs in before enabling local skills access, then explicitly enables it for their validated character and authorizes again
- **THEN** the first request contains no skills scope, and only the second request after recording the local policy and opt-in may ask for `esi-skills.read_skills.v1`

#### Scenario: Grant differs from the permitted request

- **WHEN** a signed access token contains an unrequested scope, or a granted scope is forbidden before the read is admitted
- **THEN** the server or native runtime refuses to use that authorization and does not dispatch the scoped call

#### Scenario: Optional permission with no previous consent

- **WHEN** the pilot asks to allow Skills for a linked target under an optional rule
- **THEN** only this attempt may request the declared Skills scope for that target, and only matching, fresh approval commits the opt-in with the grant
- **AND** cancellation, denial or a policy change cannot activate a credential by recording consent alone

#### Scenario: Approval with too little access

- **WHEN** EVE returns a correctly signed token for the selected character with fewer scopes than requested
- **THEN** the new grant is refused as a whole, the app names the missing permission in words and no scope identifier appears on screen

### Requirement: An active holder can read character skills

Read skills SHALL use the generated `GET /characters/{character_id}/skills` operation through the active reader's scheduler and credential for the chosen linked, unblocked character or the validated solo character. It requires the Skills scope. Only the original computer MAY dispatch locally under its own device grant. A connected app SHALL NOT call ESI for a server-held character, even if the server is unreachable.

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

#### Scenario: Read a linked alt's skills

- **WHEN** a pilot signed in through the main requests an unblocked alt's skills with a current server grant
- **THEN** the scheduler uses the alt's credential, character and budget, not the main's, and the result identifies the alt

#### Scenario: Authority changes before dispatch admission

- **WHEN** the target is unlinked, transferred, blocked or loses the grant before admission, or the acting session ends first
- **THEN** no read is admitted and the app does not substitute the signing character's data

### Requirement: Handoff parks the source before activating the destination

Kaname SHALL require explicit handoff and confirmed source parking before the destination can activate. Take SHALL require fresh CCP authorization for the same character and ownership generation. After transfer, ordinary Return of a completed reservation can record parking without proving the former owner still owns the character. To activate server ESI, the current owner SHALL separately authorize a fresh grant. Handoff SHALL NOT transfer CCP credentials or bypass a known assignment.

#### Scenario: Take a server-held character solo

- **WHEN** a pilot takes the selected character from the server to a desktop device and completes native PKCE for that character and owner
- **THEN** the server stops dispatching and parks its credential before the device can dispatch; later connected requests do not use a server bearer for that character

#### Scenario: Fresh native activation confirms the saved Take

- **WHEN** the original desktop gets fresh native CCP authorization for a completed Take
- **THEN** it activates the grant only after the originating server confirms the exact proof, assignment and current ownership generation under a live session of the account to which that unblocked character is linked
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

Transfer SHALL NOT change the holder assignment, generation or proof. The server SHALL keep ESI blocked while a device assignment remains or a move to that device is unresolved. A Take SHALL authorize only the ownership generation that initiated it. A completed reservation can be returned only through ordinary Return with a live session on the eligible target's current account and the original device's proof that it parked. Kaname SHALL NOT offer verified reclaim of these assignments before M7.

#### Scenario: A transferred character signs in while the original device holds it

- **WHEN** the new owner signs in and a device assignment still exists
- **THEN** sign-in succeeds without a server grant, and scoped authorization or a different device cannot take or reset that assignment

#### Scenario: The original device completes ordinary Return after transfer

- **WHEN** the original desktop saved its completed reservation before transfer, parks its credential, and uses the saved proof and generation with a live connected session on the character's current account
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

A connected or native sign-in, and a link of another character, SHALL request no ESI scope from CCP. Only a separate permission request for an enabled module SHALL request scopes, under the saved sharing policy.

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

### Requirement: Connected character actions require the live actor and the eligible target

A grant, read or move SHALL require the exact live signing session and a linked, unblocked target on its account at admission. Only that target's own policy, opt-in, grant, ownership and reading assignment SHALL apply. Neither linking nor choosing a main SHALL copy authority between characters. Server authentication SHALL grant no administrator scope. Module capabilities follow `groups-and-capabilities`.

#### Scenario: The opted-in alt keeps its own policy

- **WHEN** an alt with an applicable opt-in joins an account and signs in through that alt
- **THEN** the alt retains that opt-in and its existing holder rules, and the account's other characters do not receive the alt's opt-in

#### Scenario: An unlisted alt signs in to an account with an allowlisted main

- **WHEN** a character outside the bootstrap list signs in to an account whose main already established the first administrator
- **THEN** neither linked sign-in has a Serverpod administrator scope, and both can use the account's module capabilities while their signing sessions remain live
- **AND** the alt's ESI scope and holder checks still use the alt rather than the main

#### Scenario: A client supplies a different account's character

- **WHEN** a client targets a missing, blocked or foreign character for approval, reading or movement
- **THEN** the server refuses without disclosing foreign membership, contacting EVE on its behalf or changing the character, session or assignment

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

### Requirement: Remove one character permission in Kaname

A live account session SHALL be able to remove each server permission or leftover consent separately without a new EVE approval, even under a required rule. A successful removal SHALL erase that grant and opt-in, stop new reads and require fresh approval. Kaname SHALL NOT request revocation from EVE or remove unrelated authority. Only the original computer SHALL control a device-only grant.

#### Scenario: Remove required Skills

- **WHEN** the pilot removes the linked alt's required Skills permission while signed in through the main
- **THEN** a subsequent read cannot use its former credential, the server retains no usable grant or opt-in for that permission, and the main and alt stay linked with their other access unchanged

#### Scenario: Remove optional Skills and approve again

- **WHEN** the pilot removes optional Skills and later opts in again
- **THEN** no read is allowed until fresh matching EVE approval succeeds for that target under the current policy

#### Scenario: A late exchange races removal

- **WHEN** a permission callback, native completion or refresh started before removal and returns afterward
- **THEN** it cannot restore the removed grant or overwrite a later fresh one

#### Scenario: Removal fails before commit

- **WHEN** the store cannot commit removal
- **THEN** no partial removal takes effect and the pilot sees no success claim

#### Scenario: Local removal

- **WHEN** the pilot removes local Skills on the original computer
- **THEN** that computer stops new reads until fresh approval without releasing the assignment to the server

#### Scenario: Remove access for a blocked target

- **WHEN** an unblocked signer removes saved server Skills access for a blocked character still linked to the account
- **THEN** the permission and consent are gone without unblocking the target, enabling a new read or changing the assignment

#### Scenario: Removal overtakes an admitted read

- **WHEN** removal commits while a previously admitted call is still waiting for EVE
- **THEN** the committed removal prevents every later admission and a delayed response cannot republish the authorization
- **AND** the outstanding call retains its original receipt attribution

#### Scenario: The server removal reply is lost during parking

- **WHEN** the request to remove remaining server access during parking has no confirmed outcome
- **THEN** the app says access may still be saved, offers a new check and never repeats the removal or cancels the move

#### Scenario: Remove while a move is still parking

- **WHEN** a pilot removes saved server Skills after the server records a move to a computer but before it confirms parking
- **THEN** the server credential and consent are gone, no server read can start and the app describes only the server access it erased
- **AND** the original computer can finish or recover the same move using the saved proof, including after a server restart

#### Scenario: The move finishes before removal

- **WHEN** the server confirms the device assignment after the pilot opens a server removal confirmation but before removal is admitted
- **THEN** the stale removal is refused, no device access changes and a fresh check reports the current controller

### Requirement: Removing access does not require the server to allow new grants

A pilot with removal authority SHALL be able to remove a saved server Skills permission even when its policy is missing, invalid, disabled or forbids that class. Kaname SHALL NOT grant or read under an unusable rule or delete a device credential in response to that server request.

#### Scenario: An existing grant outlives the policy

- **WHEN** a signed-in pilot opens the linked character with an existing server permission while the install's policy cannot authorize Skills
- **THEN** the app shows that a permission was saved and offers Remove, but neither Allow nor Read skills
- **AND** after confirmed removal, restoring the old policy cannot restore access without fresh EVE approval

#### Scenario: Rules missing on a server with no saved permission

- **WHEN** no previous server access is saved and no policy permits Skills
- **THEN** the app explains why Skills is unavailable without offering a nonexistent permission to remove

#### Scenario: A valid policy disables Skills

- **WHEN** the server has a valid policy that disables the module or never requests Skills
- **THEN** the app does not claim that the server has no rules, offers no new approval or read, and still allows an authorized pilot to remove an existing server permission

#### Scenario: A computer controls the character instead

- **WHEN** the server has no scope policy and a computer holds the assignment
- **THEN** that server policy neither erases the computer's grant nor lets another session revoke it

#### Scenario: A new owner opens a transferred character

- **WHEN** the new owner opens a character whose previous owner had granted Skills and no new permission or consent exists
- **THEN** the app shows no saved permission and offers no Remove, even if the previous assignment metadata remains

#### Scenario: Consent exists without a grant

- **WHEN** the server has a recorded Skills opt-in but no matching saved grant for this owner
- **THEN** the pilot can clear that consent, the app reports no current approval for reading without asserting whether EVE ever approved it, and consent alone enables neither reading nor moving
- **AND** an earlier pending approval cannot restore the cleared consent

#### Scenario: Control returned without a new approval

- **WHEN** a computer gives control back and only parked credentials or historical assignment fields remain
- **THEN** the app offers fresh approval where permitted and does not show Remove for a nonexistent grant

### Requirement: The selected character cannot fall back to the signer

An account operation SHALL address exactly one linked character of the authenticated account. A mistaken reference, a malformed reply, a server without target support or an intervening change of session SHALL NOT redirect an action to the signing character, main or another local character. The app SHALL discard late private results when their server, session or target is no longer current.

#### Scenario: An older server understands only signer operations

- **WHEN** an app tries to use another character's permissions, read or move on a server that does not support a target
- **THEN** no existing signer-only operation runs as a substitute and the app claims no successful change

#### Scenario: A changed character list does not revive an attempt

- **WHEN** a character leaves and rejoins the same account, even under the same EVE owner, before an earlier approval finishes
- **THEN** that approval cannot install a grant, record consent, transfer the character or start a move for the new membership

#### Scenario: Two approvals or a replay arrive out of order

- **WHEN** an approval commits and another pending completion still refers to the previous authority
- **THEN** only the committed grant is available, and no completion can change the actor's sign-in or another character's permission

#### Scenario: A different session replaces the actor

- **WHEN** another session signs in through the same character while a detail, removal, move or read response for the former session is outstanding
- **THEN** the app never presents that response as the new session's data or repeats its operation under the new credential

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

### Requirement: Reading status distinguishes control from current activity

The app SHALL show only the reading state it can establish for the selected character. A confirmed reservation SHALL identify who controls the assignment, not whether a remote credential works. Kaname SHALL NOT gather a computer name or a new activation report.

#### Scenario: Another computer controls reading

- **WHEN** a desktop has a confirmed assignment and the pilot opens the character on another device, before or after local approval or local removal
- **THEN** the other device shows “Another computer” in all three cases, with no machine name, claim of current activity, permission status or remote grant controls

#### Scenario: An unfinished move is known

- **WHEN** the server knows that parking is still in progress, or the original computer has an unfinished move in its own journal
- **THEN** the app can describe that move as unfinished, and only the original computer can continue it

#### Scenario: The computer parked but missed the reply

- **WHEN** the original computer parks, the server accepts Return, another session completes fresh server approval and the original computer misses the release response
- **THEN** the original computer says it could not confirm Return, never that nobody is reading, and a check of the same release does not disturb the new grant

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

### Requirement: Stopping local access is not a release

Only the original computer SHALL be able to stop and erase its local grant for a server-blocked character. It SHALL retain the assignment and original proof. The server SHALL NOT release a blocked target through a different signer. When the target becomes eligible again, ordinary Return SHALL remain possible from the original computer for a completed reservation with its matching proof and generation, even if the local grant is blocked.

#### Scenario: Blocked target controlled by a computer

- **WHEN** the server blocks the character and the original computer removes its local permission
- **THEN** the local credential and consent are gone, neither side starts a new read, and the original proof and reservation remain
- **AND** no other sign-in can release that blocked target or remotely erase a device grant

#### Scenario: Local grant blocked but connected target eligible

- **WHEN** an eligible character has a completed reservation and only the local grant is blocked after an owner mismatch
- **THEN** the original computer can park and return it through the ordinary proof checks, without installing a replacement grant
- **AND** the server still needs fresh authorization before reading

#### Scenario: Eligibility returns after local removal

- **WHEN** a server-blocked target becomes eligible again after the original computer stopped locally
- **THEN** the original computer can return the completed assignment using its saved proof and generation, without recovering the erased grant

#### Scenario: Remove a saved permission that is blocked only on the computer

- **WHEN** a local owner mismatch blocks an existing grant but the server target is eligible and the original computer still has a credential or consent
- **THEN** the pilot can remove what remains without clearing the block, changing control or losing the proof for Return
- **AND** with nothing left to remove, the computer offers only Return, never a new approval in place

### Requirement: Approval outcomes reflect confirmed changes

The app SHALL distinguish failure before a write, an unconfirmed outcome and a confirmed change followed by a failed second step. It SHALL NOT say that an account or target was reloaded before the corresponding read succeeds. An outcome check SHALL NOT repeat an approval or a move.

#### Scenario: An approval fails after the computer gives control back

- **WHEN** the server has confirmed the release and the subsequent approval is cancelled, refused, incomplete, for another character or expired
- **THEN** the app explains that the approval failed but the computer already gave control back
- **AND** trying again requests only the missing approval after checking current eligibility, and closing shows the current reading state

#### Scenario: An approval result and the following reload are both missing

- **WHEN** the app cannot confirm an approval or reload the character's details
- **THEN** the app says both are unknown and offers Check again without showing earlier access as current
- **AND** Check again reads the details without replaying the approval, and Close leaves the failed details read visible

#### Scenario: The later check succeeds

- **WHEN** the same session and target receive a fresh details reply after an unconfirmed approval
- **THEN** the app reports the successful reload and shows the returned permissions without attributing them to the earlier attempt

### Requirement: Return distinguishes an uncertain stop from an uncertain release

Only the original computer SHALL attempt to park its credential. It SHALL prove that it stopped before requesting release. A durable Return intent alone SHALL NOT count as proof of parking. Closing and reopening the details SHALL preserve the distinction between an unconfirmed local stop and an unconfirmed server release. A retry SHALL use the same move, never a new proof.

#### Scenario: The local park fails or cannot be verified

- **WHEN** a vault write fails, the original key is unavailable or the app restarts after recording Return intent and cannot verify parking
- **THEN** it sends no release and makes no claim that either side has stopped or taken control
- **AND** the app shows the unconfirmed stop again on reopening the character, and Try again first verifies or completes local parking

#### Scenario: The computer proves parking but loses the server reply

- **WHEN** the original computer has proved parking and cannot confirm the release
- **THEN** it says that the computer stopped but the server may already have taken over
- **AND** it preserves the same proof and generation, and retrying cannot invalidate a new server grant

#### Scenario: A blocked character's assignment is viewed on another computer

- **WHEN** the server blocks the target and another device opens its details while the original computer controls the assignment
- **THEN** the app explains the server block without claiming to know the current EVE owner or the remote permission's state, and offers no remote action

### Requirement: A standalone device joins the server safely

A connected desktop SHALL preserve standalone reading unless the pilot confirms a join to a server that has never assigned that character. The computer MUST check eligibility before stopping. The server MUST check again when it accepts the parked proof. The first check reserves nothing.

#### Scenario: A standalone computer joins before approving on the server

- **WHEN** an unassigned character has a solo permission on this computer and both sides permit a join
- **THEN** details say that Settings manages Skills on this computer and offer Let your Kaname server read it instead of Allow
- **AND** confirmation explains that this computer can read again only after another move, cancellation changes nothing and the server needs fresh EVE approval after the handover

#### Scenario: No join when the destination or local owner is blocked

- **WHEN** Skills is disabled, the policy is unavailable or the server or this computer has blocked the character
- **THEN** the app offers no join and explains the specific restriction without claiming the server policy stops solo reads
- **AND** a local owner mismatch remains visible even without a server assignment

#### Scenario: A solo preflight checks the current approval rules

- **WHEN** the desktop saw a usable policy but the server no longer allows approval
- **THEN** the server refuses the read-only eligibility check before the computer stops
- **AND** a later join must still prove the owner and absence of an assignment

#### Scenario: A failed check leaves solo reading alone

- **WHEN** the original computer checks the owner, active session, authority revision and absence of an assignment before stopping
- **THEN** refusal leaves solo access intact, explains that this server cannot take over and reloads the assignment
- **AND** a busy or unreachable server leaves the same local access intact and offers a retry of the check

#### Scenario: A stopped join and a failed approval never describe a Return

- **WHEN** a computer stops for a join with no prior assignment and the server reply is lost
- **THEN** the computer says it stopped, warns that the server might have taken over and that there is no reset yet, and retries with the original proof
- **AND** after a confirmed join but unsuccessful approval the app says the server now controls reading without claiming the server previously held it

#### Scenario: A local conflict preserves server access without another approval

- **WHEN** a solo character has an assignment on the server or the local permission belongs to another server
- **THEN** the app explains the conflict without offering a new grant or move, and leaves valid server reads and removal available
- **AND** removing the server permission describes only server access before and after the operation and does not change the local grant

#### Scenario: Solo control elsewhere points only to the selected pilot

- **WHEN** the server assigned reading to another computer and this one has separate solo access
- **THEN** the details distinguish the remote assignment from the independent local setup
- **AND** the instruction to disable solo reading appears only when the Settings control applies to this character

#### Scenario: Another origin with no server access has no reader line

- **WHEN** the computer has a journal for a different server and no grant or assignment here
- **THEN** details omit the reader and tell the pilot to sign in to the other server first
- **AND** the app neither names that server nor promises an available action there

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

The automatic return SHALL carry only a random ID and one-use code as variable data. The server alone checks admission and grants. It SHALL require a matching attempt, app proof, action, code and any required live initiating session within five minutes of start. Only that proof may release a native attempt, never interrupting an admitted completion. Neither a refusal, polling nor an intercepted address SHALL authorize a write.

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
