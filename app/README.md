# kaname_app

Kaname runs on the web, Windows, Linux, macOS, Android and iOS.
See the [repository README](../README.md#development) for setup.

## Running against a server

The web app and any desktop or phone app with a server require sign-in
and account access before you can open Settings. For local testing,
[configure EVE sign-in and access](../deploy/README.md#test-both-sign-in-modes-locally)
before starting the stack with `mise run stack:up`.

### Web

Open `http://localhost/` on the stack host. The app calls `/api/` on the
same origin. Profile and release builds ignore `KANAME_SERVER_URL`. Debug
builds accept it, but sign-in still requires the page, API and EVE callback
to share the same scheme, host and port. Pointing a separate Flutter web
server at `http://127.0.0.1:8080/` won't let you sign in.

### Desktop and mobile

Set `KANAME_SERVER_URL` to the API base URL. Use HTTPS for sign-in except
on the local development stack. For example, from the repository root on
the Windows host running the stack:

```sh
mise exec -C app -- flutter run -d windows --dart-define=KANAME_SERVER_URL=http://localhost/api/
```

The only HTTP origin that allows sign-in is `http://localhost` on the
default port. A normal build keeps that session only until you close the
app. On a phone or emulator, use an HTTPS address the device can reach.

To switch servers, sign out, choose **Change** on the sign-in page, enter
the full API address and choose **Use this server**. The app saves the
address on that device and uses it instead of `KANAME_SERVER_URL` on
restart. Changing servers forgets the previous sign-in on this device.
The address must be an absolute `http` or `https` URL. With neither a
saved address nor a build-time address, the app makes no server calls.

### Check the connection

After sign-in, the status bar and **Settings → Server connection** show
whether the app can reach the server and whether part of it is down.
Viewers with `access.admin` can see the server version and individual
dependencies in **Admin → Install health**.
