# native-session Specification

## Purpose

Let a connected pilot sign in on a computer or phone through the browser and keep that sign-in on the same installation for the same Kaname server.

## Requirements

### Requirement: Restore one saved session for the configured server

A connected native app SHALL save at most one session in OS secure storage. It SHALL bind it to the full resolved server address and check it there before showing any private view. It SHALL NOT send a credential through a redirect, derive a server from a return link, renew the session or restore EVE grants as part of sign-in. It SHALL ignore replies from an earlier target after a change, even on the same origin or after returning to the earlier address.

#### Scenario: Confirm before opening the destination

- **WHEN** a pilot reopens the app at a protected address with a saved sign-in
- **THEN** the app shows only the check until that server confirms the viewer, then opens the requested page or the no-access page without a new sign-in notice
- **AND** no check or private view runs against another server, even if a response redirects there

#### Scenario: Session ended elsewhere

- **WHEN** the server confirms the saved session has ended
- **THEN** the app forgets it, explains the loss once without guessing why, and preserves the destination for a new sign-in
- **AND** the next launch needs no check for that session and shows no loss message

#### Scenario: Saved sign-in cannot be checked

- **WHEN** the server times out, is busy or gives an inconclusive viewer reply
- **THEN** the app keeps the saved sign-in, hides private content and offers Try again and Change, explaining that a different address forgets this sign-in
- **AND** Try again checks the same credential without opening EVE

#### Scenario: A server changes during a check

- **WHEN** the pilot changes scheme, host, port or API base path while a read, save, return or viewer check is outstanding
- **THEN** the app forgets the old session and attempt, never sends either to the new address and ignores late replies even after switching back
- **AND** rejecting a proposed address or failing to store it leaves the old target and saved session intact

#### Scenario: The build points elsewhere

- **WHEN** startup resolves a different server, an invalid address or no server
- **THEN** the app never uses the old saved credential or attempt and does not let a link supply the missing address
- **AND** a configured override still wins over the build address and a serverless desktop keeps its standalone frame

#### Scenario: Local development is explicit

- **WHEN** the server is the development stack at `http://localhost/` and the pilot signs in
- **THEN** only an explicit local-test build can save or restore that session; a normal build never accesses secure storage for it, never claims it is saved and politely explains that it lasts until close because the address is for testing
- **AND** the explanation includes guest status where applicable, stays below Check again, Sign out and any eligible Return action without access, and offers no retry or storage warning
- **AND** a normal build announces the explanation politely, offers Dismiss only with access, and never claims a session is saved or warns that Change will forget it while offline
- **AND** neither build authenticates over remote HTTP, another loopback hostname or a different HTTP port

### Requirement: Storage failure cannot restore an older pilot

If secure storage is unavailable or damaged, the app SHALL allow a fresh sign-in and explain that it lasts until close if it cannot be saved. A successful replacement SHALL permanently disqualify the previous local session. The app SHALL NOT put secrets in ordinary preferences, overwrite unreadable storage, erase unrelated keys or restore a phone session or attempt after reinstall or transfer to a different phone.

#### Scenario: Storage cannot open at launch

- **WHEN** storage is locked, missing or unreadable
- **THEN** the app says it cannot tell whether a sign-in is saved, offers another read and allows sign-in now
- **AND** a later successful read checks the saved session only if no replacement has won

#### Scenario: A save fails for a signed-in pilot

- **WHEN** writing or verifying the session fails after a successful sign-in
- **THEN** the session remains usable in memory with a warning, Try saving again and Dismiss, combining any guest result into the same message
- **AND** a failed retry keeps the warning and focus on Try saving again and explains the failure; a verified save replaces it with a 2.6-second confirmation without a second sign-in

#### Scenario: An unsaved pilot has no access

