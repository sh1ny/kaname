# Self-host stack

One Docker Compose file runs the whole Kaname stack: `postgres` (16), `redis`
(8), the `server`, and `caddy`, plus a one-shot `migrate` step that applies the
database migrations before the server starts. Caddy serves the web app at `/`,
routes `/api/` to the server with the prefix removed, and forwards
`/auth/esi/*`, `/livez`, `/readyz` and `/v1/websocket` unchanged. The generated
client always opens its WebSocket at `/v1/websocket` on the origin, whatever path the app's
API is configured under, and the static-data announcements arrive over it; a
proxy in front of the server must forward that path unchanged, or apps never
learn of a new bundle while every HTTP route still works. Locally the stack serves plain HTTP at `http://localhost/`,
published on `127.0.0.1` only, so it is not reachable from the network. There
is no TLS yet; a deployment guide will add it.

## Supported platforms

The server is supported only as a `linux/amd64` container, which is how this
stack runs it, and on Linux for development and tests.

- On Windows and macOS, run the stack through a Linux container runtime such as
  Docker Desktop.
- On arm64 hosts, the image builds and runs under `linux/amd64` emulation,
  because Flutter's Linux toolchain archive is x64 only.
- Running the server natively on Windows or macOS is **unsupported**, and CI
  does not run its tests there.

## Run it

