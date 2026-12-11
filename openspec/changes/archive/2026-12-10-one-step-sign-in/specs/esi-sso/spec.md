## MODIFIED Requirements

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

## ADDED Requirements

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