- **WHEN** a signed-in pilot without access cannot save the session
- **THEN** the warning follows Check again, Sign out and any eligible Return action, with Try saving again last and no Dismiss; a save result leaves the access controls intact
- **AND** after a successful retry the heading receives focus and "Sign-in saved" is announced politely for 2.6 seconds; after failure the retry keeps focus and only "Kaname still can't save it." is announced as an alert
- **AND** Check again preserves the warning or local-test explanation and moves it to the correct member or guest notice if access opens

#### Scenario: Storage unlocks after replacement

- **WHEN** a pilot signs in successfully while an earlier entry cannot be removed and restarts after storage unlocks
- **THEN** the app ignores and removes the earlier entry and restores only a verified replacement, or starts signed out if none was saved
- **AND** it never treats a cancelled or refused attempt as a successful replacement

#### Scenario: An old save finishes last

- **WHEN** an earlier read, save, retry or deletion completes after sign-out, session loss, a change of server or another successful sign-in
- **THEN** it cannot restore the old session, delete a newer entry, or report a stale success or warning

#### Scenario: A different installation has the storage bytes

- **WHEN** a phone reinstalls the app or restores a backup to another phone with an old session or attempt present
- **THEN** neither credential is used and the pilot must sign in again

#### Scenario: The desktop also holds EVE access

- **WHEN** saving or deleting a session overlaps EVE key operations, another app instance owns the store, or an exact-key operation fails
- **THEN** the existing install key, grants and handoff proofs survive and no session bypasses the installation lock

### Requirement: Sign-out and interrupted removal exclude the old session

The app SHALL drop local authority and try to delete its saved session before requesting sign-out. Until confirmation it SHALL retain the old credential in memory only for revocation. A pending removal or Undo that might have changed membership SHALL NOT allow restart to bypass existing unlink recovery. Only exact revocation SHALL use the saved credential of an unresolved unlink or Undo.

#### Scenario: Sign out this device

- **WHEN** the pilot signs out, including from the no-access page, and the local eligibility record is writable
- **THEN** the app immediately hides private data, invalidates the saved copy before contacting the server and never restores it even if deletion fails
- **AND** confirmation leaves the ordinary sign-in page without a session-loss explanation

#### Scenario: Sign-out is unconfirmed

- **WHEN** the app has invalidated the saved copy but the sign-out reply is lost
- **THEN** the app shows Sign-out not confirmed, offers to try again for that exact credential and cannot reopen the session from a viewer reply or a restart

#### Scenario: Neither store can record sign-out

- **WHEN** the app can neither invalidate nor delete the saved copy and the server cannot confirm sign-out
- **THEN** it hides private data, keeps Sign-out not confirmed, retries local invalidation alongside exact revocation and does not claim the saved copy is gone

#### Scenario: Restart during a membership change

- **WHEN** the app closes after sending an unlink or Undo but before learning whether it committed
- **THEN** it cannot resume private reads with that saved credential and never repeats the membership write
- **AND** a confirmed self-unlink leaves no usable saved session

### Requirement: Start one native browser attempt

The app SHALL use the same return flow for sign-in, linking, signing a character in again and giving server permission, including after giving reading back. It SHALL confirm server support before opening EVE. One attempt may wait at a time. Reopening its page SHALL NOT extend the five minutes or start another attempt. Operators must upgrade the server and apps together. If the server lacks support, the app SHALL NOT fall back to a code.

#### Scenario: Start and reopen

- **WHEN** a pilot starts an action and then asks to open its page again
- **THEN** both launches use the same EVE address, the sheet identifies the action and character where applicable, and it announces the second launch without showing a code field
- **AND** approval in either tab can finish once

#### Scenario: A new client reaches an older server

- **WHEN** the server does not support native return for sign-in, adding a character or permission approval
- **THEN** the app explains that the server needs an update before any browser opens and does not start a code flow or a different action
- **AND** sign-in keeps focus on its button with Change available and no sheet; an account action explains what cannot be done in a Close-only dialog with Escape and focus return, without an alert
- **AND** pressing Sign in again checks support anew; the account dialog focuses Close and announces the action and explanation without an alert

