# static-data-settings Specification

## Purpose

Defines the Static data section and change report in Settings: the app's bundle, server build status, and controls for a signed-in user with server admin scope.

## Requirements

### Requirement: The section shows this app's bundle
The section SHALL show the build of the bundle in use or none, and the build the server announced, none, or no server configured. It SHALL show two lines. Connection: waiting for the server, connected, unreachable with the next reconnect time, or reconnecting. Download: waiting for the first bundle, up to date, downloading, waiting to retry with the next try and the last failure ("network error", "server error", "bundle refused"), or stopped ("server has no bundle yet", "app update needed").

#### Scenario: Up to date
- **WHEN** the app uses build N's bundle, the stream is connected and the server announces build N
- **THEN** the section shows build N in use, build N announced, connected and up to date

#### Scenario: Waiting after a failed download
- **WHEN** the app uses build N's bundle, build N+1 is announced and its download failed with a network error 20 seconds ago
- **THEN** the section shows build N in use, build N+1 announced and waiting to retry, with the time of the next try and the reason "network error"

#### Scenario: Format too new
- **WHEN** the server announces a bundle format this app cannot read
- **THEN** the section shows the reason "app update needed" and the build still in use

#### Scenario: Before the first announcement
- **WHEN** the app holds build N's bundle and has not yet received an announcement
- **THEN** the section shows build N in use, "Waiting for the server" and "Waiting for the first bundle", not up to date and not "server has no bundle yet"

#### Scenario: Stream down
- **WHEN** the announcement stream has dropped and the next reconnect is due at 12:00:30
- **THEN** the section shows "Server unreachable, retrying at 12:00:30"

#### Scenario: Reconnect in flight
- **WHEN** the stream is down, its reconnect time arrives and the app subscribes again, and no announcement or failure has arrived yet, while a download waits to retry
- **THEN** the section shows "Server unreachable, reconnecting" with no passed time, still shows the download's next try and "Download now", and shows connected once an announcement arrives

#### Scenario: Stream down while a download waits
- **WHEN** a download failed and waits to retry, and then the announcement stream drops
- **THEN** the section shows both the reconnect time and the download's next try, and still offers "Download now"

#### Scenario: Only the retry time changes
- **WHEN** the section shows waiting to retry and the next try moves later while the bundle in use stays the same
- **THEN** the section shows the new time of the next try

#### Scenario: No server configured
- **WHEN** a desktop build has no server address and holds build N's bundle
- **THEN** the section shows build N in use and "No server configured" in place of the announced build and the server status

### Requirement: The section keeps the last download result
The section SHALL show the last download result of this app's run: none yet, the build stored and when, the build in use while saving or not saved on this device, or the build that failed, when and why. A save result SHALL finalize only its own attempt's saving result. A change or withdrawal of the announced build SHALL keep that result and SHALL drop only the cancelled retry and its "Download now".

#### Scenario: Target withdrawn after a failure
- **WHEN** build N+1's download failed with a server error, and the server then announces no bundle
- **THEN** the section shows "server has no bundle yet", no retry and no "Download now", and still shows that build N+1's download failed with "server error" and when

#### Scenario: Save refused
- **WHEN** build N+1's bundle downloads and verifies but this device refuses to save it
- **THEN** the section shows build N+1 in use, the last download as "in use, not saved on this device", not stored and not waiting to retry

#### Scenario: Late save after a newer attempt
- **WHEN** build N+1 is swapped in and its save is still pending, build N+2 is announced and its download fails with a network error, and then N+1's save is refused
- **THEN** the last download stays N+2's failure with "network error", and N+1 was shown "in use, saving" until N+2's attempt ended

#### Scenario: Target withdrawn while saving
- **WHEN** build N+1 is in use with its save pending, build N+2 is announced and then withdrawn before its download ends, and N+1's save then succeeds
- **THEN** the last download shows build N+1 stored, not "in use, saving"

#### Scenario: Save throws
- **WHEN** build N+1 is in use with its save pending and the device's store throws instead of answering
- **THEN** the last download shows build N+1 "in use, not saved on this device", the error only in the log, and nothing is retried

#### Scenario: Download stored
- **WHEN** build N+1's bundle is downloaded and stored at 12:01
- **THEN** the section shows the last download as build N+1 stored at 12:01

