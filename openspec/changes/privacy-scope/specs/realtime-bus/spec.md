# Spec Delta

## MODIFIED Requirements

### Requirement: Every delivery passes the delivery scope
A topic SHALL be declared public or scoped, and every delivery to a client stream SHALL pass the topic's scope. A public topic SHALL carry only public, non-character data, and its scope SHALL pass every message. The static-data topic SHALL be public. A scoped topic SHALL be delivered to a client stream only through the viewer's privacy scope, and a stream without a signed-in viewer SHALL be refused.

#### Scenario: Public topic
- **WHEN** a build-change message is published on the public static-data topic
- **THEN** it passes the public scope and reaches every client stream that is being listened to, which sends it or a newer announcement

#### Scenario: Scoped topic without a privacy scope
- **WHEN** a client stream with no live session subscribes to a topic declared scoped
- **THEN** the subscription is refused with reason "topic needs the privacy scope"

## ADDED Requirements

### Requirement: Scoped messages reach only viewers the scope allows
A scoped message SHALL name a data class and account and carry only a wake-up. It SHALL reach only streams whose scope allows that class for that account. A stream SHALL run one re-read at a time, through a scope made at that moment. Messages arriving during a read SHALL discard it and cause exactly one more read.

#### Scenario: Own wake-up
- **WHEN** a message about account A is published on a scoped test topic while streams of account A and account B are open
- **THEN** only account A's stream receives it

#### Scenario: Messages during a delivery
- **WHEN** three messages about account A arrive while account A's stream is still re-reading for an earlier one
- **THEN** the read in progress is discarded, exactly one more read follows, and only its result is sent

#### Scenario: State changes during a read
- **WHEN** a read of state A is held, state B is committed, the stream has received and processed B's message, and the read is then released
- **THEN** the stream sends B and never A

#### Scenario: Message for an account nobody watches
- **WHEN** a message about account C is published and no stream of account C is open
- **THEN** no stream receives it and publishing does not fail

### Requirement: Scoped wake-ups follow commits
A scoped message SHALL be published only after its change commits, never for a change that rolls back. Once publishing pauses for one uninterrupted read, every committed change SHALL be followed by a delivery that read after it. When publishing a wake-up fails, or a change's commit can't be confirmed, that account's and class's open scoped streams SHALL close.

#### Scenario: Change rolled back
- **WHEN** a change to account A's data is rolled back
- **THEN** no message is published for it and no stream of account A re-reads

#### Scenario: Late wake-up
- **WHEN** a read of state A finishes and is sent before the wake-up for a committed state B is received
- **THEN** the stream then sends B, and sends A again only if a later change restores it

#### Scenario: Commit acknowledgment lost
- **WHEN** account A's change commits but the acknowledgment is lost, and no later message follows
- **THEN** nothing is published, now or after the commit is confirmed; the change is not reported as saved; account A's open scoped streams close; and the server log names "change unconfirmed"

#### Scenario: Replacement while a commit is unsettled
- **WHEN** a change's commit is still outstanding when its outcome is reported unknown, a replacement stream is attempted, and the change then commits with no further message
- **THEN** the replacement is refused until the change settles, and a stream opened after that reads the committed state

#### Scenario: Restart before a commit settles
- **WHEN** the server restarts while a change from the previous process is still committing, and that change then commits or rolls back with no later message
- **THEN** no scoped stream opens until it has settled, and a stream opened afterwards reads the settled state

#### Scenario: Wake-up lost
- **WHEN** account A's change commits and publishing its wake-up fails, and no later message follows
- **THEN** account A's open scoped streams close and the server log names "wake-up lost"

### Requirement: A scoped stream ends when its viewer loses the right
Before each delivery, a scoped stream SHALL make its viewer's scope again. When the session has ended or been revoked, or the viewer's character has left the account, nothing more SHALL be sent: the stream SHALL close, and the server SHALL log the reason "no longer allowed". The stream SHALL check the scope again just before each send, so a read that began before the right was lost is never sent.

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
