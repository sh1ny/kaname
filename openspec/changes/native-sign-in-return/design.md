# Native sign-in return

## Triage

| Trigger | Applies? | Evidence |
|---|---|---|
| T1 Components | Yes | The browser, phone or desktop and confidential server exchange two independent proofs. |
| T2 State | Yes | A saved session, pending phone attempt and local invalidation record outlive the process. |
| T3 Concurrency | Yes | Approval, cancellation, target changes, keyring operations, session checks and process exit can race. |
| T4 Boundaries | Yes | The return contract crosses HTTP, OS link dispatch, local sockets and secure storage. |
| T5 Volume | Yes | Untrusted clients can repeat attempts, open sockets or send links. |
| T6 Risk | Yes | A leaked bearer, a stale grant or a restored former account exposes private data. |

TIER: FULL

## Context

Scope and attribution are in the proposal. These are the points of change:

- The server intercepts SSO before request logging, caps the request body and routes begin, callback and complete (`server/kaname_server/lib/src/esi/sso_route.dart:209-220,249-261,279-286`). Its native callback currently prints a code, including for a verified mismatch, but returns raw failures for cancellation and exchange failure (`server/kaname_server/lib/src/esi/sso_route.dart:851-859,877-888,896-936`). Only explicit permission completion distinguishes an incorrect code (`server/kaname_server/lib/src/esi/sso_route.dart:1379-1391`).
- The connected client creates a proof and posts its digest, accepts a login URL and holds a bearer after a viewer read (`app/lib/esi_sso/data/connected_account.dart:942-982,1157-1170`). Its credential check compares origins, not API paths (`app/lib/esi_sso/data/connected_account.dart:391-395`). The target resolver retains an API path and the notifier persists a new address before publishing it (`app/lib/server/data/server_address.dart:76-100`, `app/lib/server/logic/server_target.dart:102-130`).
- Account state and the desktop runtime have separate owners (`app/lib/esi_sso/logic/account.dart:308-326`). Native startup relies on health rather than checking a credential (`app/lib/esi_sso/logic/session_gate.dart:153-171`). Native sign-out drops state and ignores the revocation result, unlike web sign-out (`app/lib/esi_sso/logic/account.dart:1000-1029`, `app/lib/esi_sso/data/connected_account.dart:450-463`). The no-access page currently admits only the replacement notice (`app/lib/esi_sso/ui/gate_page.dart:292-313`).
- There are separate native entry points for the gate, Add and permissions (`app/lib/esi_sso/ui/gate_page.dart:595-607`, `app/lib/esi_sso/ui/account_actions.dart:61-83`, `app/lib/esi_sso/ui/account_page.dart:308-343`, `app/lib/esi_sso/ui/permission_sheet.dart:207-254`). Local EVE approval has its own PKCE attempt and cancellation (`app/lib/esi_sso/data/native_pkce.dart:43-70,216-220`). Do not reuse that registration or listener.

## Decisions

### D1: One installation owns secure operations

- **Choice:** Keep the existing secure storage dependency and share one process-lifetime desktop lock and one serialized exact-key adapter with the EVE holder. Store session and phone attempt in different versioned entries. Use a separate, non-secret eligibility record for invalidation.
- **Rejected:** A second independent storage instance could lose an EVE key on a concurrent Windows map rewrite. A bearer in preferences exposes credentials. Making session storage depend on successful EVE vault initialization couples unrelated failures.
- **Reversal cost:** high
- **Important:** yes, binds the stored format and lock discipline.
- **Chosen by:** agent

Extract ownership of `esi-holder.lock` from `DeviceStore.open` without changing the path, exclusive mode, same-process guard or release order (`app/lib/esi_sso/data/device_store.dart:149-167,224-229,608-617`). The runtime opened once above the target owns the lock, not the current viewer. Give `DeviceStore` a lease. Direct users go through the same acquisition path. Serialize read, write, read-back and delete operations on the shared store, including handoff cleanup. Never time out and unlock underneath a pending mutation. After operations drain, mark the store closed, close the database, close the lock, then remove the path guard. A second process without the lock cannot read or change the secure map. It can still use a temporary session. An unreadable EVE database does not authorize resetting a key or bypassing the lock.

The desktop currently uses `FlutterSecureStorage` for exact names, and verifies a dedicated vault key (`app/lib/esi_sso/data/desktop_platform_io.dart:21-32,44-67`, `app/lib/esi_sso/data/device_store.dart:167-181`). Use new names `kaname/connected/session-v1` and `kaname/connected/attempt-v1`. No enumeration, bulk clear, migration of EVE entries or plaintext fallback. Read back the entire value before publishing a save. Do not repair malformed or undecryptable data by overwriting it. A decodable but superseded record is eligible for exact removal.

#### Platform contract