### Requirement: The user can ask to download the bundle now
The section SHALL offer "Download now" while the app waits to retry a download, and SHALL NOT offer it otherwise. Pressing it SHALL start the download at once, as the client-static-data capability defines.

#### Scenario: Download now pressed
- **WHEN** the section shows waiting to retry and the user presses "Download now"
- **THEN** the state changes to downloading, and "Download now" is no longer offered

#### Scenario: Nothing to download
- **WHEN** the app uses the announced bundle
- **THEN** "Download now" is not offered

### Requirement: The section shows the server's build status

Admin Static data SHALL show active, previous, staged and held builds, the latest CCP build and when it was learned, the latest check, import and switch or rollback, import file counts, auto-update and whether work is running. It SHALL show each outcome in words. The public status interface SHALL remain unchanged.

#### Scenario: Status shown
- **WHEN** the server names N+1 active, N previous, CCP's latest N+1 and the latest check `switched`
- **THEN** authorized Admin shows those builds and the check's time and result in words

#### Scenario: Newer build waiting
- **WHEN** the server names N active, N+1 staged and auto-update off
- **THEN** Admin shows N+1 waiting to switch and auto-update off

#### Scenario: Status unavailable
- **WHEN** a first status read fails or the server is unreachable
- **THEN** Admin Static data shows that status is unavailable and offers a refresh without showing exception text or internal addresses
- **AND** the separate device bundle section remains available

#### Scenario: Worker stuck
- **WHEN** the status reports that the worker is stuck
- **THEN** Admin tells the operator to restart the server because the worker is stuck

#### Scenario: Recovery stuck
- **WHEN** the status reports that recovery is stuck
- **THEN** Admin tells the operator to restart the server because recovery is stuck

#### Scenario: Start-up stuck
- **WHEN** the status reports that startup is stuck
- **THEN** Admin tells the operator to restart the server because startup is stuck

#### Scenario: Settlement stuck
- **WHEN** the status reports that settlement is stuck
- **THEN** Admin tells the operator to restart the server because settlement is stuck

### Requirement: The server status stays current

While the authorized Admin Static data page is foreground, it SHALL read when shown, on build announcements and on Refresh, one read at a time with one queued reread. It SHALL poll every 5 seconds while busy and every 30 seconds otherwise. Three failed reads stop polling until Refresh. The change report and other pages SHALL NOT drive status or operation polling.

#### Scenario: Import finishes while watched
- **WHEN** the page is shown and the server switches a build while work is busy
- **THEN** the first status read begun after the switch reports the new build and polling returns to 30 seconds after the first not-busy result
- **AND** an answer joined to a read that began before the switch may still show the old build

#### Scenario: Another destination shown
- **WHEN** the user switches away while work is busy, backgrounds the app, or loses permission to see the page
- **THEN** no further polling starts until the page is again foreground and authorized

#### Scenario: The active build has no confirmed activation time
- **WHEN** the latest switch failed, is missing or did not make the reported active build active
- **THEN** the page shows the active build without an activation time

#### Scenario: Work starts between reads
- **WHEN** a read at T said not busy and a check stages a build at T+10 seconds without announcing it
- **THEN** the read at T+30 seconds shows the staged check

#### Scenario: Quick search open on Settings
- **WHEN** the quick search adds only its query marker to the Admin Static data address
- **THEN** the same polling cadence continues without an extra open read

#### Scenario: Report page open
- **WHEN** the page is following a job and the user opens the report
- **THEN** status and operation polling pause and resume on returning to authorized Admin Static data

#### Scenario: Announcement during a read
- **WHEN** a build announcement arrives during a status read
- **THEN** one further read starts after that one settles and reads do not overlap

#### Scenario: Reads fail while busy
- **WHEN** three consecutive reads fail after busy status
- **THEN** polling stops and the page offers Refresh

### Requirement: The section follows the admin's own job

The app SHALL reserve the job before sending Update now or Roll back and, for an open or unanswered call, follow the same ID with one operation read at a time every 5 seconds while authorized Admin Static data is foreground. Only the existing final-answer, job-end or 10-minute rules SHALL release a job on the same connection. No later press SHALL replace it.

#### Scenario: Late start after an early answer
- **WHEN** job X answers no answer yet and starts 20 seconds later, then ends up to date without a build announcement
- **THEN** the page keeps following X and shows its outcome

#### Scenario: Unrelated work ends first
- **WHEN** a bundle repair starts and ends before X starts
- **THEN** the page keeps following X until X ends or the limit is reached