#### Scenario: Start fails

- **WHEN** the server is busy, cannot be reached or has EVE sign-in disabled at start
- **THEN** the app distinguishes busy from unavailable, opens no browser and leaves the initiating control available without a waiting sheet
- **AND** a current server with EVE sign-in disabled reports unavailable rather than requiring an update

#### Scenario: Browser launch fails

- **WHEN** the system reports that no browser opened
- **THEN** the app asks the pilot to check the default browser and offers Cancel or Try again for the same attempt

#### Scenario: Cancel or replace the attempt

- **WHEN** the pilot cancels before submission or starts again and an old approval arrives
- **THEN** the app drops the attempt locally, asks the original server to release it and returns focus to the initiating control without waiting for the reply or showing a cancellation notice
- **AND** if the server released it before the callback, the browser shows the finished-or-ended page without returning to the app
- **AND** if the answer still arrives it has no effect, a waiting phone explains that the pilot needs the newest page, and the computer answers the old tab with an ended result during its remaining lifetime

#### Scenario: Repeated cancellations free capacity

- **WHEN** a pilot repeatedly cancels and restarts while the server is reachable, then switches the fourth wait to a code
- **THEN** the released attempts no longer count against that client's limit and the new typed attempt can start without waiting for expiry

#### Scenario: No answer arrives

- **WHEN** the original five minutes end without an answer, including after approval on a different device
- **THEN** the app explains where to approve, offers Close and a fresh attempt and accepts no late completion

### Requirement: Use a code only by request

The app SHALL offer a separate typed-code attempt if the browser cannot hand back. Only the pilot's explicit choice SHALL start it. The app SHALL obscure the field, allow paste, trim outer whitespace and distinguish a correctable entry from an ended attempt. The browser SHALL require a fresh approval and SHALL NOT reveal the earlier answer.

#### Scenario: A computer cannot listen

- **WHEN** the app cannot bind a local address
- **THEN** no browser opens and the pilot can cancel, retry or choose a code

#### Scenario: The first answer wins while the pilot considers a code

- **WHEN** the pilot opens the code explanation and the first attempt returns before the pilot confirms the switch
- **THEN** the app checks that answer instead of starting another attempt
- **AND** Back before an answer returns to the original wait without extending it

#### Scenario: Start a code attempt

- **WHEN** the pilot confirms the switch
- **THEN** the app discards the original attempt and waits for its release request to finish or time out before starting a new attempt
- **AND** a failed release never revives the first attempt, and a successful new start opens EVE for a new approval and shows the code field, reopen and finish controls
- **AND** only the new code and attempt can finish, including by pressing Enter

#### Scenario: Correct a code

- **WHEN** the pilot submits an empty entry or the server rejects an incorrect code on a live attempt
- **THEN** the app distinguishes those errors and focuses the selected field for correction without starting over

#### Scenario: A code no longer works

- **WHEN** the attempt expires, the code was used or the server no longer knows the attempt before any uncertain submission
- **THEN** the app offers Close or Get a new code, never a retry of the expired attempt

### Requirement: Complete only the current action

The app SHALL check one answer at a time for the current server, attempt, action, actor and target. It SHALL distinguish success, refusal and uncertainty. Cancel SHALL NOT interrupt a check. Only the attempt owner SHALL receive platform returns. Links SHALL NOT change character or reach the Flutter router, history, state restoration or diagnostics. After exit, a submitted write may have committed. The app SHALL reload the account, not repeat the write.

#### Scenario: Sign-in succeeds

- **WHEN** the server issues the credential and confirms the viewer
- **THEN** the app opens the retained destination and announces the signing character and guest status, or shows the existing no-access page with Check again and Sign out
- **AND** opening the same completed phone link again cannot submit another request or replace the result

#### Scenario: EVE cancels or fails

