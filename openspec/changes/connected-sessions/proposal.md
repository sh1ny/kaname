# Connected sessions

## Why

A pilot must sign in again every day but cannot see which browsers or apps still have access, or sign out a lost device. M4 change 3 gives pilots those controls before extending their sessions. It supports the signed-in frame and reload criteria. Restarting a native app still requires a new sign-in.

## What Changes

- Give new web and connected native sessions a fixed 30 days from sign-in. Keep each existing expiry. Set the cookie only for the time left.
- Under EVE account in Settings, show signed-in browsers and apps for the whole account. Mark this session and show only its end date. Let the pilot sign out one other session immediately or confirm signing out everywhere else.
- Fix both races in #74. A refusal checks the right browser session, and a delayed write checks the viewer even after the tab lost its session.
- Split the former M4 change 3 into three changes, each starting after the previous one merges. No other work changes order.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `esi-sso`: fixed connected lifetime, private client labels and approximate activity.
- `member-accounts`: list the pilot's sessions in connected Settings, revoke one or all others, and distinguish confirmed outcomes from lost replies.
- `web-session`: align cookie expiry, explain ended or replaced sessions and close the two gaps in multi-tab viewer checks.

## Impact

The server migrates session rows without rotating credentials and extends its protected SSO routes. Flutter uses the existing cookie and bearer clients. No EVE permissions, registration, callbacks, membership rules, app routes or serverless desktop behaviour change. Production web installs still need a dedicated hostname. Localhost is for development.

## Decision Making

DECISION_MAKING: all
- **Source:** setting

### S1: Session lifetime

- **Choice:** New connected sessions last 30 days from sign-in, without renewal. The cookie expires with the session. Existing sessions keep their original expiry.
- **Rejected:** 24 hours or seven days require more sign-ins. Renewal on use lets a stolen session extend its lifetime.
- **Reversal cost:** medium
- **Important:** yes, changes sign-in frequency and exposure after theft.
- **Chosen by:** user (item 389)

### S2: Multi-tab races

- **Choice:** Fix both races in #74 here, as recommended. A check for an old session must not swallow a check for its replacement. A write settling in a signed-out tab must check which session the browser holds.
- **Rejected:** A separate fix would leave both gaps in the flows this change extends.
- **Reversal cost:** low
- **Important:** yes, changes which session the pilot sees.
- **Chosen by:** user (item 389)

### S3: What identifies a sign-in

- **Choice:** Show only browser family or app, operating system family, signing character, approximate last use and the current-session marker. Let the pilot sign out any session.
- **Rejected:** A computer name, IP, raw user agent or device ID reveals more than needed. Sign-in time alone cannot show recent use.
- **Reversal cost:** medium
- **Important:** yes, limits which client data the server keeps.
- **Chosen by:** user

### S4: Separate session management from character management

- **Choice:** Ship `connected-sessions`, `account-character-authority` and `account-and-characters` in that order. Each has its own branch, review and PR. The second covers EVE approvals, removal, reads, receipts and desktop moves with a new ADR. The third covers the menu, page, actions, status and masked assignment. Native automatic return and restart persistence stay in `native-sign-in-return`.
- **Rejected:** One PR would combine changes to session security, character authority and the account interface. Reviewers would need to follow all three at once.
- **Reversal cost:** low
- **Important:** yes, sets the scope and prerequisites of three changes.
- **Chosen by:** user

### S5: Sign out here, on another device or everywhere else

- **Choice:** Keep the existing sign-out flow for this session. End one other session on the first press. Ask for confirmation before ending every other session on the account that exists when the server accepts the request, across all signing characters. Sign-ins completed afterward stay live, even if started earlier. Show this session's end day in the device's local time, not the others' deadlines.
- **Rejected:** Asking on every row slows down removing unused sign-ins. Ending all other sessions without a question makes it too easy to interrupt every other device.
- **Reversal cost:** medium
- **Important:** yes, affects access across devices.
- **Chosen by:** user

## Branch gate

The workspace already had a feature branch, so the owner authorized branching from the current origin/main tip instead of switching this worktree to local main. Specwright 0.39.1 reported interface 3. Before creating `feat/connected-sessions`, the tree was clean, HEAD matched freshly fetched `origin/main` at `3e44295`, and neither main ref contained this change's archive.