#### Scenario: Another admin acts
- **WHEN** X ended switched and another admin's rollback Y then ends
- **THEN** the next read for X shows X's own outcome

#### Scenario: Second press while following
- **WHEN** the page is following X
- **THEN** it shows that it is waiting and offers neither Update now nor Roll back

#### Scenario: Second press before the answer
- **WHEN** the admin presses Update now and it has not answered
- **THEN** the page offers neither Update now nor Roll back

#### Scenario: Slow operation read
- **WHEN** an operation read remains in flight after 5 seconds
- **THEN** no second operation read starts before it settles

#### Scenario: Back with a read still out
- **WHEN** the page follows X, the user opens another destination and returns while its read is still out
- **THEN** no second operation read starts until the first settles and its answer is processed for X under the 10-minute rule

#### Scenario: Outstanding read says running
- **WHEN** the viewer returns before the limit and the outstanding read says running before 10 minutes have passed
- **THEN** the next read starts 5 seconds after the answer if the page is still authorized and foreground and it has not reached that limit

#### Scenario: Running just before the limit
- **WHEN** a read answers running 3 seconds before the 10-minute limit
- **THEN** no further read starts and at the limit the page says the outcome is unknown

#### Scenario: Outstanding read answers after the limit
- **WHEN** a read already in flight answers after the limit
- **THEN** an ended answer shows X's outcome and any other answer leaves the outcome unknown

#### Scenario: Reply lost
- **WHEN** a rollback with ID X gets no answer before its deadline
- **THEN** the page says there is no answer yet and follows X

#### Scenario: Server has no record yet
- **WHEN** the operation reader answers unknown for 30 seconds
- **THEN** an authorized original viewer can try again with the same operation ID and not start a second job

#### Scenario: Job never ends
- **WHEN** X has not ended after 10 minutes
- **THEN** the page stops following and tells the admin to check the builds

### Requirement: An admin can act from the section

Admin Static data SHALL offer Update now and auto-update with confirmed static-data authority, and Roll back only if a previous build exists. Roll back SHALL name both builds and send the reviewed revision. Update and rollback SHALL each use a new operation ID. The page SHALL show progress and outcome in words and SHALL NOT offer a new job while busy or following one.

#### Scenario: Update now
- **WHEN** Update now answers started
- **THEN** the page shows work running, follows the job and offers neither new job action

#### Scenario: Resent action answers ended
- **WHEN** the retry of rollback X answers that X ended rolled back
- **THEN** the page shows Rolled back, releases X and stops following it

#### Scenario: No answer yet
- **WHEN** Update now answers no answer yet
- **THEN** the page says so and follows the submitted ID

#### Scenario: Confirming a rollback to an older or held newer build
- **WHEN** the admin opens the rollback question from the currently shown builds
- **THEN** it names both builds, focuses Cancel and derives direction by comparing build numbers, not the held flag
- **AND** a rollback to an older build explains that scheduled checks do not restore the build being left; a switch to the newer build uses Switch for confirmation, progress and result
- **AND** if auto-update is on, it explains that a later EVE build activates automatically; if off, it explains that a later EVE build waits for Update now; if unconfirmed, it reports that uncertainty

#### Scenario: An active build has no previous build
- **WHEN** an authorized admin views static data and the server has no previous build
- **THEN** Roll back is absent

#### Scenario: Roll back confirmed
- **WHEN** N+1 is active and N is previous and the admin confirms rollback
- **THEN** the request carries the reviewed revision and the successful result shows N active and N+1 held

#### Scenario: Builds changed
- **WHEN** the server refuses rollback because the builds changed
- **THEN** the page says to check the builds and reads status again

#### Scenario: Rollback outcome unknown
- **WHEN** rollback X answers outcome unknown
- **THEN** the page says so and follows X until it ends or the limit is reached

#### Scenario: Rollback failed
- **WHEN** the server confirms failure
- **THEN** the page shows failure and its public reason without falsely changing the shown builds

#### Scenario: Builds change during rollback confirmation
- **WHEN** the current snapshot reports a different build-state revision or auto-update setting while the prompt is open
- **THEN** the prompt closes with the builds-changed notice, and continuing requires a fresh confirmation of the current snapshot

