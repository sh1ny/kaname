# A1: browser cookie and window check

Task 1.4. Run on 2026-12-09 in WSL Ubuntu, after the gaming check reported the PC idle. The owner had said no approval is needed before each Chrome run (2026-12-09).

- Browser: `chrome-headless-shell` 159.0.8154.59 (installed with `npx @puppeteer/browsers install chrome-headless-shell@stable` into a temporary folder, deleted afterwards).
- Driver: the Node 24 script below, using the DevTools protocol over the built-in `WebSocket`. One Node HTTP server listens on one port for both hosts; `127.0.0.1` stands in for EVE's login site, and `localhost` is the install.
- The cookie value is a fixed test sentinel, not a secret.

## Result

A1 holds in Chrome:

1. A page on `http://127.0.0.1` redirects (302) to `http://localhost/callback`, whose response sets `__Host-kaname-session` with `Secure; HttpOnly; SameSite=Strict; Path=/`. Chrome stored it: the request arrived as `Sec-Fetch-Site: cross-site` and carried no cookie, and every later same-origin request carried it.
2. A same-origin `fetch` from the callback page (`/after-callback`) and from the starting tab (`/whoami`) both sent `Cookie: __Host-kaname-session=SENTINEL-A1`.
3. `document.cookie` in the starting tab is empty: the cookie is HttpOnly.
4. The window opened with `window.open('', '_blank')` during a real mouse press (DevTools `Input.dispatchMouseEvent`), then navigated after an awaited `fetch('/begin')`, was not blocked (`popupOpened: true`) and loaded the cross-site page.

Observed requests (port replaced by `<port>`):

```json
[
  { "name": "app", "cookie": null, "secFetchSite": "none", "host": "localhost:<port>" },
  { "name": "begin", "cookie": null, "secFetchSite": "same-origin", "host": "localhost:<port>" },
  { "name": "eve", "cookie": null, "secFetchSite": "cross-site", "host": "127.0.0.1:<port>" },
  { "name": "callback", "cookie": null, "secFetchSite": "cross-site", "host": "localhost:<port>" },
  { "name": "after-callback", "cookie": "__Host-kaname-session=SENTINEL-A1", "secFetchSite": "same-origin", "host": "localhost:<port>" },
  { "name": "whoami", "cookie": "__Host-kaname-session=SENTINEL-A1", "secFetchSite": "same-origin", "host": "localhost:<port>" }
]
```

`popupOpened: true`; `documentCookie: ""`.

What this does not show: other browsers. The owner's walk (M4 step 1) checks the owner's own browser, and the browser check in CI (task 12) checks the full flow against the built app.

## Script

Run as `node a1-check.mjs <chrome-headless-shell binary>`.

```js
// A1 check: Strict __Host- cookie set on a cross-site redirect's response,
// sent on later same-origin fetches, and a window opened on a click and
// navigated after an awaited fetch is not blocked.
// Usage: node a1-check.mjs <chrome-binary>
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const chromePath = process.argv[2];
const log = [];
const waiters = new Map();
const hit = (name, req) => {
  log.push({ name, host: req.headers.host, cookie: req.headers.cookie ?? null, secFetchSite: req.headers['sec-fetch-site'] ?? null });
  waiters.get(name)?.(req);
};
const waitFor = (name) => new Promise((r) => waiters.set(name, r));

const appPage = `<!doctype html><button id=go>Sign in</button><script>
document.getElementById('go').addEventListener('click', async () => {
  const w = window.open('', '_blank');          // opened during the press
  await fetch('/begin', {method: 'POST'});       // network wait
  w.location.href = 'http://127.0.0.1:' + location.port + '/eve';  // navigated after it
  window.popupOpened = w !== null;
});
window.addEventListener('focus', () => fetch('/whoami'));
</script>`;

const server = createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  switch (url.pathname) {
    case '/app': hit('app', req); res.writeHead(200, { 'content-type': 'text/html' }); return res.end(appPage);
    case '/begin': hit('begin', req); res.writeHead(200); return res.end('{}');
    case '/eve': // stands in for EVE's login: a cross-site redirect back
      hit('eve', req);
      res.writeHead(302, { location: `http://localhost:${port}/callback` });
      return res.end();
    case '/callback':
      hit('callback', req);
      res.writeHead(200, {
        'content-type': 'text/html',
        'set-cookie': '__Host-kaname-session=SENTINEL-A1; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=300',
      });
      return res.end('<!doctype html><script>fetch("/after-callback")</script>');
    case '/after-callback': hit('after-callback', req); res.writeHead(200); return res.end('{}');
    case '/whoami': hit('whoami', req); res.writeHead(200); return res.end('{}');
    default: res.writeHead(404); return res.end();
  }
});
await new Promise((r) => server.listen(0, '::', r));
const port = server.address().port;

const profile = mkdtempSync(join(tmpdir(), 'a1-profile-'));
const chrome = spawn(chromePath, ['--headless', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const wsUrl = await new Promise((resolve) => {
  let buf = '';
  chrome.stderr.on('data', (d) => { buf += d; const m = buf.match(/DevTools listening on (ws:\S+)/); if (m) resolve(m[1]); });
});

const ws = new WebSocket(wsUrl);
await new Promise((r) => ws.addEventListener('open', r));
let id = 0; const pending = new Map(); const events = [];
ws.addEventListener('message', (e) => {
  const m = JSON.parse(e.data);
  if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); } else events.push(m);
});
const send = (method, params = {}, sessionId) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params, sessionId })); });

const { result: { targetId } } = await send('Target.createTarget', { url: 'about:blank' });
const { result: { sessionId } } = await send('Target.attachToTarget', { targetId, flatten: true });
await send('Page.enable', {}, sessionId);
const appLoaded = waitFor('app');
await send('Page.navigate', { url: `http://localhost:${port}/app` }, sessionId);
await appLoaded;
const box = await send('Runtime.evaluate', { expression: 'JSON.stringify(document.getElementById("go").getBoundingClientRect())', returnByValue: true }, sessionId);
// The page may not have run its script yet when /app is served; wait for the button.
const rect = JSON.parse(box.result.result.value);
const x = rect.x + rect.width / 2, y = rect.y + rect.height / 2;
const afterCallback = waitFor('after-callback');
await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 }, sessionId);
await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 }, sessionId);
await afterCallback;
const popup = await send('Runtime.evaluate', { expression: 'window.popupOpened === true', returnByValue: true }, sessionId);
const whoami = waitFor('whoami');
await send('Runtime.evaluate', { expression: 'fetch("/whoami")' }, sessionId);
await whoami;
const cookieRead = await send('Runtime.evaluate', { expression: 'document.cookie', returnByValue: true }, sessionId);

ws.close(); chrome.kill();
await new Promise((r) => chrome.once('exit', r));
server.close();
rmSync(profile, { recursive: true, force: true });

console.log(JSON.stringify({ chrome: wsUrl.replace(/ws:\/\/[^/]+/, 'ws://<devtools>'), popupOpened: popup.result.result.value, documentCookie: cookieRead.result.result.value, requests: log.map(({ host, ...r }) => ({ ...r, host: host.replace(String(port), '<port>') })) }, null, 2));
```