You need Docker with Compose, and [mise](https://mise.jdx.dev/) to build the
web app. The three stack secrets below let the services start. To use the
web app, also [configure EVE sign-in and account access](#test-both-sign-in-modes-locally)
in `deploy/.env` before starting the stack.

```sh
test -f deploy/.env || cp deploy/.env.example deploy/.env
# Replace the placeholders and configure sign-in and access in deploy/.env.
mise run stack:up                       # builds the web app, then docker compose up
```

`stack:up` builds the web app first, because Caddy serves `app/build/web`; a
missing build gives a 404 at `/`. Then open `http://localhost/`. The first run
builds the server image from scratch (the Flutter toolchain and a Dart AOT
compile), which takes several minutes.

`deploy/.env` holds three required secrets: `POSTGRES_PASSWORD`, `REDIS_PASSWORD`
and `SERVERPOD_SERVICE_SECRET`. Compose stops before starting any service and
names the variable when one is missing or empty. The file is ignored by git;
only `deploy/.env.example`, with placeholders, is committed.

Remove `KANAME_ADMIN_KEY` from old installs. The server ignores the former key
and has no key-check endpoint. Configure EVE sign-in and grant
`static-data.admin` through a group or a member-state rule. See
[Confidential EVE sign-in](#confidential-eve-sign-in) for first-administrator
setup. Update the server and app together. Public status and job reads still
work without signing in (ADR 0018).

### Organisation tree

Set `KANAME_ORG_TREE` in `deploy/.env` to `corporation:<id>`,
`alliance:<id>`, or `coalition:<id>,<id>[,...]`. Use positive decimal EVE IDs.
A coalition needs at least two distinct alliance IDs. Leave the setting unset
or empty to run without a tree. A non-empty invalid declaration stops the
server and names `KANAME_ORG_TREE` in the startup error.

The monolith refreshes public corporation and alliance IDs at startup, hourly,
and when the first verified sign-in or link registers a character. Refresh
requires enabled future calls and execution, enabled Redis, and a service
secret (`SERVERPOD_SERVICE_SECRET` in Compose). It uses the shared ESI scheduler
without an EVE token and doesn't require a tree or an EVE SSO registration.
A failed lookup leaves the last valid observation in place until a later
refresh succeeds.

### Member states

Set `KANAME_MEMBER_STATE_RULES` in `deploy/.env` and recreate the server
container to apply it. For example, with `KANAME_ORG_TREE=alliance:99000001`:

```dotenv
KANAME_MEMBER_STATE_RULES=tree=member,corporation:98000001=none,alliance:99000002=guest
```

The server uses the first matching rule: exact corporation, exact alliance,
then `tree` for characters inside the declared tree. In this example, the
corporation rule wins even inside the tree. Other in-tree characters are
members, and characters in alliance `99000002` are guests. A rule that assigns
`member` outside the tree gives no state and does not try a lower-priority rule.
If `KANAME_ORG_TREE` is unset, `tree` rules never match. Exact guest rules
can still match.

Use `member`, `guest`, or `none` and positive decimal IDs. An empty or unset
setting assigns no state. An invalid value, duplicate selector, or value over
16 KiB prevents startup and names the setting.

**Account and characters** shows the strongest state among the account's
linked, unblocked characters. It names the characters that give the pilot
that status and lists active group memberships. A failed ESI lookup keeps
the last valid affiliation. These rules do not control sign-in or ESI
authorization.

### Permissions from member state

Set `KANAME_STATE_CAPABILITY_GRANTS` in `deploy/.env` and recreate the server
container to apply it. For example, `member:static-data.admin` lets members
update or roll back static data and change auto-update. A comma-separated
list can grant permissions to `member` and `guest` separately. Empty or unset
grants nothing. `none` is not a valid state grant. A duplicate, unknown or
reserved permission, a malformed entry, or a value over 16 KiB prevents
startup and names the setting. Use the protected Administrators group for
access administration and ESI route totals instead.

### Privacy threshold for totals

Totals over members' data, such as ESI route totals, are shown only when at
least 5 distinct accounts contribute. Alts count once. To raise the minimum,
set `KANAME_PRIVACY_MINIMUM_MEMBERS` in `deploy/.env` to a whole number of 5
or more and recreate the server container. Empty or unset means 5. A value
below 5, or one that is not a whole number, prevents startup and names the
setting.

### ESI vault backups

Back up `KANAME_ESI_VAULT_KEY` separately from Postgres. The key is 32 random
bytes encoded as standard Base64. If the previous vault setup used
`SERVERPOD_PASSWORD_esiVaultKey` or the Serverpod `esiVaultKey` password, supply
the same key in `KANAME_ESI_VAULT_KEY`. Do not put it in the database, version
control or the database backup. Restore the matching key before starting a
restored server. Without it, members must authorize credentials again. Do not
reuse the service secret or generate a new key on restart.

### Stop the stack

To stop services while keeping the database and Redis data:

```sh
(cd deploy && docker compose down)
```

This keeps the named volumes `pgdata` and `redisdata`, so the next `up` starts
on the existing database and applies no migration twice.

### Delete the stack data

**Destructive reset:** `mise run stack:down` stops the stack and deletes its
Postgres and Redis data volumes, including any stored vault credentials.
Use it only when you intend to discard the data, not as a backup step.
Keep a restorable database backup and its separately stored, matching
`KANAME_ESI_VAULT_KEY` if the vault is in use.

```sh
mise run stack:down
```

## Confidential EVE sign-in

The server reads `KANAME_ESI_SSO_CLIENT_ID`, `KANAME_ESI_SSO_CLIENT_SECRET`,
`KANAME_ESI_SSO_REDIRECT_URI` and `KANAME_ESI_VAULT_KEY` from its environment.
Use a separate canonical Base64 key encoding 32 random bytes. An absent or
invalid registration or key disables sign-in. The public API reads stay open,
but the web app needs a signed-in pilot for every page. Without a valid EVE
application registration and the vault key, the web app cannot sign anyone in,
so a browser shows an unreachable-server page even while the server is healthy.
Check `/readyz` to tell the two apart.
Keep the client secret and vault key out of app configuration and logs. The
callback is `/auth/esi/callback` on the configured HTTPS origin. The
loopback stack can opt into exactly `http://localhost/auth/esi/callback`
with `KANAME_ESI_SSO_ALLOW_LOCAL_HTTP=true`.

`KANAME_ESI_SSO_ADMIN_CHARACTERS` is a comma-separated list of positive CCP
character IDs. Missing or invalid input leaves first-administrator setup
disabled. On a fresh or upgraded install, sign in once through a listed
character to establish the protected **Administrators** group. The first
eligible ordinary sign-in creates the group and its first membership together.
Later changes to the list do not change who is an administrator. A character
known to have transferred cannot claim first-administrator access.

Open **Corp → Groups and access → Administrators**. Search for a character
on a second account, check the main and portrait, then choose **Add** and
**Make administrator**. The account needs a character that can sign in.
Adding or removing an administrator requires confirmation. Neither has Undo.
Keep two active administrators. Kaname refuses to remove the last one, but
a verified CCP transfer can still leave nobody able to administer the install.
First-time setup stays closed. Assignments never follow a transferred character.

The [sharing policy](#upgrading-to-the-sharing-policy) in **Corp → Sharing
policy** decides which EVE permissions Kaname requests. Without a policy, pilots
can sign in but Kaname requests no Skills permission. The server reads
`KANAME_ESI_SCOPE_POLICY` only while no policy exists, and copies it to
version 1. After that it ignores the setting.

In **Account and characters**, open the linked character's details.
Use **Allow** to request Skills for that character, or **Allow again** to
renew it. **Remove** stops new reads even if the server requires Skills.
It clears the permission in Kaname, not at EVE Online. To change where a
character is read, start the move on the connected desktop that will read
it. Only that computer can give control back. If a move stops midway,
open Details on that computer to continue it.

One sign-in lets a pilot request Skills access for a linked character.
EVE must approve the request as that character. If the pilot approves as
someone else or EVE omits Skills, retry the permission request, not sign-in.
Only the app that started the request can show the other character's name,
and only if that character is still on the same account.

**Read skills** uses the selected character's permission, even if another
character signed in. Kaname records the call under the character and account
that made it, not whoever owns the character when EVE replies. Call history
keeps metadata for seven days, not the Skills response. Removing permission
stops new reads. It does not erase those records.

### Upgrading account actions

Upgrade the database and all servers that can change an account before
serving the new app. Do not mix server versions. Older apps may lack Undo
and display account IDs. A new app on an older server can add a character
without Undo. Group management requires matching builds.

Only the session that added a character can undo it. Undo keeps the
character's permissions. It cannot restore a retired account. The app
offers Undo for eight active seconds. The server refuses it after five
minutes, a main change or a change to that link.

Before rolling back, stop all account writers and invalidate pending
Undo requests in Postgres:

```sql
UPDATE esi_identity SET "linkDigest" = NULL, "linkExpiresAt" = NULL
WHERE "linkDigest" IS NOT NULL;
```

Keep the extra columns and the current account data. Start the previous
server version before reopening the site. Do not restore an older roster.

### Updating connected desktop and phone sign-in

Update the server and apps together. Deploy the server first, then update
all desktop and phone apps before anyone starts a new sign-in. Finish or
cancel pending requests before the upgrade. An old app cannot start a
request on the new server. On an old server, a new app asks for a server
update before it opens EVE. Retry after the update. A code cannot bridge
versions. Web sign-in still returns to the web app. Keep the registered EVE
callback on the server. Never register the phone link or the computer's
return address with EVE.

Approve only a sign-in you started in Kaname. Another app on the device
could start its own request and send you to a genuine EVE page. If you
approved an unexpected request, open **Account and characters → Devices**
in a trusted session and end the unfamiliar session there. Check Devices
again if a connection failed just as you finished signing in. The server
may have created a session even if the answer never reached the app.

For sign-in, adding a character, signing a character in again or allowing
a server permission, leave Kaname open while you approve on EVE. On a
computer, return to Kaname after the browser reports the result. On a
phone, press **Open Kaname** if the browser stays open. Approval alone
doesn't mean the app signed you in.

For sign-in, **Open the page again** reopens the same request. For the
other three actions, **Open EVE Online** does the same. Neither extends
the five minutes. If the browser still doesn't return, choose
**The browser didn't hand back to Kaname?**, then
**Open EVE Online**. This abandons the old request. Approve the new one
and enter the code only in the app that started it. Never share the code.
If the request has ended, start again in Kaname.

A phone can resume an approval only over HTTPS, on the same installation,
with unlocked secure storage and time left in the original five minutes.
For a change to an account, the phone also needs the same saved session.
A code you typed is never saved. A computer cannot resume after it exits.

If the app closes after sending a change, check your account when you
reopen it. Kaname reloads rather than sending the change twice. If a
sign-in answer went missing, check **Devices** for a session you don't
need. Unlock the phone and reopen Kaname to clear expired approvals that
couldn't be removed while it was locked.

### Checking the desktop return

On Windows, Linux and a signed, sandboxed Mac build, use a test account,
the default browser and an HTTPS server. Start a sign-in and choose **Open
the page again**. Approve in one tab and leave the browser in front.
Kaname should not take focus. When you return to the app, check the name
and the destination. The other tab must not sign you in again. Repeat,
this time cancelling in Kaname and starting a new sign-in before approving
in the old tab. The new request must still be waiting. After you quit
Kaname the browser may show its own connection error.

On Linux, lock the keyring before launch. Unlock it and choose **Try
again**. Check that the saved account returns. Lock it while signing in
and check for the temporary session warning. Unlock it, choose **Try
saving again** and restart. You should have the same session.

On the Mac, keep an existing local EVE approval on the test computer.
Check that the signed app can receive the browser result, restart with the
same server session and still read locally. Signing out of Kaname must not
remove that local approval from Keychain. For the Windows restart check,
use the `KANAME_LOCAL_SESSION_TEST` command below from the Windows checkout.

### Checking the phone return

Use signed builds on an iPhone with Safari and an Android phone with Chrome.
Use an HTTPS installation and a test account. Start a sign-in, leave the
app running and approve on EVE. Check that the app returns to the intended
page once. Repeat after closing the app while EVE is open. If the browser
blocks the automatic return, press **Open Kaname**. Press it again after
sign-in. It must not start another session or change the page.

Cancel a request and open its old tab while a new one waits. Check that the
old tab cannot finish or cancel the new request. Try a blocked link with
**Use a code instead**. Check that neither Back nor a restored screen shows
the return address. Do not copy real addresses into a terminal or a report.

Repeat on both phones with a test character. Decline on EVE and check
that nothing changes. Approve Skills as a different character and check
that Kaname names the mismatch. Retry as the selected character and check
that only that character gains access. Block the browser launch, then
restore it and retry. The original request should still work.

Use a disposable test account for these checks. If another app handles
the return link, it must not be able to finish Kaname's request. Forward
the approval page to a second test phone. The second phone must not sign
in, and the original should still be waiting. Lock secure storage before
returning to a stopped app. Check that it does not open private data.
Try reinstalling the app and restoring a backup to a second device. Neither
installation should inherit an unfinished approval or a saved session.

### Checking keyboard and screen reader behavior

Open sign-in with the keyboard. In the waiting sheet, Tab should reach
help, Cancel and the reopen button in order. Escape goes back from help,
closes a wait and does nothing while Kaname checks an answer. After Cancel,
check that focus returns to the button you used. On a phone, enlarge text
and check that the last action stays reachable above the keyboard.

Use VoiceOver on iPhone and TalkBack on Android. Leave the browser in
front until Kaname has an answer. The app should not take focus. When
you return, listen for one current result, not earlier steps or a countdown.
A check that finishes in under a second should be silent. Try again with
secure storage locked and check that you hear the warning.

### Hostname and session cookie

On the web, sign-in sets the session as the `__Host-kaname-session` cookie.
It is Secure, HttpOnly, SameSite=Strict and has no `Domain`, so only the
exact host that set it receives it.

Serve the web app, `/api/` and `/auth/esi/` on the same origin. The scheme,
hostname and port must all match for web sign-in. Give Kaname a hostname
of its own. Cookies ignore ports, so a service on another port of the same
hostname receives Kaname's session cookie. Separate ports are not enough.

`http://localhost` is for local development only. It works because the server
accepts that one callback when `KANAME_ESI_SSO_ALLOW_LOCAL_HTTP=true`. A
production install uses an HTTPS origin and leaves that setting unset.

The browser callback and completion replies use `no-store` and `no-referrer`.
Do not log authentication requests or responses at any proxy. Exclude
`/auth/esi` and its subpaths from access logs. Remove the URI, all request
and response headers and both bodies from traces and error logs too. A
`Referer` can carry the callback URL. A `Location` can carry a one-time
answer. The shipped Caddyfile removes `request>uri`, `request>headers` and
`resp_headers` even when it cannot reach Kaname. Configure the outer TLS
proxy to do the same, then test with synthetic values and the server down.

These headers do not erase browser history. The browser or operating system
can retain the address after the tab closes. Never share callback or return
addresses, screenshots of codes or network traces. The answer expires with
the request and cannot finish it without the originating app's proof.
Skip access logs for access control, member roster and account RPCs. The
shipped Caddy config covers `/api/accessControl`, `/api/memberRoster` and
`/api/memberAccount`, including their method paths.
The browser must keep Kaname's short-lived attempt cookie. Other cookies on
the same host do not affect the sign-in check.

Keep the application server and Postgres clocks synchronized to UTC. New
sessions last 30 days from sign-in, even with daily use. The browser cookie
gets only the time left. Upgrades keep existing deadlines. Postgres enforces
the deadline. Once it removes an expired session, moving the clock back
cannot restore it.

Each character can have eight active sessions. A ninth sign-in ends the one
used least recently. Unknown activity comes first, then the oldest session
on a tie. Kaname records the client and system families and approximate use
in five-minute intervals. It does not store a device name, address or raw
user agent for the list.

Desktop and phone apps save one session in the device's secure storage. On
restart, the app checks that session with the same server before showing
private data. If the server is offline, use **Try again**. Changing the
server, including its port or API path, forgets the old sign-in on this
device. It does not sign out your other devices.

If secure storage is locked, unlock it and choose **Try again**. You can
also sign in again. If the app cannot save the new sign-in, you can still
use it until you close Kaname. Unlock storage and choose **Try saving
again** to keep that session. **Dismiss** hides the warning without saving.

Normal builds never save sessions at `http://localhost`. To test restart
against the local stack on Windows, run this from the Windows checkout:

```sh
mise exec -C app -- flutter run -d windows --dart-define=KANAME_SERVER_URL=http://localhost/api/ --dart-define=KANAME_LOCAL_SESSION_TEST=true
```

Sign in, close the app, then run the same command. Check that the same
character returns without another EVE sign-in or a new entry in the list.
Sign out and restart once more to check that the sign-in page returns.
Use this flag only on a trusted test computer. Another local service could
listen on that address and receive the saved session. The flag has no effect
on phones or other HTTP addresses.

**Sign-out not confirmed** means Kaname has hidden private data but cannot
confirm the server ended the session. Keep the app open and choose **Sign out
again** when the connection returns. Closing the app can lose the ability to
retry. If both local storage and the server were unavailable, a saved
sign-in may still work. You can also end it from another device.

If you close the app while removing a character or using **Undo**, Kaname
may need to end that session before you can sign in again. It never repeats
the removal. Check the character list after signing in.

Open **Settings → Account and characters → Where you're signed in** to see your browsers and apps,
including sign-ins with your other characters. **This browser** or **This
app** marks the one you're using. Its end date uses your local time.
**Sign out** on another row ends just that sign-in, without asking you to
confirm. The next time you use that browser or app, sign in again.

**Sign out everywhere else** keeps this sign-in and ends all others on
your account, including any you haven't loaded. It asks for confirmation.
A sign-in that finishes after the server accepts your request stays active.
If Kaname can't confirm the result, **Check again** only reads the list.
It doesn't send another sign-out request. Return to Account and characters to see the
result if you left while waiting. Reloading the tab or closing the app
clears the reminder.

### M3 live check

Use the local stack and test accounts. Set `KANAME_ESI_SSO_CLIENT_ID`,
`KANAME_ESI_SSO_CLIENT_SECRET`, `KANAME_ESI_VAULT_KEY`,
`KANAME_ESI_SSO_REDIRECT_URI=http://localhost/auth/esi/callback` and
`KANAME_ESI_SSO_ALLOW_LOCAL_HTTP=true` in `deploy/.env`. Use the same callback
in the EVE application registration.

1. Set `KANAME_ORG_TREE` to the main character's corporation or alliance,
   set `KANAME_MEMBER_STATE_RULES=tree=member`, and leave
   `KANAME_STATE_CAPABILITY_GRANTS` empty. Use an install that has not claimed
   its first administrator, or start with an existing administrator account.
   For a first claim, set `KANAME_ESI_SSO_ADMIN_CHARACTERS` to the main's CCP
   character ID. Run `mise run stack:up` and open `http://localhost/`.
2. Sign in as the main. In **Settings → Account and characters**, choose
   **Add a character** and approve the alt. After the server checks the
   affiliation, reload the page. Check that the roster
   marks the main and lists the alt, that the main's saved affiliation is
   inside the tree, and that the account state is **Member**.
   Sign in as the alt in another browser profile. Confirm that both sign-ins
   have the same roster, access and group assignments.
3. In a separate profile, sign in with a different in-tree account. Confirm
   that the Admin area is absent and the **Static data** bookmark shows no
   build controls. In the administrator's profile, open **Corp → Groups and
   access → New group**. Name the group and choose **Create group**. Turn
   on **Manage static data**. Under **Members**, search for the signing
   character by name. Check the portrait and main before adding the pilot.
   Membership covers every character on that account.
4. In the target profile, reload Kaname while signed in. Open
   **Admin → Static data**, toggle **Auto-update**, wait for the confirmed
   value, then restore it. In the administrator's profile, remove that
   account from the group. Reload Kaname in the target profile and confirm
   the Admin area is absent again and the **Static data** bookmark refuses
   access. The device bundle is still visible under **Settings → Server
   connection**.
5. In another profile, sign in with an unlinked character outside the tree.
   After the server checks the character’s affiliation, reload the page.
   If that account has no other access, check that Kaname shows the no-access
   page. If it can still open Settings, reload the app and verify
   that the character does not confer member access. Check any remaining
   permissions against the account’s other characters and groups.

### Before the M4 owner walk

Signed out, every address shows the sign-in page. Signed in, an account that
is neither a member nor a guest and holds no permission opens the no-access
page, including from a deep link. So before the walk, make the walking
character's account read as a member.

1. Set `KANAME_ORG_TREE` to the character's corporation or alliance.
2. Set `KANAME_MEMBER_STATE_RULES=tree=member`, as in
   [Member states](#member-states). Recreate the server container.
3. Sign in in the browser. The server reads the character's affiliation
   after the first sign-in, so the first page can be the no-access page.
   Choose **Check again** after the affiliation check finishes. If you
   still have no access, give your Kaname admin the character name on that
   page. Once they grant access, choose **Check again** without signing out.

A character outside the tree or without a matching rule gives the account
no state. Other characters, group rights or delegation may still allow access.

### Managing groups

Open **Corp → Groups and access**. The old `/settings/access` bookmark
opens the same page. Settings no longer lists it. Access administrators,
group managers and people with **Manage sharing policy** see Corp. That right
opens only the Sharing policy page, where its holders see the names of all
active groups but no members, managers or counts.

- **Access administrators** can create, rename and archive groups. Use a
  distinct name. Capitalization alone doesn't distinguish two names.
  Each change to a right saves separately. Archiving clears the group's
  rights, members and managers. You can't undo it.
- **Managers** can add and remove members of their own groups. To delegate,
  open a group as an administrator and choose **Add a manager**. Managing a
  group doesn't make you a member or grant you its rights.
- **Both roles** add the whole account, even when they search for an alt.
  Check the name and portrait first. Undo is available for eight seconds
  after adding a new member or manager. If a change has an uncertain result,
  choose **Check** before trying it again.

Administrators can search from three letters at the start of any word.
They see up to five matches with the main and member state. If names match,
compare the mains and portraits. The numbers distinguish characters, including
matches outside the five shown. In a membership list, numbers count only
rows in that list. When in doubt, search for another character on the account.

Managers need the full name, ignoring capitals. They see only the matching
name and portrait. Two matches mean nobody can be added by that name. Ask
for another character name. Managers see the character used to add the member,
not a replacement main. An old membership or a character that has left the
account may show **No name to show**. Ask an administrator before removing
an unidentified member.

An administrator can discover who has registered by trying prefixes.
A manager who knows two names may infer that they belong to the same account
from an existing membership. Kaname allows each searching account 30 searches
in any 60 seconds across all devices, groups and roles.

### Upgrading Groups and access

Back up Postgres and stop all servers that can change groups. Run the stack's
`migrate` service, then deploy the matching server and app builds together.
Existing memberships and manager assignments keep their rights. A manager may
see an unnamed member if the original assignment did not record a character.

Check that an administrator can open **Corp → Groups and access** and that a
delegated manager sees only their own groups. An older app cannot manage groups
on the new server. If the app asks for a server update, check both builds.

If the upgrade fails, keep group management offline. Restore the backup if
needed, apply the migration and start matching builds before reopening access.
Do not bring back a server that accepts assignments by account number, even
temporarily. It would let callers bypass the character and account checks.

### Upgrading to the sharing policy

This release moves `KANAME_ESI_SCOPE_POLICY` into the database. The first start
copies it to version 1 of the sharing policy. Later changes happen in **Corp →
Sharing policy**. Skills permissions that pilots gave before the upgrade keep
working.

`caddy` below means the `caddy` service of the Kaname stack. If another web
server runs in front of it, leave that one running. It may serve other sites.

1. Save a copy of `KANAME_ESI_SCOPE_POLICY` and `KANAME_ESI_VAULT_KEY` outside
   the server. Leave both in the environment.
2. Close the site, then stop the server:

   ```sh
   (cd deploy && docker compose stop caddy && docker compose stop server)
   ```

3. Back up Postgres.
4. Install the new server and app builds together. Keep `caddy` stopped, apply
   the migrations and start the server:

   ```sh
   (cd deploy && docker compose up --detach --wait --build server)
   ```

   This runs `migrate` first. Don't use `mise run stack:up` here, because it
   also starts `caddy`.
5. Read the policy line in the log:

   ```sh
   (cd deploy && docker compose logs server | grep 'sharing policy:')
   ```

   Continue when the newest line says that the setting `was copied to
   version 1`. If you never used the setting, continue when it says
   `none exists`. Kaname then requests no EVE permission until someone saves a
   policy.

   - `could not confirm` means that the copy may have failed. Leave the setting
     in place and run `docker compose restart server` in `deploy/`. If the copy
     was saved after all, the log then says `version 1 is in use`, and you can
     continue.
   - `is invalid`, or `none exists` although you used the setting, means that
     Kaname made no version and lost nothing. Correct the setting and run the
     command from step 4 again.
6. Open the site:

   ```sh
   (cd deploy && docker compose up --detach --wait caddy)
   ```

   Open the details of a character that had allowed Skills and choose **Read
   skills**. The skills load without a visit to EVE. Then open **Corp → Sharing
   policy** and check that Skills has the level from the setting. Without the
   setting, that page says `No sharing policy yet` instead.
7. Remove `KANAME_ESI_SCOPE_POLICY` at the next planned restart.

**Going back is supported only before step 6**, while the site is closed. The
older release refuses the newer database, so you need the backup:

1. Keep `caddy` stopped and stop `server`.
2. Follow the rule about linked devices and backups in
   [Desktop holder and recovery](#desktop-holder-and-recovery).
3. Restore the backup from step 3.
4. Start the older `server` build with the same vault key and the setting. Then
   start `caddy` with the older app build.

Nobody has used the new server at that point, so pilots lose nothing. The next
upgrade copies the setting again.

**After the site has opened, don't restore that backup.** It would bring back
rights and sessions that were removed since, and lose links and permissions
that were made since. Repair a fault with a corrected build on the current
database. You can stop `caddy` until that build is ready. Saved permissions stay
in the database.

### Upgrading M2 sign-ins to member accounts

Back up Postgres and stop the app server before running the stack's `migrate`
service. The upgrade makes each existing character the main of a separate
account. It preserves valid Kaname sessions and their signing characters,
and leaves the ESI grant, scope opt-ins and holder assignment where they are.
It does not link characters based on matching owner hashes.
It removes sessions that have already expired by Postgres UTC and sessions
with no signing identity.

Sign in, open **Settings → Account and characters** and choose **Add a character**. Complete
CCP sign-in with the alt and finish the link in Kaname. You can select a
different main or unlink any other character. Switching main does not grant
administrator access. Unlink signs out every session that used the removed
character. The confirmation starts with **Also remove its EVE permissions**
selected when Kaname can remove them. Clear it to leave server access with
the character. The next account that links the character can manage it.

Only the computer that controls reading can erase its local permission.
It does so before sending the unlink. If the server refuses, that local
permission stays deleted. Unlink never gives control back to the server.
Give reading back first if you need to change computers. An unfinished move
can leave a permission on the server or the computer. Settle the move before
unlinking if you want to check or remove that permission.

Update the app before using Unlink on an upgraded server. The server rejects
the old request without removing the character. An old app may sign you out
because it cannot confirm the result. A new app on an older server explains
that removal keeps all permissions and asks you to confirm that separately.

When a verified CCP proof shows a different owner, Kaname ends that
character's old sessions and removes its server ESI grant and opt-ins. The
new owner must use ordinary connected sign-in first. Kaname creates a new
account without moving or revealing the former owner's private history.
If no desktop holder remains, the new owner can authorize server skills
after sign-in under the existing scope policy. If a desktop still holds a
completed reservation, server ESI stays blocked until that desktop completes
ordinary Return with its saved proof and generation. The new owner must then
authorize a fresh grant. An unfinished Take cannot complete ordinary Return.
If the desktop cannot return the holder, there is no operator reset in this
release.

Upgrade the server before the desktop. To authorize native skills from a
completed Take, sign in to the originating server so the desktop can confirm
the saved reservation. An older or unreachable server cannot confirm it. If
the original device can park and reach the server, ordinary Return still works
with the saved proof. Standalone authorization and native token refresh do not
need a Kaname server connection. Older desktop builds do not enforce the new
check before activation.

### Test both sign-in modes locally

1. In the [EVE developers portal](https://developers.eveonline.com/), register
   two applications with ESI access. Select only `esi-skills.read_skills.v1`
   for each. Register the stack app at `http://localhost/auth/esi/callback`.
   Register the native app at `http://localhost:48175/auth/esi/callback`.
   Neither URL has a trailing slash. Kaname does not use the native app's
   secret if CCP issues one.
2. Copy `deploy/.env.example` to `deploy/.env` if the file does not exist.
   Fill the three required stack secrets with separate random values. In
   that ignored file, set the confidential app's client ID and enter its
   secret yourself. Generate a separate key with `openssl rand -base64 32`.
   Never share the client secret or vault key.

   ```dotenv
   KANAME_ESI_SSO_CLIENT_ID=your-stack-client-id
   KANAME_ESI_SSO_CLIENT_SECRET=your-stack-client-secret
   KANAME_ESI_SSO_REDIRECT_URI=http://localhost/auth/esi/callback
   KANAME_ESI_SSO_ALLOW_LOCAL_HTTP=true
   KANAME_ESI_VAULT_KEY=your-base64-vault-key
   KANAME_ESI_SCOPE_POLICY='{"revision":1,"enabledModules":["personalSkills"],"classes":{"characterSkills":"required"}}'
   ```

   On a stack without a sharing policy, the last line becomes version 1 at the
   first start. Skills is then **Required**. On a stack that has a policy, the
   line does nothing. Set Skills in **Corp → Sharing policy** instead.

3. Give the test account access before opening Settings. On a fresh test
   stack, set `KANAME_ORG_TREE=corporation:<id>` in `deploy/.env`, replacing
   `<id>` with the test character's corporation ID. Set
   `KANAME_MEMBER_STATE_RULES=tree=member`. This gives every character in
   that corporation member status. On an existing install, use an account
   that already has access instead of changing the [rules](#member-states).
   You don't need `KANAME_ESI_SSO_ADMIN_CHARACTERS` for this test.
4. Run `mise run stack:up` and open `http://localhost/`, not `127.0.0.1`.
   Choose **Sign in with EVE Online** and approve in the new tab. Return
   to Kaname when prompted. If you see the no-access page, choose
   **Check again** after the server checks the character's affiliation.
5. Open **Settings → Account and characters** and choose **More** on the
   character's card. Choose **Allow**, then **Allow on EVE Online**.
   Approve as that character and return to Kaname. Choose **Read skills**
   and check the skill count and total skill points. Close the details
   and open **Settings → Your EVE requests**. Look for **Read skills**
   marked **Answered** for that character.
6. In a Linux desktop session with an unlocked keyring, start the native app:

   ```sh
   mise exec -C app -- flutter run -d linux --dart-define=KANAME_SERVER_URL=http://localhost/api/
   ```

   On Windows, run the corresponding `-d windows` command from the Windows
   checkout. If the sign-in page names a different server, choose **Change**,
   enter `http://localhost/api/` and choose **Use this server**. The saved
   address takes precedence over `KANAME_SERVER_URL`.
7. Keep Kaname open and sign in to the server as the same character. Check
   that the browser names that character and Kaname signs you in without
   asking for a code. Then open **Settings → EVE on this computer**, enter
   the native application's public ID in **Native SSO client ID** and
   choose **Save client ID**.
8. Return to **Account and characters** and choose **More** on the same
   character's card. Choose **Move reading to this computer**, confirm the
   move and approve on EVE. This approval needs no typed code.
   Choose **Read skills** and check the count and total skill
   points. Reopen Details in the web app. It should show **Another computer**
   and no read button. Back on the desktop, choose **Let your Kaname server
   read it**, then **Stop reading here**. Approve server access on EVE and
   check that Kaname receives the result without a code.

After Redis starts or loses its scheduler state, the first eligible skills
read can go through immediately. If another request is already checking the
same EVE rate limit, Settings shows the refusal and the time you can retry.

### Storage on a connected device

The app needs both the saved credential and its matching local installation
record to restore a session. A locked store or a second app instance can leave
sign-in available only for the current run. Never copy a keyring or a database
to move a session between installations. Sign in again on the other device.

- Windows uses the current user's DPAPI store. On Linux install libsecret and
  unlock a Secret Service keyring. On macOS sign the sandboxed build with a
  provisioning profile that allows Keychain access and local connections.
  Updating the binary can retain a session if both the app data and the OS
  store survive. Removing app data invalidates the saved copy.
- Sign iOS builds with the app ID and Keychain Sharing in Debug, Profile and
  Release. The app uses device-only Keychain items and excludes the local
  record from backup. Uninstalling need not erase the Keychain item.
- Android keeps the record under the no-backup directory. Exclude the secure
  preferences, wrapped key and configuration from cloud and device transfers.
  This build does not register for Android-to-iOS transfer. If you register a
  signed pair, exclude those same three files from cross-platform transfer.

Reinstalling on a phone requires a new sign-in. If the phone cannot exclude
its installation record from backup, the app cannot save a session or resume
an interrupted approval.

### Desktop holder and recovery

Native solo uses a separate credential database and the system keyring.
Linux builds need `libsecret-1-dev`; the running app needs an unlocked
Secret Service session. The database and its matching keyring are not an
export or a general-purpose solo store. Do not copy either to another device.

After taking a server-held character to a desktop, the original device must
park before the server can take the holder back. Use the same device to
resume an interrupted Take while ownership is unchanged. After a character
transfer, only a device that saved the completed reservation can park and
return it. A lost reply, an empty replacement keyring or a lost device
does not release the assignment. Verified reclaim is planned for M7.

The original computer can finish an interrupted move for a linked character
even when the pilot signed in through a different character on that account.
Once the handover finishes, the server has no Skills permission or consent
left for that character. Returning control does not restore access. Approve
Skills again on EVE before the server can read.

Removing Skills on the original computer stops local reads but keeps the
assignment. The computer can give control back when the character is
eligible. If the computer stopped but the server didn't confirm the return,
retry on that computer. It keeps its proof and cannot switch EVE application
registrations while the return is unresolved. A newer handover can prevent
the original computer from confirming that return. Keep the original
keyring and database. There is no remote reset.

Before restoring a server backup, stop dispatch on linked devices and resolve
their holder assignments. A restored database cannot prove that another
holder stopped. Restore the matching vault key separately. Leave ESI off
if you cannot confirm that the old holders stopped.

## Clients and proxies

The server holds at most 16 open announcement streams per client, and 2,000
in all. A client is the address its connection comes from; IPv6 clients in
the same `/64` count as one. A refused subscription ends at once with no
event, and the app tries again later.

When a connection comes from a trusted proxy, the server takes the client's
address from the proxy's `X-Forwarded-For` header instead: the rightmost
address in it that is not itself a trusted proxy. The server's
`KANAME_TRUSTED_PROXIES` setting lists the trusted proxies, as IP addresses
and CIDR ranges separated by commas. Unset or empty trusts nobody, and an
invalid entry stops the server at start-up, naming the entry.

The server reads only the last 2 KiB and the rightmost 20 entries of that
header, from the right. When a trusted proxy's header is missing or empty,
reaches an entry that is not an IP address before the client's address, or
has no untrusted address within those bounds, the server counts the stream for the proxy's own address: every client
behind that proxy then shares its 16 places. The server logs a warning with
the reason `no usable forwarded header` and the proxy's address, at most
once a minute per proxy. Seeing it means the proxy in front is not sending
the client's address.

### The shipped stack

`compose.yaml` pins the stack's internal network to `172.30.0.0/24`, with
gateway `172.30.0.1`, and lets Docker hand out addresses only from
`172.30.0.128/25`. Caddy has the fixed address `172.30.0.10`, outside that
range, and the server trusts exactly that address. Caddy replaces any
`X-Forwarded-For` a client sends with the address the connection came from,
so a client cannot choose its own bucket.

Locally, the stack publishes Caddy on `127.0.0.1` only. A browser on the
stack host reaches Caddy through Docker's gateway, so all local clients count
as one client, the gateway's address. That is expected for a loopback stack.

If `172.30.0.0/24` overlaps a network you already use (another Docker
network, a VPN), change the subnet, the gateway, the dynamic range, Caddy's
`ipv4_address` and `KANAME_TRUSTED_PROXIES` together. Caddy's address must
stay inside the subnet and outside the dynamic range, and the server must
trust only that address, never the whole subnet.

A stack started before the subnet was pinned keeps its old network until the
network is recreated. Run `(cd deploy && docker compose down)`, which keeps
the data volumes, then start the stack again. Do not use `mise run
stack:down` for this: it deletes the database.

### A public deployment

Caddy is meant to be the edge of a public deployment: the client's
connection reaches it directly, and it writes the real client address. A
proxy, CDN or tunnel you put in front of Caddy changes that. Caddy then sees
the front proxy as every client's address, and every user shares one bucket
of 16 streams, unless you configure both trust lists:

1. The front proxy must append the address it received the connection from
   to `X-Forwarded-For`. A proxy that passes a caller's header through
   unchanged lets the caller choose its bucket; never trust one.
2. The front proxy must reach Caddy over a route Caddy can tell apart from
   other callers: give it a fixed address on the stack network, outside the
   dynamic range and distinct from Caddy's and the gateway's. A separate
   Caddy port is not enough, because Caddy's trust list applies to every
   listener. Never trust the Docker gateway: it would trust every local
   caller.
3. Add the front proxy's address to Caddy's `trusted_proxies` and to
   `KANAME_TRUSTED_PROXIES`, beside Caddy's address. The server then reads
   the chain `client, front proxy` and counts the client.

For HTTPS SSO behind an external TLS proxy, preserve the registered host and
the HTTPS scheme in the forwarded headers. Forward `/auth/esi/*` unchanged.
Keep callback queries, the `Cookie` header and the `x-kaname-session` header
out of both access logs and error logs of that proxy. Serve Kaname on a
hostname of its own (see [Hostname and session cookie](#hostname-and-session-cookie)).
Never enable the local HTTP exception on the public origin.

Check the route twice, in this order, and again after any change to the
network or the addresses:

- **Before trusting the front proxy**, check that Caddy sees the proxy's own
  address as its peer, not the Docker gateway's.
- **With both trust lists set, before the route goes public**, check end to
  end: after one real client fills its 16 places through the front proxy, a
  second client still receives announcements, and a forwarded header sent by
  either client changes neither client's bucket.

The project ships no such topology, so these checks are yours.

## Static data

On a start with no active static-data build, the server queues an import of
CCP's latest SDE build on its compute worker. It reads
`https://developers.eveonline.com/static-data/tranquility/latest.jsonl` and
downloads the build's JSONL zip (about 95 MiB; about 560 MiB unpacked into the
container's temporary directory while it imports), so the server needs
outbound HTTPS to `developers.eveonline.com` on first start. The import runs in
the background: the server serves requests meanwhile, and the import takes
about half a minute once the download is done.

When the download fails (no internet access, a firewall, CCP unreachable), the
import is recorded as failed with its reason in the `sde_import` table, the
server keeps running with no active build, and the next start tries again.
There is no import from a local zip for self-hosted installs yet; a later
change adds one.

Open **Settings → Server connection** to see the bundle this device uses.
Administrators with **Manage static data** can open **Admin → Static data**
to see the server builds and the latest check, import and switch. Open
**What changed** to compare the active and previous builds. Record counts
cover the whole comparison. Corporation and alliance records are counted
but not listed.

With a signed-in server admin account, **Update now** asks the server to check
for a newer build. Turn **Auto-update** off to stage a newer build without switching.
**Roll back** switches to the previous build after confirmation and holds the
build it replaced so it is not immediately reactivated.

## Web app

Connected apps load character portraits and corporation and alliance logos
directly from `images.evetech.net`. EVE's image host sees the pilot's IP
address and the requested character, corporation or alliance ID. It may also
see your Kaname site's address. Kaname sends no credentials with these
requests. If the host is blocked, the app uses initials or tickers instead.

The web app is one `--wasm` build that holds two builds of the same code, and
Flutter's loader picks one per browser:

- **Chromium-based browsers** (Chrome, Edge and others) with WasmGC and WebGL
  get the app compiled to WebAssembly with the skwasm renderer, single-threaded.
- **Firefox, Safari and browsers without WasmGC or WebGL** get the app compiled
  to JavaScript with the CanvasKit renderer. Flutter's default allow list keeps
  skwasm to Chromium, and Kaname keeps that default until skwasm has been
  measured on the other browsers.

The stack sends no `Cross-Origin-Opener-Policy` or
`Cross-Origin-Embedder-Policy` header, and the app's bootstrap
(`app/web/flutter_bootstrap.js`) sets `forceSingleThreadedSkwasm: true`. In the
grid spike, multi-threaded skwasm crashed intermittently inside the engine,
while single-threaded skwasm met the same performance budget and never crashed
(`docs/spikes/web-grid.md`). Because the bootstrap forces single-threaded
mode, the app stays single-threaded even if your own proxy adds those headers.
`mise run build:web` checks the setting with
`kaname_tools webbuild --check --single-threaded`.

To turn on multi-threaded skwasm later, make three changes together: remove
the setting from the bootstrap, drop `--single-threaded` from the
`webbuild:check` task, and add both headers to `deploy/Caddyfile`. Do this only
after the crash has been reproduced and fixed upstream.

Caddy serves the web files uncompressed for now, so the first load downloads
the full `.wasm` and `.js` files.

## Checks

`mise run stack:test` runs the stack tests in `server/kaname_client/test/stack/`
against a running stack (`mise run stack:up` first, in the background with
`docker compose up --detach --wait`). They need Docker and are not part of
`mise run check`.

The Caddy idle-download check starts its own container. It needs a native
Linux Docker daemon, direct host access to the Docker bridge, and permission
to set per-container TCP buffer limits. Its drain control uses the kernel's
`TCP_INFO` advertised-window fields (`tcpi_snd_wnd` and `tcpi_rcv_wnd`). It does
not need the Compose stack.