#### Scenario: A rollback question stays open when the visible window loses focus
- **WHEN** the desktop app stays visible without focus and an admin returns to its open rollback question
- **THEN** the question still shows its original builds and revision
- **AND** if the server revoked the grant, confirming does not start a rollback

#### Scenario: Roll back cancelled
- **WHEN** the admin cancels the confirmation
- **THEN** the app sends no mutation

#### Scenario: Action refused
- **WHEN** the server answers import running, worker not running, or update failed with a reason
- **THEN** the page shows the answer and reason, leaves builds unchanged, and offers actions when not busy

#### Scenario: Toggle not saved
- **WHEN** the server says a requested auto-update change was not saved
- **THEN** the page shows the prior setting and the failure

#### Scenario: Stale status after a toggle
- **WHEN** a status read that began before a confirmed off reply arrives afterwards saying on
- **THEN** the setting stays off until a read that began after the reply arrives

#### Scenario: Status read in flight across a toggle
- **WHEN** status already sampled on, the off write returns committed, and the page starts another status read
- **THEN** it does not join the older generation and sees the new setting or status unavailable

#### Scenario: Admin busy
- **WHEN** Update now answers admin busy
- **THEN** the page reports busy, releases the press and does not follow a job

#### Scenario: Late toggle answer after a new toggle
- **WHEN** the retry of unconfirmed W1 is still out, a newer revision settles W1, the admin submits W2 and then W1's retry answers
- **THEN** W2's pending value, message and retry state do not change, and only W1's revision can advance the kept revision

#### Scenario: Key check unanswered
- **WHEN** the pilot opens the Admin address without confirmed static-data authority
- **THEN** the app sends no key check or mutation and shows no key input, retry or mutation controls
- **AND** the public status interface remains callable independently of the page

#### Scenario: Late resend answer after a new press
- **WHEN** X has ended by operation read, Y has started, and a pending resend of X answers afterwards
- **THEN** that response cannot replace Y's reservation, follow state or outcome

#### Scenario: Toggle Retry refused
- **WHEN** a toggle's response is lost after it commits and Retry answers admin busy
- **THEN** the page keeps the setting unconfirmed, shows the busy result, and a later same-write Retry can confirm the setting

#### Scenario: Status read at the old revision
- **WHEN** a write at R is unconfirmed, Retry answers busy and a later read still reports R
- **THEN** the page shows the stored value without declaring the write settled
- **AND** settlement requires a confirmed answer, a changed-setting refusal or a read above R

#### Scenario: Setting changed elsewhere
- **WHEN** a toggle answers setting changed with the current value
- **THEN** the page shows that value and says the setting changed elsewhere

#### Scenario: Toggle refused as busy
- **WHEN** the first toggle press answers admin busy
- **THEN** the page keeps the prior value and reports busy

#### Scenario: Resend refused while following
- **WHEN** an operation resend answers admin busy after an unknown-operation read
- **THEN** the page reports the refusal, keeps following the original ID, and offers no new job until it ends or the limit is reached

#### Scenario: Toggle answer lost
- **WHEN** an auto-update write is not confirmed or the answer is lost
- **THEN** the page says Not confirmed and Retry sends the same requested value, write ID and revision
- **AND** a status below or at the unconfirmed revision does not prove the write failed

### Requirement: The change report has its own page

Admin Static data SHALL link to the report for the active and previous build. It SHALL show both builds, per-file changes, field counts and keys with cut-off markers. A missing report SHALL show its known reason. The in-app back control SHALL open Admin Static data. The old report address SHALL use the same access checks and destination.

#### Scenario: Report shown
- **WHEN** the report shows two added, one removed and three changed types and a `volume` change in three records
- **THEN** the page shows the builds, counts, field count and associated keys

#### Scenario: Keys cut off
- **WHEN** a changed list contains 1,000 returned keys and a cut-off marker with a total of 5,000
- **THEN** the page reports the truncation and the full count

#### Scenario: No report
- **WHEN** the server answers no previous build, comparison failed, report missing or report too large
- **THEN** the page distinguishes each reason and shows the public comparison failure reason if supplied

#### Scenario: Server unreachable
- **WHEN** a request fails, returns an unreadable body, answers busy or cannot reach the server
- **THEN** the page offers Try again with a report-unavailable message distinct from a confirmed missing report, and shows no exception or internal address

#### Scenario: Narrow window
- **WHEN** a report at 390 pixels contains a 120-character filename and field name
- **THEN** it fits in one column without horizontal overflow

