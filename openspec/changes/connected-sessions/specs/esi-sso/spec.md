## ADDED Requirements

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

The server SHALL keep only coarse browser or app and operating system families as client labels. It SHALL associate approximate last use with the session, never with a physical device. It SHALL NOT retain raw user agents, addresses, computer names or device IDs for this purpose. Labels SHALL NOT affect authorization. Unknown information SHALL remain unknown. A failure to record activity SHALL NOT change the result of the call that caused it.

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
