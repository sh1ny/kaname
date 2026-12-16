# Native sign-in return

## Why

A connected pilot has to copy a code after EVE approval and sign in again after every restart. M4 change 8 covers automatic desktop and phone return, protection against forwarded links and restart persistence (R83). The owner checks sign-in and restart on Windows at M4 close, when the separate Windows checkout can run the merged change against the local stack.

## What Changes

- Return approvals and refusals to the app that started sign-in, adding a character, renewing access or granting a permission. Use a loopback listener on computers and a private app link on phones. Neither registers with EVE (R84).
- Show a waiting sheet and a browser page that distinguishes EVE approval from a confirmed result. Show a typed code only after the pilot asks and approves a new attempt.
- Amend the archived `esi-sso` restriction on how the browser delivers the code. Record why interception alone cannot complete an attempt in ADR 0026.
- Save one server-bound session in OS secure storage. Check it with that server before showing private content. Keep a phone's unfinished attempt usable for at most five minutes.
- **BREAKING**: Update the server and native apps together. Once the server changes, old native apps cannot sign in, add characters, renew access or grant permissions. They show only a generic failure. A new app explains that an old server needs an update before opening EVE.

## Capabilities

### New Capabilities

- `native-session`: connected app sign-in, browser return, recovery, storage and sign-out.

### Modified Capabilities

- `esi-sso`: return only to the agreed target, keep both proofs and single use, deliver refusals by the same route and replace the memory-only restart rule.
- `web-session`: clarify the shared signed-out gate while a native app checks or retries a saved session. No web behavior changes.

## Impact

The change affects the server's confidential SSO routes, Flutter's account, permission and gate flows, desktop listeners, phone registration and platform storage. It adds a local eligibility record but needs no new EVE registration, session lifetime, server database schema or permission. Web sign-in and its closing page, standalone sign-in, local EVE grants, privacy scope, sharing and consent stay as they are.

## Release Notes

Have the new native app ready before updating the server. Update both together. Until pilots update an older app, they cannot sign in, add a character, sign one in again or grant a permission. The old app reports only that it could not complete the EVE request. A new app on an old server explains which action needs a server update. Web sign-in is unchanged.

## Additional states for review

Ormy reviewed these additions after the owner's initial approval of the sign-in screens. They go to the owner with this design.

- Before opening EVE: "This Kaname server can't sign you in from this app yet." For an account action use "This Kaname server can't add characters from this app yet.", "This Kaname server can't sign characters in again from this app yet." or "This Kaname server can't add permissions from this app yet." Follow with "It needs an update from whoever runs it." For account actions add "Your characters and permissions stay as they are."
- Combine guest status and the storage warning: "Signed in as Mira Kade as a guest, until you close Kaname." Without access, keep Check again, Sign out and any eligible Return action first, then "This sign-in lasts until you close Kaname." Both use "Kaname can't save your sign-in, because this computer's secure storage is locked or missing. You'll have to sign in again each time you open Kaname. Nothing on your account changes." Use "this phone's secure storage" on phones. Try saving again gives "Sign-in saved" or "Kaname still can't save it."
- A normal build at the local address shows a plain explanation instead of the storage warning, including for guests and people without access: "Kaname doesn't save sign-ins to http://localhost, because that address is only for testing on one device. You'll have to sign in again each time you open Kaname. Nothing on your account changes."

## Decision Making

DECISION_MAKING: all
- **Source:** setting. The brief delegates implementation choices to the agent. Scope, product and rights questions go through Ormy.

### S1: One connected return flow

On 2026-12-16 the owner explicitly accepted this risk: a harmful app on the same device that starts its own sign-in and receives its own answer can obtain a Kaname session for up to 30 days if the pilot approves on EVE Online.

- **Choice:** Return automatically for all four actions. The pilot can reopen the same page or request a new attempt with a typed code. Keep the web and standalone paths separate.
- **Rejected:** The owner declined both a Kaname confirmation page before opening EVE Online and keeping mandatory code entry. Polling for an approval would let a forwarded link sign in the wrong device.
- **Reversal cost:** high
- **Important:** yes, changes the sign-in contract and what pilots see.
- **Chosen by:** user

### S2: Restart and unavailable storage

- **Choice:** Save the session without asking where. If secure storage fails, allow use until close, explain the limit and offer to save again. Resume an unfinished attempt only on a phone, within its original five minutes.
- **Rejected:** Refusing sign-in without a keyring excludes some desktops. Keeping desktop attempts cannot restore their listener after exit.
- **Reversal cost:** medium
- **Important:** yes, changes what survives closing the app.
- **Chosen by:** user

### S3: Replacement and reinstall

- **Choice:** A successful sign-in supersedes the old one even if the new one cannot be saved. Ignore stale entries until they can be deleted. A phone reinstall starts signed out. Keep guest or no-access information visible with any storage warning.
- **Rejected:** Resuming the previous account after storage unlocks could show the wrong pilot's information. Hiding either message omits a restriction.
- **Reversal cost:** medium
- **Important:** yes, affects account access and visible results.
- **Chosen by:** agent (Ormy)

### S4: Local testing

- **Choice:** Save only for HTTPS, except in an explicit local-test build against `http://localhost/`. Other builds can sign in there until close and explain why. Remote HTTP still cannot authenticate.
- **Rejected:** Sending a saved credential to a replacement local server in a normal build exposes it. Requiring HTTPS for the owner check excludes the local stack.
- **Reversal cost:** medium
- **Important:** yes, sets a build option and storage policy.
- **Chosen by:** agent (Ormy)

### S5: Mixed versions

- **Choice:** Explain when the server needs an update before opening the browser for any action. Require the new native request for automatic or typed return. Update both sides together. Old native apps show a generic failure and cannot start sign-in, addition, renewal or permission requests once the server changes.
- **Rejected:** An older server can ignore extra sign-in fields or refuse a permission request. Treating either as a request for a code breaks the pilot's choice. Keeping the old implicit-code path would require a second contract.
- **Reversal cost:** medium
- **Important:** yes, changes upgrade order.
- **Chosen by:** agent (Ormy)

### S6: Delivery order

- **Choice:** One PR. Finish and test restart persistence before browser return and the waiting sheet. The owner raised the limit to 21,000 changed lines excluding generated files. If the estimate exceeds it, finish the current group and ask before continuing.
- **Rejected:** Separate PRs now would require two changes to the connected gate and its tests.
- **Reversal cost:** low
- **Important:** no
- **Chosen by:** agent (Ormy)

### S7: Free a cancelled attempt

- **Choice:** Cancel and switching to a code ask the server to free the original attempt using the app's secret. Once released, an older browser tab gets the finished-or-ended page. If the request fails, the app still ignores the old answer. Never interrupt a completion already in progress.
- **Rejected:** Cancelling only in the app can leave all four slots for a shared network address occupied for five minutes. Waiting for the server to confirm Cancel would trap a pilot offline.
- **Reversal cost:** medium
- **Important:** yes, affects repeated starts and what an old tab shows.
- **Chosen by:** agent (Ormy)

## Branch gate

The workspace already had `feat/native-sign-in-return`. After restoring the setup change to `pubspec.lock`, Specwright 0.39.1 (interface 3) reported a clean Git tree. The manual check confirmed that HEAD matched freshly fetched `origin/main` at `1eceac3` and neither main ref contained this archive. The code and planning files share one checkout. No branch switch or creation was needed.