#### Scenario: A file opens beside the report or over it
- **WHEN** a pilot opens file details on a wide layout or at phone width
- **THEN** details appear beside the list or over it respectively and the file heading takes focus
- **AND** Close restores focus to that file's row, and no record identifier is added to the route

#### Scenario: Long key lists
- **WHEN** a report includes 20,000 keys
- **THEN** only visible key rows are built and each file's counts remain above its keys

#### Scenario: Report request stalls
- **WHEN** no headers or body progress arrives for 30 seconds
- **THEN** the app aborts the request, reports unavailable and can start a new read on Try again

#### Scenario: Back from the report
- **WHEN** the user opened the report from Admin Static data and uses Back
- **THEN** Admin Static data is shown

#### Scenario: Opened by its address
- **WHEN** the pilot opens the new or old report address directly and presses its in-app back control
- **THEN** Admin Static data opens and browser Back still follows history

### Requirement: Static-data controls follow the current admin session

Static-data controls SHALL require the existing capability and a live session on HTTPS or loopback HTTP. Loss of access SHALL hide the page and stale controls without cancelling admitted server work or changing public status, report or operation interfaces. A replacement viewer SHALL NOT inherit a prior viewer's mutation confirmation or retry.

#### Scenario: Signed-in admin sees controls
- **WHEN** the current server confirms static-data capability on a secure connection
- **THEN** Admin Static data shows the available controls and no key prompt

#### Scenario: Sign-out or revoked scope
- **WHEN** the viewer signs out or the server denies the capability
- **THEN** Admin Static data and its report no longer show the former viewer's controls or page data, and admitted server work is not cancelled
- **AND** the public interfaces remain callable

#### Scenario: Insecure remote connection
- **WHEN** the app has a remote server target over plain HTTP
- **THEN** it transmits no admin credential and offers no install mutation
- **AND** the public status interface remains callable

#### Scenario: Delayed denial from an older session
- **WHEN** an earlier session's mutation returns unauthorized after a replacement session gained confirmed access
- **THEN** the old response cannot remove the new session's authority

#### Scenario: Server cannot grant admin access
- **WHEN** the server confirms that connected sign-in is disabled in its public status
- **THEN** the app offers no mutation on that evidence, and the public status remains available to callers

#### Scenario: Local stack
- **WHEN** the target is `http://localhost/api/` and the server confirms the static-data capability for the current session
- **THEN** Admin Static data shows its available controls

#### Scenario: Permission changes on the same connection
- **WHEN** the server grants or revokes the capability and the viewer reopens Admin Static data or refreshes access with the same credential
- **THEN** the page applies the refreshed access without another EVE sign-in

#### Scenario: Old action or report settles for a different viewer or route
- **WHEN** a previous viewer's pending result, report request or rollback confirmation survives a session, server, permission or report-visit change
- **THEN** it cannot open details, retry a mutation or repopulate the new view from that obsolete context

### Requirement: Device bundle recovery stays in personal Settings

The app SHALL show the device bundle, announcement, connection, retry and last-download information on Server connection without requiring Admin. About SHALL summarize the bundle in use. The Admin Static data page SHALL show server build data and controls, not device download controls.

#### Scenario: An ordinary pilot needs to retry a download
- **WHEN** an ordinary pilot's bundle is waiting to retry and they follow a game-data problem or `/settings#game-data`
- **THEN** Server connection focuses the device bundle section and offers Download now without exposing install controls

#### Scenario: No Admin page or server
- **WHEN** a viewer has no Admin capabilities, including on an app with no server configured
- **THEN** the device bundle status still describes what the app has in use, and About does not substitute an announced build for the installed one

### Requirement: The in-app report does not list organisation IDs

The app SHALL omit corporation and alliance record key lists from the change report. It SHALL keep their counts and field changes and explain that those records are counted but not listed. Other key lists, change counts, and the public report response SHALL remain unchanged.

#### Scenario: The report contains a corporation record change
- **WHEN** a file includes corporation record keys alongside its change and field counts
- **THEN** the app shows the counts, field changes and the explanation, but not those keys in displayed or spoken text
- **AND** an ordinary type record elsewhere in the report still has its key shown

#### Scenario: Keys omitted in the app remain in the public report
- **WHEN** a client reads the public report independently of the app
- **THEN** the response still carries its stored keys, counts and cut-off flags under the existing limits
