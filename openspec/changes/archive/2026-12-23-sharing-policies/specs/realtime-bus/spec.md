# Spec Delta

## ADDED Requirements

### Requirement: Ending a session wakes its account's streams
When a session ends by sign-out, remote sign-out, eviction by a newer sign-in, unlink, undo of a link, absorption of its account or transfer of its character, the server SHALL wake the account's scoped streams after the commit, so a stream of the ended session closes without waiting for another change. A wake-up that can't be published SHALL close the streams it was for and SHALL NOT make the sign-out fail.

#### Scenario: Sign-out on a quiet account
- **WHEN** a viewer with two sessions, each with an open scoped stream, signs one out and nothing else changes
- **THEN** that session's stream closes with the reason "no longer allowed", and the other session's stream stays open

#### Scenario: Other devices signed out
- **WHEN** a viewer signs out their other devices, or an unlink, an undone link, an absorbed account or a newer sign-in ends a session
- **THEN** each ended session's stream closes after the commit without another message about the account

#### Scenario: The change rolls back
- **WHEN** the transaction that ends a session rolls back
- **THEN** no wake-up is published and the stream stays open

#### Scenario: The wake-up can't be published
- **WHEN** a sign-out commits and publishing the wake-up for one data class fails
- **THEN** the sign-out is reported as done, the account's open streams of that class close, and its other streams are checked as usual

#### Scenario: A token refresh finds a transfer
- **WHEN** a token refresh shows that a character has a new owner
- **THEN** the ownership changes, the old session ends, and its stream closes after the commit without another message

## MODIFIED Requirements

### Requirement: A scoped stream ends when its viewer loses the right
Before each delivery, a scoped stream SHALL make its viewer's scope again. When the session has ended or been revoked, or the viewer's character has left the account, nothing more SHALL be sent: the stream SHALL close, and the server SHALL log the reason "no longer allowed". Just before each send the stream SHALL check the scope again, including that each character read is still in the same membership of the account.

#### Scenario: Session revoked while the stream is open
- **WHEN** a viewer's session is revoked and a message about their account is then published
- **THEN** the stream sends nothing for it and closes, and the server log names "no longer allowed"

#### Scenario: Still allowed
- **WHEN** a viewer's session stays live and a second message about their account is published after the first delivery was sent
- **THEN** the stream sends a second delivery after the first and stays open

#### Scenario: Revoked during a delivery
- **WHEN** a viewer's session is revoked while their stream's re-read is in progress, and another message about their account arrives
- **THEN** the re-read in progress is discarded, the next delivery's scope check closes the stream, and nothing is sent after it closed

#### Scenario: Right lost between read and send
- **WHEN** a stream's read has finished with no further message pending, and the viewer's session is revoked before the result is sent
- **THEN** the send-time scope check fails, nothing is sent, and the stream closes and logs "no longer allowed"

#### Scenario: Revocation racing the send
- **WHEN** another device revokes the viewer's session after the send-time check has seen it live
- **THEN** the result is sent before the revocation commits, or not at all, and nothing is sent after the revocation committed

#### Scenario: Alt leaves before the send
- **WHEN** a stream holds a read containing an alt's personal data, another session unlinks the alt, and the wake-up is delayed
- **THEN** the old result is not sent, and the next delivery holds none of the alt's data

#### Scenario: Client cancels during a delivery
- **WHEN** the client cancels its stream while a re-read is in progress
- **THEN** the bus listener is removed at once and the finished re-read is not sent

#### Scenario: Alt leaves and returns before the send
- **WHEN** a stream holds a read containing an alt's personal data, and the alt is unlinked and linked to the same account again before the send
- **THEN** the old result is not sent