- **WHEN** the server confirms cancellation, an unavailable EVE service or a refused approval
- **THEN** the sheet closes with distinct fixed words and a new sign-in remains possible without changing the account

#### Scenario: Sign-in confirmation is uncertain

- **WHEN** the completion is busy, takes about ten seconds without confirmation or loses its reply
- **THEN** the app offers Cancel and Try again for the same answer within the original lifetime without issuing a second session
- **AND** if the answer has been consumed or time runs out it says it could not confirm sign-in, without claiming that nothing changed

#### Scenario: A pilot abandons an issued but unconfirmed session

- **WHEN** a sign-in issues a credential but the viewer check remains inconclusive and the pilot cancels or the attempt expires
- **THEN** the app discards the unadopted credential, attempts to revoke only that session once at its original server, and never saves it or waits for that reply to allow another start

#### Scenario: Confirm a character action

- **WHEN** the server confirms an addition, repeated link, renewal or permission
- **THEN** the app refreshes the affected information for the initiating session and shows the existing result, including Undo only for an eligible new addition

#### Scenario: A character action cannot finish

- **WHEN** the server confirms a different character, missing Skills, changed ownership, another account or loss of the initiating session
- **THEN** the app reports that specific result without substituting another character or session, naming a mistaken character only under the existing disclosure rule
- **AND** losing the acting session before admission shows the action-specific sign-in prompt and no grant or link is made

#### Scenario: A character write might have committed

- **WHEN** an addition or permission completion lacks confirmation
- **THEN** the app reloads affected account information without retrying the write and says it reloaded only on success, otherwise showing the existing refresh failure

### Requirement: Resume an interrupted phone attempt

A phone SHALL save a pending attempt only in secure storage, for use within five minutes of starting it. It SHALL require a matching return or the requested typed code and, for writes, the original live session. A computer SHALL NOT resume an attempt after exit. A phone without accessible secure storage SHALL NOT resume an approval.

#### Scenario: The phone closes the app during approval

- **WHEN** a matching link opens a fresh process before expiry with a usable saved attempt and the required session
- **THEN** the phone checks that answer once even if startup also delivers it to the running app, without asking for approval again

#### Scenario: A phone cannot recover

- **WHEN** a known attempt has ended, expired, lost its proof or lost its original session
- **THEN** the phone cannot use it, explains the ended attempt or lost session and discards obsolete data when accessible

#### Scenario: A phone cannot save the attempt

- **WHEN** secure storage is locked or the address is `http://localhost` and the phone closes the app during approval
- **THEN** the return gets the same explanation as an unknown phone attempt and starts no completion

#### Scenario: Another phone receives the answer

- **WHEN** the phone receives a well-formed return with no matching attempt or recent completion
- **THEN** it explains that the sign-in cannot finish here without interrupting an existing session, exposing the answer or contacting a server named by the link

#### Scenario: A desktop process exits

- **WHEN** the computer app closes during approval and reopens
- **THEN** it has neither the previous proof nor a resumable wait and no late answer can sign it in

### Requirement: The waiting sheet is accessible

The sheet SHALL hold keyboard focus, fit wide and narrow windows, and present all actions and results to screen readers without a countdown. In the background the app SHALL NOT steal focus or announce results until the pilot returns.

#### Scenario: Keyboard and phone controls

- **WHEN** the sheet opens and the pilot navigates with Tab or Escape or uses a narrow screen
- **THEN** focus starts on the heading, follows the displayed actions and returns to the initiating control on dismissal where present; narrow layouts stack actions with the primary one last
- **AND** Escape backs out of the code explanation, dismisses a choice or cancels a wait, and does nothing while checking

#### Scenario: A result arrives in the background

- **WHEN** the browser has focus while the sheet changes
- **THEN** the app stays in the background and announces the current result once on return, politely for progress or success and as an alert for failures or storage warnings
- **AND** it does not move focus that has left the sheet or announce a stale result
