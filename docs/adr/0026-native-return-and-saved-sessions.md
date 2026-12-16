# 0026. Native return and saved sessions

- Status: accepted (owner approved `native-sign-in-return`, 2026-12-16).
- Qualifies [ADR 0023](0023-identity-only-sign-in-and-web-session-cookie.md) for native session persistence only. Web cookies, identity scopes and the separate local EVE holder do not change.
- Chosen by: owner for automatic return and the same-device risk. The protocol and storage rules implement that choice.

## Decision

Return the result of a connected EVE approval to the initiating app. Offer a typed code only on request, with a fresh approval. This replaces the manual transfer requirement in the [original SSO design](../../openspec/changes/archive/2026-11-25-esi-sso/design.md). A callback alone still cannot issue a Kaname session.

The server knows the digest of a fresh 256-bit app secret. After claiming the callback once, it returns an independent single-use answer with at least 128 bits of entropy and an opaque attempt ID. The server requires both the secret and the answer for the same attempt. Neither one suffices. A refusal also needs both checks and can never become an approval. Keep the original actor for writes and private refusals. The server still checks membership, authority and grants. Claim completion once before asynchronous work. The initiating secret can cancel an unclaimed attempt but cannot interrupt an admitted completion.

The server allows five minutes from begin, or less if the EVE proof expires sooner. Reopening the browser does not extend this deadline. Never poll for a result. Polling with the initiating secret would let a device benefit from approval on another device without receiving the answer.

## Where the answer can go

The server constructs the destination. It never accepts a caller's URL.

- Desktop binds an exclusive socket on `127.0.0.1` with an OS-assigned port **before** begin. Return to `http://127.0.0.1:<port>/kaname/return`. Never bind a wildcard, try another host or fall back to the standalone EVE port. A closed app loses its wait.
- Phones handle `io.github.sh1ny.kaname://signin/return` outside routing and restoration. A verified web link would require association with each self-hosted domain. [Android](https://developer.android.com/training/app-links/deep-linking) and [iOS](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) deliver untrusted input. Validate the literal address and the active attempt. A [refresh](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/meta/http-equiv) cannot prove dispatch. Keep an Open Kaname link because the [browser may require a gesture](https://developer.chrome.com/docs/android/intents).

Only `attempt` and `code` travel in the return query. The EVE callback itself can contain upstream code and state. A chooser, another handler, a local listener, browser history or history sync can retain an address despite `no-store`. Exclude both addresses, redirects, request and response bodies, authorization, cookies, keyring contents and raw exceptions from app, server and proxy logs.

## Risk the owner accepted

Forwarding the approval URL leaves each device one proof short. An interceptor can obstruct or relay the answer but cannot redeem it alone. Neither a private scheme nor a loopback port identifies a genuine copy of Kaname. See [RFC 8252, sections 7 and 8](https://www.rfc-editor.org/rfc/rfc8252#section-7) for analogous interception risks.

A malicious app on the same device can start its own attempt and receive its own answer. If the pilot approves it on EVE Online, that app can obtain a Kaname session for up to 30 days. The owner declined both a confirmation page before EVE and mandatory code entry. A compromised device, stolen bearer or disclosure of both proofs also defeats these checks.

Approve only a sign-in you started in Kaname. End an unexpected session from the devices list in Account and characters. Revocation stops new work but cannot undo work already admitted.

## When a device may restore a session

Keep the bearer and any pending phone proof in separate OS-protected entries. Share the desktop holder lock and serialize exact-key operations until they settle, even after a timeout. Never overwrite unreadable data or fall back to plaintext. A temporary session remains usable when saving fails.

Keep independent, non-secret eligibility in a local database. Publish a generation only after reading back the complete value. Match the generation and exact configured API base, including its path, before use. Verify the current session with the server before showing private data. A surviving Keychain item cannot authorize a fresh installation. Exclude phone eligibility from backup. Resume only an eligible, unexpired HTTPS phone wait. Never replay a possibly submitted write after restart.

Suspend the predecessor before replacement or an address change. Restore it only on a definite non-write for that generation. Fence an unresolved unlink for revocation alone. On sign-out invalidate locally, start exact deletion and request revocation at the original server. If both local stores and the server fail, sign-out stays unconfirmed. After process exit no record distinguishes that request from an ordinary restart.

Only a desktop test build with `KANAME_LOCAL_SESSION_TEST=true` may save a session on `http://localhost`. The local stack binds port 80 to loopback and requires `KANAME_ESI_SSO_ALLOW_LOCAL_HTTP=true` for the callback. Neither switch authenticates a replacement listener. Production requires HTTPS for persistence.

## Checks on real installations

The [pinned storage plugin](https://github.com/juliansteenbakker/flutter_secure_storage/blob/flutter_secure_storage-v11.2.0/README.md) requires the correct signing and Keychain capabilities. Verify every iOS configuration and the signed Mac sandbox, including inbound connections and coexistence with the EVE vault. Check locked and unlocked Linux Secret Service, Windows user-bound storage, phone backup and reinstall, and cold and warm browser returns on Android and iOS. An unsigned build does not verify any of these outcomes.