The app already declares secure storage, SQLite and URL launching (`app/pubspec.yaml:32-38`), including the pinned Windows override (`pubspec.yaml:26-34`). Use the [11.2.0 package documentation](https://github.com/juliansteenbakker/flutter_secure_storage/blob/flutter_secure_storage-v11.2.0/README.md) and existing platform runners. No new package, native SDK or EVE registration. Check pub.dev advisories, OSV and licences before introducing any dependency if that changes.

| Platform | Store and build requirements | Restart, reinstall and backup |
|---|---|---|
| Windows | Keep the patched [DPAPI](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) file and user context. No new signing entitlement. Keep the existing interruption guarantee (`openspec/specs/esi-sso/spec.md:368-388`). | Restore only with the same eligible app data and decryptable keyring. Replacing the binary alone need not remove either. DPAPI is not isolation from other software running as that user. |
| macOS | The sandbox already enables incoming and outgoing connections and Keychain groups (`app/macos/Runner/DebugProfile.entitlements:7-14`, `app/macos/Runner/Release.entitlements:7-12`). Retain the provisioned signed Keychain identity, no sync or shared product group. See [network server](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.network.server) and package provisioning notes. | A surviving Keychain item alone cannot restore after app data removal. Test the signed product, not just compilation. |
| Linux | Use libsecret and an unlocked Secret Service provider. No signing entitlement. A missing runtime library is a packaging error; an unavailable keyring permits temporary sign-in. | Reinstall with retained user data and keyring can resume. Removal of local eligibility prevents reuse. Neither the keyring nor DPAPI defends against a compromised desktop account. |
| Android | Use the plugin's Keystore-backed encryption with a dedicated `storageNamespace`, `resetOnError: false`. Keep normal APK signing; no special signing certificate for a custom scheme. Do not enable biometric prompts. | Exclude the namespace data, wrapped key and configuration preferences from [legacy and current backup rules](https://developer.android.com/identity/data/autobackup), including cloud, device and supported cross-platform transfer. Keep eligibility under `noBackupFilesDir`. No restored entry can qualify after uninstall. |
| iOS | Sign with the app ID, use the plugin's Keychain Sharing capability for each configuration, no shared group or synchronization. Use `unlocked_this_device`. | [This device only](https://support.apple.com/guide/security/keychain-data-protection-secb0694df1a/web) prevents migration, not necessarily a device-bound backup copy. Do not rely on uninstall clearing Keychain. Put eligibility in app support in a directory [excluded from backup](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey). New install, new eligibility. |

On phones create the excluded location before any record. If exclusion cannot be set, never publish an eligible save. Test a simulated surviving Keychain item independently of platform deletion. On desktops clean removal of app data invalidates credentials; reinstall over retained app data is an upgrade. No assurance against an administrator rolling back the whole machine.

### D2: Separate permission to restore from possession of bytes

- **Choice:** A small local SQLite record controls eligibility. Keep secrets only in secure storage. Use a random generation for each slot, compare and change it transactionally, and invalidate before a destructive transition. Only `AccountNotifier` publishes a connected viewer.
- **Rejected:** A delete alone can fail while locked. A preferences flag written after a keyring change cannot prevent resurrection after a crash. A cached viewer would show private data before checking revocation.
- **Reversal cost:** high
- **Important:** yes, defines durable recovery and whose account can appear.
- **Chosen by:** agent

Keep a separate app-private SQLite file, one singleton row, full synchronous commits, no EVE schema change. Store no token, URL, name, character ID or proof there. For each slot keep a fresh random generation, a digest of the resolved server base, and a disposition (`empty`, `eligible`, `suspended`, `revokeOnly` for a session, `submitted` for a phone write). Only the live operation that suspended a slot may roll it back. A restart treats suspended entries as retired. A missing file starts with fresh generations and no eligibility. A malformed record permits no restore. Use an install-local opaque marker, not a server-visible device ID.

On phones the row also holds the digest of the most recently completed attempt ID. Record it when retiring that attempt, including if saving the session failed. A repeat link after restart can bring the app forward without a second request or a misleading notice. The digest cannot authorize a request. Replace it on the next completion.

The secure session value contains version, generation, canonical API base and bearer. The secure phone value contains version, generation, base, attempt ID, proof, EVE launch address, action, return mode, start/deadline, original session generation for writes, target and revision where required, and the original in-app destination. Never persist a typed entry, EVE token, completion code, account snapshot or result name. Validate exact keys, types, lengths, trusted EVE URL and supported version before use. Reject non-local destinations and never interpret return data as a route.

A save first disqualifies the former generation, writes the new value and reads it back under the store lease, then publishes eligibility only if the expected generation and current operation still match. A failed publication leaves an ineligible orphan. On the next successful open, remove an obsolete value only under the lease after checking its generation against the current row. A late operation may clear only its own generation. Never queue a raw delete behind a newer save. A process lacking the secure lock can retire its observed generation in the separate database but cannot publish or delete a secret. A stale writer must not overwrite a newer generation. Recheck under the lease before changing bytes and compare again at publication.

Before submitting a replacement sign-in, durably suspend the old eligible generation. Restore it only on a definite non-write when the generation is unchanged. Confirmed replacement or uncertainty leaves it ineligible even if storage is locked, the new session cannot be saved or the app dies before the reply. Cancellation before submission leaves it alone. A storage retry for the current viewer writes that same credential, never a new sign-in. If the eligibility database itself cannot be changed and there could be an eligible predecessor, require confirmed removal of the previous secure value before allowing replacement. If neither independent store can record invalidation, stop before the irreversible operation and report the existing unavailable outcome. This is a local data-directory failure, distinct from a missing keyring. A fresh installation with no possible predecessor can still run memory-only.

Sign-out disarms the saved copy and starts exact deletion before calling the original server. Do not wait for a slow keyring to finish. D1 still holds the lease until deletion settles. Keep an unconfirmed bearer only for revocation in memory. Use the existing exact acknowledgment (`app/lib/esi_sso/data/connected_account.dart:1175-1195`), with the existing sign-out retry view, never a viewer promotion. On confirmed loss, self-unlink or transfer, disarm and delete the matching generation. Centralize this at the native session owner, including refusal checks and reload paths (`app/lib/esi_sso/logic/account.dart:1097-1103,1137-1152,1253-1262`). A new server cannot inherit a pending revocation.

If the eligibility write fails, still try exact deletion and server revocation. Keep Sign-out not confirmed while the server is unconfirmed. Retry local invalidation for the same generation alongside each revocation retry until one local operation succeeds. Never report that the saved copy is gone on an uncertain delete. If neither local store accepts a change and the server cannot confirm revocation, closing the process loses the only record of the request. The next launch cannot distinguish that failure from an ordinary restart. Server confirmation alone prevents future use even if the device could not erase the bytes.

Before sending unlink or Undo, make the saved generation `revokeOnly`. Refuse to send if an eligible record cannot be fenced. Restore eligibility only for a definitive outcome retaining that exact session. On uncertainty or restart use that bearer only for the existing exact recovery, never a viewer, roster or replay (`app/lib/esi_sso/logic/account.dart:788-815,912-949`). If no credential was saved there is no session to resume. Keep unrelated local EVE recovery independent. Never post to an unconfigured old address on restart.

### D3: Gate startup and change the address as a unit

- **Choice:** Bind all native work to the normalized configured API URI including path, a target generation and the exact credential. Check the viewer before mounting any private page. Use `KANAME_LOCAL_SESSION_TEST=true` only for local desktop test builds.
- **Rejected:** Checking just the host or trusting a cached actor confuses installations. An implicit debug exception could send a saved credential to a replacement localhost listener.
- **Reversal cost:** medium
- **Important:** yes, binds a build key and visible startup behavior.
- **Chosen by:** agent

Compare full resolved bases before constructing or reusing any native client, including generated RPC clients. Keep the SSO route origin-rooted and refuse redirects (`app/lib/esi_sso/data/connected_account.dart:1235-1244,1264-1267`). Preserve the existing HTTPS or exact `http://localhost` authentication check (`app/lib/esi_sso/data/connected_account.dart:935-939`). A normal build at that HTTP origin skips all session and attempt keyring access, not EVE holder operations. Retire obsolete eligibility without opening a keyring. The exception permits session storage only on a desktop built for the local stack. The owner check uses this in the Windows checkout from the project root:

```text
mise exec -C app -- flutter run -d windows --dart-define=KANAME_SERVER_URL=http://localhost/api/ --dart-define=KANAME_LOCAL_SESSION_TEST=true
```

Start health as today, but let a pending restore, failed storage read, exact recovery or viewer result take priority over a competing health answer. Check the saved bearer via `viewer`, validate a full current identity, standing and session reference against the bearer digest, and only then construct the session. The route supplies those fields (`server/kaname_server/lib/src/esi/sso_route.dart:1553-1574`). Only its exact invalid-session response means loss; timeouts, redirects, malformed bodies and server trouble retain eligibility. Never give a saved value to another target to see whether it works. Keep the router location through the gate (`app/lib/shell/logic/router.dart:66-78`).

Serialize Change. Before persisting a different resolved address, freeze admission and suspend eligible slots, retaining a rollback generation. On save failure restore the previous disposition only if nothing superseded it; on success retire the old generation before publishing the new target. A crash in between can lose a local session, never send it elsewhere. Reject or coalesce a second Change while one is pending. Identical addresses are not changes. At startup invalidate a mismatching stored base, even after a build override changes. If a changed target cannot yet inspect locked bytes, compare a locally stored non-reversible digest of the resolved base alongside the slot generation and retire on mismatch. The digest never selects a server.

### D4: Advertise and constrain native return

- **Choice:** Probe the configured SSO handler before each new attempt. Use a flat, strict return descriptor on existing begin calls, acknowledge it and derive both automatic destinations on the server. Use distinct native callback state syntax.
- **Rejected:** Accepting a URL introduces parser differences and open redirects. Sending an extra field without an acknowledgment lets an older server show an unrequested code. A capability cached at installation misses server rollback.
- **Reversal cost:** high
- **Important:** yes, binds server, app and platform contracts.
- **Chosen by:** agent

An unauthenticated, non-redirecting `POST /auth/esi/native-return` with `{}` returns exactly `{"nativeReturn":1}` when supported. An older handler's unknown action returns 404 (`server/kaname_server/lib/src/esi/sso_route.dart:279-293`). A reachable server without the marker, including 404, needs an update. Distinguish transport errors, 429 and server failures. Recheck on each start including code switches. Probe before binding, opening or submitting an authenticated action. A retry of the same launch does not start again.

The disabled handler currently returns 404 for every SSO path (`server/kaname_server/lib/src/esi/sso_route.dart:209-214`). On the new server return a fixed 503 for the exact probe POST when EVE sign-in is disabled. Show the existing unavailable outcome, not the update message. All other disabled routes keep their refusal. The probe never reflects input or enables an exchange.

For native `begin` and `character-allow`, require `native:true`, `nativeReturn:1`, `delivery` equal to `desktop`, `phone` or `code`, and only for desktop an integer `port` in 1024..65535. Keep purpose-specific fields, including ordered link support, selected character, permission and revision. Reject missing negotiation with a fixed update-required response. Reject mixed cookies/headers, unnecessary fields, duplicate JSON names even when escaped, cross-purpose flags, free-form addresses, web `returnTo` and any other shape before reserving work. Extend the existing flat validator (`server/kaname_server/lib/src/esi/character_action.dart:17-43`) to both native entry paths without loosening web validation. Require version and delivery echoed in the success body alongside ID and EVE URL before launch. A rollback between probe and begin cannot open the browser on an unacknowledged reply. There is no downgrade or second write.

Use a new independent 256-bit state prefixed `n1_` for native only. The OAuth builder passes state through (`packages/kaname_esi_sso/lib/src/ccp_oauth.dart:35-37,84-102`). Keep web state unchanged. A well-formed absent, claimed or expired native state gets the inert ended page with a failure status, no echo or destination. No state prefix grants authority. Keep exact callback shape and reject duplicate keys, including optional error fields. Validate before claiming. Save the destination on the attempt through scoped reservation replacement (`server/kaname_server/lib/src/esi/sso_route.dart:706-728`). Never take a return parameter from EVE or a later caller.

The new server cannot change how old apps display its refusal. They send no delivery field and map an unrecognized status to a generic failure (`app/lib/esi_sso/data/connected_account.dart:917-923,952-964`). Follow the paired upgrade in the proposal.

### D5: Return an answer, not authority

- **Choice:** Issue a random 22-character base64url completion code with at least 128 bits of entropy. Bind its digest to a single live attempt, including a refusal. Require the independent 256-bit app proof on completion. Keep all writes at authenticated completion.
- **Rejected:** A bearer in an address leaks authority. An app poll using only the starting proof permits cross-device approval. A reason in an unverified link lets another app fabricate results.
- **Reversal cost:** high
- **Important:** yes, changes the archived delivery restriction and binds trust across applications.
- **Chosen by:** agent

The app sends SHA-256 of a fresh proof at begin. Keep the proof in process or the eligible phone attempt. The server independently generates the 43-character attempt ID and the OAuth state. Neither state nor proof is the return identifier. After one valid callback claim and exchange, hold the verified identity and only a necessary scoped grant, or a closed refusal kind. An EVE cancellation, exchange outage, verification failure or exhausted exchange capacity on a recognized automatic callback returns a refusal-only answer. For typed cancellation or failed verification, show the instruction to cancel in the app, no code. For a verified wrong character or missing Skills retain only refusal evidence, with the established typed refusal wording on request. Do not expose a wrong character's name in any browser. Recheck both the selected and mistaken character under the original session for disclosure (`server/kaname_server/lib/src/esi/sso_route.dart:776-819`). Discard upstream bodies and grants from refusals.

When all eight exchanges are in use, the current native route returns 429 without claiming the callback (`server/kaname_server/lib/src/esi/sso_route.dart:860-866`). For a recognized automatic callback, claim it and deliver a terminal busy refusal instead. The app can stop waiting, and a reload cannot turn the same refusal into a grant. A fresh start requires new approval. Do not consume an exchange slot for this refusal.

Use the existing completion POST with exact native fields: ID, proof, code and purpose flags, optional allowed system family for sign-in only. Require no acting credential for sign-in and the exact original native bearer for every write or private refusal. Validate mode, kind, expiry, proof, code and actor before claiming. Use digest comparisons. Never poll for a result. Wrong proof gives no information. A wrong code with the correct proof on any live native attempt, automatic or typed and of any kind, gives `invalidCode`, including before approval, and leaves the attempt and any held answer unchanged. Unknown, expired and consumed attempts give the distinct fixed ended result. Ignore an incorrect automatic answer and resume waiting. Only a typed entry gets a field error.

Set `completing` synchronously before any asynchronous admission, including refusal disclosure. Retain the slot through settlement and remove it in `finally`. Never return a prior bearer or replay a write. Reuse membership, owner, standing, revision, transfer, consent and proof-deadline checks (`server/kaname_server/lib/src/esi/sso_route.dart:1430-1472,1485-1524`). Preserve the difference between confirmed rejection and an ambiguous commit. A credential returned before viewer timeout is held only for retrying the viewer. Never send another completion in that case.

If a sign-in issued a bearer but the viewer check remains inconclusive, Cancel or expiry ends the retry. Attempt exact sign-out once with that unadopted bearer and the original server, within the normal call limit. Never revoke a credential already adopted by the current viewer. Discard the abandoned credential without saving it or blocking a new start. If the reply was lost before the bearer arrived or revocation fails, the unused session can remain in the devices list until ended or expired.

#### Release a cancelled attempt

`POST /auth/esi/native-cancel` accepts only `attemptId` and `proof` in a bounded JSON body. Reject duplicate or extra fields, cookies and bearer credentials. Never send the answer, OAuth state or a destination. For a well-formed request return the same fixed acknowledgment whether the ID is unknown, the proof is wrong, the attempt is web, already gone or completing, or the release succeeds. Do not expose a status lookup.

In the same synchronous step as lookup, require a native attempt, compare the proof digest and check that `completing` is false. Remove that exact attempt, its callback state and its held result, releasing the client and global slots once (`server/kaname_server/lib/src/esi/sso_route.dart:2113-2133`). A later callback gets the finished-or-ended page without a destination. If an EVE exchange has started, keep its exchange slot until it settles. Recheck that the same attempt is live after each await and before returning an answer. Discard a late exchange result without recreating the attempt. If completion won admission first, cancellation cannot interrupt it, release its slot or change its result.

#### ADR 0026 decision text for apply

**Chosen by the owner on 2026-12-16.** Keep automatic return and accept that a harmful app on the same device can obtain its own Kaname session for up to 30 days if the pilot approves its sign-in on EVE Online. The owner declined a Kaname page asking whether the pilot just pressed Sign in before opening EVE Online, and declined keeping mandatory code entry. The protocol and storage mechanisms are implementation decisions.

The archived `esi-sso` design D1 prohibited every channel except manual entry and rejected issuing a bearer just because the initiating app obtained a valid callback (`openspec/changes/archive/2026-11-25-esi-sso/design.md:32,35`). Allow the approving browser to deliver the single-use result code and opaque attempt ID to the fixed loopback or app-link address. A callback alone still cannot issue a bearer. The app must prove it started the attempt and received the answer. This narrows the rejected alternative at line 35: those two checks replace the pilot's deliberate transfer of the code. They bind the two steps to an attempt, not to an authentic copy of Kaname.

A forwarded authorization URL gives the approving device no proof and the originating device no code. An app intercepting the return can read, drop, delay or relay the answer and obstruct completion, but cannot redeem it by itself. Neither a custom scheme nor a local port authenticates a binary. The two checks do not protect against a malicious app on the same device that starts its own attempt and receives its own return. EVE's approval page is then the only barrier, because automatic return removes the typed step. A stolen bearer, compromised user account or disclosure of both halves also defeats the protection. See [RFC 8252 sections 7 and 8](https://www.rfc-editor.org/rfc/rfc8252#section-7) for analogous interception risks. This is Kaname's completion protocol, not a new CCP redirect or a claim that a private scheme is verified.

Approving a forwarded request on another device signs nobody in: the two devices each lack one half. An intercepted answer alone is useless without the initiating app's secret. If a pilot approved an unexpected request, they can end that session from the devices list in Account and characters (`openspec/specs/member-accounts/spec.md:471-479`). Ending it stops new work but cannot undo work already admitted. Put this advice in the help docs: "Approve only a sign-in you started in Kaname." Do not add a question page or warning to the app screens.

One callback produces at most one answer. One admitted redemption consumes it. Five minutes run from begin, not approval, launch, reopen or retry. A shorter EVE proof deadline still wins. The server clock is authoritative. History, browser synchronization, the OS chooser, a local listener or a competing handler may retain the address. `no-store` does not erase history. No URL carries an app secret, bearer, CCP token, actor, name or server selector in the return. The EVE callback itself can contain the upstream code and state. No Kaname logging of either URI, request or response bodies, Location, authorization, cookies, keyring contents or raw exceptions. Keep the proxy exclusions (`deploy/Caddyfile:27-39,58-60`), extend error-path redaction where necessary and document equivalent outer-proxy restrictions. Use `no-referrer` and `no-store` even on errors and redirects. A normal deployment uses HTTPS. A local-test build trusts whoever owns localhost port 80, including after restart, so use only a controlled machine and stack.

### D6: Deliver outside the router

- **Choice:** Share one desktop listener across overlapping five-minute windows. Receive phone links through narrow runner channels. Never route a return as a Flutter destination.
- **Rejected:** A new retained socket for every cancellation accumulates listeners. A verified HTTPS link requires domain association that arbitrary self-hosts cannot provide. Letting the router consume the return exposes it in navigation and loses the pilot's destination.
- **Reversal cost:** high
- **Important:** yes, defines platform registration and the address grammar.
- **Chosen by:** agent

Desktop binds only `127.0.0.1` with an OS-assigned port, exclusive before begin. No wildcard, DNS, IPv6 fallback or solo port. Advertise the actual bound port. The server sends a 303 to `http://127.0.0.1:<port>/kaname/return?attempt=<id>&code=<answer>`. Accept only a loopback peer, HTTP GET origin-form, one exact Host including port, that literal path, query order and exact ASCII alphabets and lengths. No credentials, body, transfer encoding, duplicate fields, alternate encodings or redirects. Reject malformed traffic before invoking app logic. Bind failure offers retry or code before opening EVE. Keep the listener through the last outstanding original deadline including cancellations, but retain only the current proof. A prior well-formed return gets the ended page without touching the current wait. Unsolicited traffic never reveals a result. Finish the browser response even when the exchange is uncertain. Closing the process releases the listener, leaving any later connection error to the browser.

Enforce the connection limit at socket acceptance, before attaching a reader. Parse one bounded HTTP/1.1 request from the socket. Start the header deadline at acceptance, stop on the first complete header block and reject overflow before copying. Close on timeout, bare line breaks, folded headers, invalid field syntax, extra bytes or unsupported framing. Never reuse the connection. Send only fixed response headers and a length-delimited body. Do not reuse the standalone `HttpServer` listener (`app/lib/esi_sso/data/native_pkce.dart:81-87`), which gives this code no opportunity to limit work before parsing.

Phone uses `io.github.sh1ny.kaname://signin/return?attempt=<id>&code=<answer>` with the same strict literal checks before parsing, on cold and warm starts. The app ID matches `app/android/app/build.gradle.kts:18-21` and `app/ios/Runner.xcodeproj/project.pbxproj:385-387`. Register one browsable Android VIEW filter and one iOS URL type. Capture Android initial and new intents and iOS scene connection and open contexts, clearing handled launch data. Use a bounded pre-Dart inbox with an explicit ready handoff. Never pass the URI to diagnostics, state restoration, route history or the general router. Disable [Flutter's default deep-link handling](https://docs.flutter.dev/release/breaking-changes/deep-links-flag-change) for this delivery and preserve any non-return route handling. See [Android deep links](https://developer.android.com/training/app-links), [Apple custom schemes](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) and [associated domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains). Another handler may win; the pilot can request a code.

On return, require the exact active attempt before sending anything. Ignore concurrent duplicates and the last completed ID (keep only its digest in local metadata for repeat activation). A different ID during a wait gets the earlier-page explanation, not cancellation. A foreign link without a wait gets the cannot-finish-here notice. Restore a phone attempt only for HTTPS with valid storage, its original deadline and a confirmed matching session for writes. If the phone never saved it, treat a cold link as foreign. If a known record expired, report ended. If the original session was lost, show the action-specific sign-in instruction. Restore an unexpired manual wait without submitting anything.

Before any phone submission with a saved attempt, change the attempt disposition from `eligible` to `submitted` for a write or `suspended` for sign-in. Disallow further use of the stored proof. After a definitive invalid-code response restore waiting eligibility for the same generation only, including after a forged automatic answer. On a cold start after a submitted write, use only its recovery metadata for reconciliation under the original confirmed session, never post again. A sign-in retry uses the in-memory answer or issued credential only. Closing after an uncertain sign-in may leave a session in the device list, never a guessed local success.

### D7: One sheet and one attempt owner

- **Choice:** A native flow notifier owns pending work above individual views. Account state remains the only publisher of sessions. Character and membership owners apply typed results to their existing projections. Reuse the gate's notice and no-access views.
- **Rejected:** Three widget-owned attempts would race for one link and cannot survive view disposal. Reusing the web focus poll would lose the approving-browser proof.
- **Reversal cost:** medium
- **Important:** yes, affects recovery and visible outcomes.
- **Chosen by:** agent

Put adapters in `esi_sso/data`, provider wiring in `logic`, localized sheet and results in `ui`. Bind the native listener at startup independently of whether Settings is mounted. Pass a typed purpose and immutable actor, membership epoch and target revision into the owner. Recheck after each await and before dispatch, report or storage publication. Cancel drops authority synchronously, including while a launch or save awaits. Invalidate durable phone eligibility before reporting cancellation. Reopen launches the exact saved EVE URL. Asking about a code keeps the first attempt alive. Confirming the switch retires it before starting a fresh typed one. Ignore Escape during submission. Reuse existing character outcome handling (`app/lib/esi_sso/logic/character_access.dart:544-570`) and the account addition and membership refresh rules (`app/lib/esi_sso/logic/account.dart:568-600`). An uncertain write triggers fresh reads only, never automatic resubmission. A confirmed release stays committed if subsequent authorization fails (`app/lib/esi_sso/logic/character_access.dart:654-680`).

On Cancel, first drop local authority and retire any saved phone attempt. Send the D5 release once to the captured server with the old ID and proof, then discard the request material. Dismiss without waiting for a network reply. If begin was still in flight, release a late successful reservation without launching its page. Never let the response restore a wait or change a newer attempt. If the server address changes, do not send a proof to its replacement.

On a confirmed switch to a code, retire the first attempt and await that best-effort release within the normal call limit before the fresh begin. Back from the explanation releases nothing. A rapid restart also waits for any outstanding release to that server before reserving another slot. A failure or timeout does not undo cancellation. The new start can still report busy. If the old callback already escaped or the release did not reach the server, keep the desktop listener through the original deadline and show the ended page there. A phone waiting for a newer attempt explains that the old page arrived without changing the new wait. If the release reached the server first, the browser stays on its finished-or-ended page instead.

Use the proposal's wording for these additional states. The owner reviews them with the design.

- An older server opens neither a browser nor a code flow. At sign-in, show the two sentences politely without a sheet or alert. Keep focus on Sign in with EVE Online, which checks support again on every press. Keep Change available. For an account action use its heading, "Add a character", "Sign Tovan Liss in again" or "Allow Kaname to read Tovan Liss's skills", substituting the selected name. Announce the dialog heading and explanation without an alert. Focus Close, the only action. Close or Escape returns focus to the opener. Never show this for local PKCE.
- A guest who cannot save gets one notice. Focus the page heading, announce the whole notice as an alert, and dismiss the guest result and warning together. Keep Try saving again inside the warning.
- Without access, focus and announce the heading and explanation first. Keep Check again feedback above the controls. Put the storage warning below them as an alert, without Dismiss. Tab reaches Check again, Sign out, Return where this desktop holds a reservation, then Try saving again. Preserve the existing Return eligibility and placement (`app/lib/esi_sso/ui/gate_page.dart:350-360`, `openspec/specs/web-session/spec.md:592-595`). Check again leaves the warning in place until access opens, then carries it to the destination with the current member or guest status.
- A verified save removes the warning and announces "Sign-in saved" politely for 2.6 seconds. Return focus to the heading. A failed retry keeps focus on Try saving again, retains the warning and alerts only the appended "Kaname still can't save it." Neither result removes the access controls.
- For ordinary `http://localhost`, replace the usual success notice with "Signed in as Aster Vey, until you close Kaname." or the guest version, with the signing name. Show the proposal's local explanation and Dismiss. Without access use the same placement and Check again behavior as the storage warning, but only the existing access controls: Check again, Sign out and, where this desktop holds a reservation, Return. Focus the heading and read all text politely, without alert or warning color. No storage check, retry or save confirmation. When unreachable, omit both the claim that the sign-in is saved and the Change warning about forgetting it.

Use a focus scope and restore focus only if owned. Do not take focus or announce results in the background. Announce the latest result once on foreground return. Start the wait on the heading. Tab reaches the help link, Cancel, then Open the page again. Focus retry on launch failure, the field on typed entry and correction with incorrect text selected, fresh start on timeout and Close on uncertain writes. Escape means Back in the code explanation, Not now after a wrong approval and Close for timeout, expired code, uncertain write or unsupported account action. Otherwise it cancels a wait or retry and does nothing while checking. Defer the initial check announcement until one second. No countdown. Keep the signed-out frame unmounted. Phones use bottom sheets with stacked actions, primary last. Test text scaling, keyboard, screen readers and light/dark layouts, including no access.

### D8: Shared scriptless native pages

- **Choice:** Render from a closed outcome and escaped text in a shared pure Dart renderer in `kaname_esi_sso`. Use one static style block and one computed CSP hash. The phone page attempts a zero-delay refresh once on approval and keeps a real link. The computer answers after confirmation.
- **Rejected:** JavaScript, an automatic-only redirect or a claim that the phone opened would either increase authority or leave pilots stranded. A remote stylesheet or font leaks a visit and can fail independently.
- **Reversal cost:** medium
- **Important:** yes, changes what browser users see.
- **Chosen by:** agent

Use `default-src 'none'; script-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; style-src 'sha256-…'; font-src data:`. Compute the hash from the exact constant UTF-8 bytes once, not from templated input. No inline attributes for style or events. Bundle the existing licensed Geist font as data with its notice (`brand/fonts/OFL-NOTICE.md:3-5`), no fetch. Escape text and attributes separately. Set UTF-8, viewport, light/dark Ember colors, title, no sniffing and D5 headers on both servers. Keep web closing HTML and CSP separate. Test a recomputed [style hash](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Content-Security-Policy/style-src), not a snapshot of source.

On a phone say Approved, not signed in, and render Open Kaname even when [HTML refresh](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/meta/http-equiv) is ignored. Refusal pages offer the same link with no automatic success claim. [Chrome may require a gesture](https://developer.chrome.com/docs/android/intents); Safari behavior needs device verification. No script, timer loop, delivery detection or window closing. On a computer return a fixed uncertain page if the app has not confirmed the result in time. Keep the requested typed code selectable in one action and never put it in a link on that page.

### Decision summary

| # | Decision | Choice | Rejected | Reversal cost | Important | Chosen by |
|---|---|---|---|---|---|---|
| S1 | Connected return | Automatic, code by request. Accept the same-device initiator risk. | Pre-EVE question, mandatory code or polling | high | yes | user |
| S2 | Restart | OS store, temporary use, interrupted phone only | Block or resume desktop wait | medium | yes | user |
| S3 | Replacement | Retire old, fresh phone reinstall, combined notices | Revive old or hide warnings | medium | yes | agent (Ormy) |
| S4 | Local test | Explicit test build | Normal localhost restore | medium | yes | agent (Ormy) |
| S5 | Mixed versions | Update server and app together | Implicit code | medium | yes | agent (Ormy) |
| S6 | Delivery | One PR, persistence first | Split now | low | no | agent (Ormy) |
| S7 | Cancellation | Release with app proof unless completing | Keep slots until expiry or block Cancel | medium | yes | agent (Ormy) |
| D1 | Secure access | Shared lease and adapter | Independent writers | high | yes | agent |
| D2 | Restore authority | Local eligibility plus secure bytes | Delete alone | high | yes | agent |
| D3 | Startup | Confirm exact target | Cached viewer | medium | yes | agent |
| D4 | Negotiation | Probe and strict descriptor | URL or silent fallback | high | yes | agent |
| D5 | Redemption and release | Two proofs to redeem, initiating proof to release before admission | Bearer, polling or cancellation by ID alone | high | yes | agent |
| D6 | Delivery | Shared listener and runner channels | Per-attempt socket or router | high | yes | agent |
| D7 | Flow | One native owner | Widget lifetimes | medium | yes | agent |
| D8 | Pages | Static renderer and anchor | Script or redirect only | medium | yes | agent |

## Assumptions

- **A1:** A signed Apple installation may lack working Keychain access. This checkout cannot provision it. Check the required signing configuration against the pinned plugin before implementing D1. No flow assumes a successful read or write.
- **A2:** A real browser may suppress automatic handback or ask for confirmation. This checkout cannot exercise the phone browsers. Check the public platform contracts before D6 and D8. Neither decision assumes a prompt or a successful launch.
- **A3:** A developer running the local stack controls localhost port 80. The app cannot authenticate a replacement HTTP listener. Check the deployment binding and explicit opt-in before D3. Production builds must not rely on that assumption.

## Carried constraints

- **C1:** Neither an intercepted answer nor the initiating proof alone authorizes a result. Kind: invariant. Destination: ADR 0026
- **C2:** Private schemes and loopback are not exclusive app identities. No redirect to caller-supplied URLs or polling fallback. Kind: rejected alternative. Destination: ADR 0026
- **C3:** Saved entries need independent eligibility even after keyring failure or reinstall. Kind: invariant. Destination: ADR 0026
- **C4:** The Windows map has one serialized writer under the holder lock. A timeout may report unavailable, but never releases the queue or lock while a mutation is pending. Kind: invariant. Destination: doc comment: app/lib/esi_sso/data/device_store.dart DeviceSecrets
- **C5:** Only the explicit desktop test build can persist on localhost. Kind: invariant. Destination: ADR 0026
- **C6:** Death after submission cannot prove whether a write committed. Kind: deliberate gap. Destination: spec: specs/native-session/spec.md → Requirement: Complete only the current action
- **C7:** Unavailable storage cannot resume a phone approval. No desktop wait survives exit. Kind: deliberate gap. Destination: spec: specs/native-session/spec.md → Requirement: Resume an interrupted phone attempt
- **C8:** Names, EVE errors and app links are untrusted input. Never log the redirect or serve a script on a native page. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Native browser pages describe only confirmed facts
- **C9:** Upgrade server and app together. No compatibility fallback silently asks for a code. Kind: rejected alternative. Destination: spec: specs/native-session/spec.md → Requirement: Start one native browser attempt
- **C10:** Only revocation may use the saved actor of an unresolved unlink. Kind: invariant. Destination: spec: specs/native-session/spec.md → Requirement: Sign-out and interrupted removal exclude the old session
- **C11:** An old reply cannot authorize a different server, even on the same origin. Kind: invariant. Destination: spec: specs/native-session/spec.md → Requirement: Restore one saved session for the configured server
- **C12:** Bind before begin and never bind to a wildcard, try another host or fall back to the standalone port. Kind: invariant. Destination: ADR 0026
- **C13:** EVE approval on a phone does not establish that the app opened or signed in. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Native browser pages describe only confirmed facts
- **C14:** SSO admission and grant checks remain with the server, not the handler. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Only the initiating app can redeem a returned answer
- **C15:** A typed attempt always requires a fresh approval, never disclosure of the previous answer. Kind: invariant. Destination: spec: specs/native-session/spec.md → Requirement: Use a code only by request
- **C16:** A malicious app can start and receive its own request. If the pilot approves on EVE, no typed step remains to stop it. Kind: deliberate gap. Destination: ADR 0026
- **C17:** Only the initiating proof can release an unfinished native attempt. Release cannot interrupt an admitted completion. Kind: invariant. Destination: spec: specs/esi-sso/spec.md → Requirement: Only the initiating app can redeem a returned answer
- **C18:** A native return is never delivered to the Flutter router, route history, state restoration or diagnostics. Kind: invariant. Destination: spec: specs/native-session/spec.md → Requirement: Complete only the current action
- **C19:** If neither local invalidation nor server revocation can be recorded, sign-out stays unconfirmed. No process can recover a request that left no record. Kind: deliberate gap. Destination: ADR 0026

## Diagrams (FULL)

### T1: Runtime owners

```mermaid
flowchart LR
  UI[Gate and account views] --> Flow[Native attempt owner]
  Flow --> Account[Account owner]
  Account --> Store[Installation store]
  Flow --> Store
  Flow --> Browser[External browser]
  Browser --> Route[SSO route]
  Route --> Browser
  Browser --> Delivery[Loopback or runner]
  Delivery --> Flow
  Flow --> Route
  Route --> DB[(Sessions and grants)]
```

### T2: Waiting and completion

```mermaid
stateDiagram-v2
  [*] --> Starting
  Starting --> Waiting: launch
  Starting --> Ended: unsupported or failed
  Waiting --> Choice: ask about code
  Choice --> Waiting: back
  Choice --> Starting: replace with typed attempt
  Choice --> Checking: first answer
  Waiting --> Checking: answer
  Waiting --> Ended: cancel or expire
  Checking --> Waiting: correct entry
  Checking --> Retry: sign-in uncertain
  Retry --> Checking: same answer or viewer
  Retry --> Ended: cancel or expire
  Checking --> Reload: write uncertain
  Reload --> Ended
  Checking --> Ended: confirmed or refused
```

### T3: Return and admission

```mermaid
sequenceDiagram
  participant A as App
  participant B as Browser
  participant S as Kaname server
  participant E as EVE
  A->>S: Probe and begin with digest and target
  S-->>A: Acknowledgment, ID and EVE address
  A->>B: Open approval
  B->>E: Choose character
  E-->>B: Redirect to registered callback
  B->>S: State and approval or refusal
  opt Approval
    S->>E: Exchange and verify
  end
  S-->>B: Return page or redirect
  B->>A: ID and one-use answer
  A->>S: Complete with proof and original actor if required
  S-->>A: Single result
  A->>S: Confirm viewer or reload affected data
```

### T4: Eligibility is not a credential

```mermaid
flowchart TD
  Local[(Non-secret eligibility)] --> Match{Target and generation match?}
  OS[(OS secure entry)] --> Match
  Match -->|No| Drop[Ignore and retire stale entry]
  Match -->|Yes| Mode{Disposition}
  Mode -->|Revoke only| End[End exact session]
  Mode -->|Eligible session| Viewer[Check viewer]
  Mode -->|Phone attempt| Check[Check deadline and actor]
  Viewer -->|Confirmed| Gate[Publish session]
  Viewer -->|Unavailable| Retry[Keep saved, hide frame]
```

## State & Ownership (FULL)

| State | Owner | Lifetime | Invalidation or rebuild | Authority |
|---|---|---|---|---|
| Target and generation | Server target notifier | Configuration | Serialized Change or new build | Resolved setting |
| Account and standing | Account notifier | One exact viewer | Loss, logout, target, reload | Server viewer and admissions |
| Eligibility and exact-key queue | Installation store | Install, process for queue | D2 transitions and read-back | SQLite and matching OS entries together |
| EVE credentials and lock lease | Desktop holder under installation owner | Install or process | Existing holder transitions, drained close | Holder journal and OS key |
| Pending app attempt, answer, deadline, launch and presentation | Native flow notifier | One action | Cancel, replacement, expiry, actor loss, settlement | Current generation and optional matching phone record |
| OS inbox and listener | Platform adapter | Process | Drain on ready, close on deadline or disposal | No authority to change accounts |
| Attempt, target, held result and admission counters | SSO route | Begin through removal | Claim once, expire or lose on restart | Server memory |
| Membership, grants, revocation and expiry | Existing transaction owners | Durable | Existing lock and revision checks | Postgres |
| Result and Undo | Existing account and character owners | Current credential and membership | Refresh or session change | Confirmed reply or fresh read |

## Failure & Visibility (FULL)

| Component | Failure | Recovery | Retry safe? | Who finds out |
|---|---|---|---|---|
| Store | Locked, corrupt or busy | D1 and D2 temporary use; retry read or verified save | Same viewer only | Pilot, fixed warning |
| Startup | No viewer confirmation | Retain eligibility and gate | Read only | Pilot, Retry or Change |
| SSO server | Restart or lost attempt | Ended page or unconfirmed result | Fresh attempt | Browser and app |
| Launcher or listener | Browser or bind refused | Same launch or explicit code | Before submission | Pilot, waiting sheet |
| OS link | Blocked or intercepted | Link press or fresh code | Same answer once | Browser, then waiting pilot |
| Completion | Lost response | D5 sign-in check or D7 account reload | No write replay | Pilot and desktop page |
| Revocation | Lost acknowledgment | Keep no private view | Exact revocation only | Pilot, existing recovery page |
| Renderer | Invalid result | Fixed inert page | No repeated exchange | Browser |

## Resource Bounds (FULL)

| Work | Bound | At capacity | Timeout | At 10x / 100x |
|---|---|---|---|---|
| Attempts, releases and exchanges | 4 per trusted client, 128 global, 8 exchanges (`server/kaname_server/lib/src/esi/sso_route.dart:590-599,860-868`); one best-effort release per cancelled attempt | Busy, no queue. Release needs no free slot, exchange or database call. | 10 seconds for release, no retry. D5 lifetime on failure. Retain admitted work through settlement. | Same caps. A successful release immediately frees its attempt slot. |
| Route input and app reply | 2 KiB POST, 8 KiB callback URI and JSON reply (`server/kaname_server/lib/src/esi/sso_route.dart:228-233,253-260`, `app/lib/esi_sso/data/connected_account.dart:1264-1271`) | Reject or abort | 10 seconds per call, one total 10-second foreground completion budget including viewer | Constant per admitted operation |
| Local listener | One socket, 8 accepted connections, 8 KiB headers per connection, zero request body, one request per connection | Close excess before buffering; no keep-alive | 3 seconds to headers, completion budget then close, deadline closes idle listener | Fixed buffers and single submission |
| Phone links | At most 4 pending, each at most 256 ASCII bytes, coalesce duplicates | Drop excess, pilot can press again | Discard on drain or expiry | Constant memory |
| App flow | One active attempt, one launch and one completion at a time; one last handled ID digest | Ignore duplicate work | One injected clock for all reads, writes, timers and resume checks; D5 deadline | No history or background polling |
| Persistence | One eligibility row, two secure entries up to 16 KiB each, one active keyring operation, coalesce superseded requests by slot | Reject oversize, gate conflicting actions | Surface unavailable after 10 seconds; retain operation ownership until actual completion | Fixed slots; no growing retry queue |
| HTML | One reusable style and font, bounded escaped text, 128 KiB page ceiling | Inert failure page on invalid input | No network assets | Reuse immutable assets; no per-attempt page cache |

## Flow & State Gaps (FULL)

- **Changes across awaits:** Capture base, target generation, exact session, membership generation, selected character, revision and attempt identity as applicable. Exercise A to B to A, same character under a new bearer, stale checks, retries and late store completions. A late result cannot clear a successor's busy flag. Sign-out, rejection, self-unlink, recovery and change retire the old action before the next await.
- **Partial storage:** Test interruption before and after suspend, write, read-back, publish and delete. Never infer absence from an exception. Disarm before delete. Reconcile stale records on the next unlocked read. When the OS kills the process it cannot physically erase an expired phone record until it runs again. Reject it before use, purge on first opportunity and rely on server expiry even after local clock rollback.
- **Concurrent launch and return:** Install delivery before launching. Serialize cancel, code switch and first matching answer. A valid answer can beat a late launch failure or an open explanation. Malformed input, a stale callback and forged statuses cannot win. Pressing twice cannot repeat an admitted action.
- **Process loss:** Exercise browser return before provider readiness, process exit after submission and startup while offline. A pending write must never authorize itself as a new viewer. Recheck live authority at the server even when the local session still looks valid. Discard a retry after the deadline, preserving uncertainty.
- **Grant or link outcome:** After a possible write, invalidate affected views before refreshing. A failed read is not proof of failure or a successful reload. Preserve any already confirmed move. Never offer Undo without the exact confirmed addition.

## Mechanism Ledger (FULL)

| Mechanism | Build? | Consequence or evidence | Revisit when |
|---|---|---|---|
| Shared lock and eligibility generations | Yes | Locked deletion and whole-map writes can revive or destroy a credential | Storage supports atomic conditional operations across processes |
| Durable revoke-only disposition | Yes | Restart could bypass an unresolved unlink | Server provides equivalent durable admission |
| Capability probe and echoed target | Yes | Older begin ignores unknown fields while permission validates field count (`server/kaname_server/lib/src/esi/sso_route.dart:571-583,605-616`, `server/kaname_server/lib/src/esi/character_action.dart:35-44`) | One negotiated protocol spans all deployments |
| Proof-bound cancellation | Yes | Three cancellations followed by a fourth start leave no slot for a requested code. A release by ID alone would let an interceptor cancel the real wait. | The server no longer reserves slots across browser approval |
| Claim plus proof-bound refusal | Yes | An OS handler can inject results; double submission can race writes | No external delivery |
| Phone inbox and secure attempt | Yes | Cold launch can precede Dart or destroy the first process | OS guarantees process survival |
| Shared desktop listener and exact grammar | Yes | Repeated cancellation retains ports; arbitrary targets redirect elsewhere | Supported OS removes loopback |
| Viewer-only retry and account reconciliation | Yes | Lost responses do not prove rollback | Server supports equivalent idempotent recovery |
| Polling, arbitrary redirect or bearer in URL | No | Breaks D5 | Different reviewed proof protocol |
| New link package, domain association or shared redirect host | No | Two native runners suffice; self-host domains vary | A fixed trusted domain becomes a product requirement |
| Server session migration, saved roster, background refresh or resume of desktop attempts | No | No requirement justifies new authority, data or surviving listeners | Separate approved scope |

## Risks / Trade-offs

The owner accepted the same-device risk on 2026-12-16. A pilot who approves a harmful app's own request on EVE can give that app a session for up to 30 days. The two proofs protect against interception and approval on a different device, not impersonation by the app that started the request. Explain prevention and revocation in the help docs as specified in ADR 0026 above.

- **Size:** Estimate 18,500 non-generated lines: 3,200 persistence and startup, 3,900 return, pages and UI, 8,500 tests and 2,900 planning and docs. No database or protocol generation expected. Finish persistence and its tests first. Re-estimate before expanding beyond 19,000 and recommend a split above that mark. Split only with approval.
- **Device proof:** CI builds five native targets, including unsigned iOS (`.github/workflows/ci.yml:78-82`). It cannot prove a signed product's dispatch or keyring behavior. Automated checks cover real loopback requests, injected links and storage failures, Windows DPAPI interruption, server integration and widget interaction. Compare actual desktop and phone layouts in light and dark, including browser pages, before pre-ship review. Do not count simulations as OS evidence.

Automate failed binding and the explicit code choice, including the case where the five-minute deadline expires before the return. The following manual checks add device evidence. They do not replace automated coverage.

| Manual check | Shortest proof outside this checkout |
|---|---|
| Windows owner exit | Run the D3 build against the local stack, approve in the default browser without a code, close the app, relaunch the same build and check the same account and session. Sign out and reopen. |
| Windows, Linux and macOS browser policies | On each desktop approve once, then cancel and approve an older tab. Check the result and absence of focus theft. Close during a wait and check the browser's own connection error. |
| Linux desktop | Unlock a real Secret Service keyring, sign in and restart; lock it, sign in temporarily, unlock and retry saving. Confirm the EVE holder still works. |
| Signed macOS | Run the provisioned sandboxed build, approve through loopback, restart and verify Keychain read-back alongside an EVE key. |
| Android Chrome and signed iOS Safari | Approve warm, then repeat after killing the background process. Decline any prompt, press Open Kaname twice and check one completion. Repeat for refusal and a permission. Open a forwarded link on another device and verify no sign-in. |
| Phone storage and links | Repeat with locked storage. Remove and reinstall, then restore to a different device and verify no saved authority. With a competing scheme handler, check that interception alone cannot sign in and typed fallback still works. |
| Accessibility | Tab and Escape on desktop, then VoiceOver and TalkBack on phones. Check background silence, result on return, control order and enlarged text. |

## ADRs

- **In force, constraining this change:** 0001, 0003, 0005, 0006, 0007, 0009, 0010, 0017, 0020, 0021, 0022, 0023 and 0024. Keep the signing identity, account authority, one holder, web cookie and local development restrictions.
- **To record during apply:** ADR 0026, Native return and saved sessions, with D5's trust argument, D1 to D3 storage rules and D6 platform limits. Qualify 0023 for native persistence only. Index it and update state ownership and contracts in `openspec/architecture.md`. Do not edit an accepted ADR or archived change.
