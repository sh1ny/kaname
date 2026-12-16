// The browser check (design "Tests", browser row; assumption A1).
//
// Drives headless Chrome over the DevTools protocol with Node's built-in
// WebSocket, no npm dependencies. The built web app (`app/build/web`) is
// served by the shipped `deploy/Caddyfile` at `http://localhost`, in the
// pinned Caddy image from `deploy/compose.yaml`, on the host network with the
// Caddyfile's `server` upstream pointed at this machine (`--add-host`). The
// server runs in the Dart harness (`harness.dart`, port 8080) with a CCP
// stand-in on `http://127.0.0.1`, a different site from `http://localhost`,
// so the callback is a real cross-site navigation.
//
// Usage, from the repository root:
//   KANAME_CHROME=<chrome binary> node server/kaname_server/test/browser/sign_in_browser_test.mjs
//   node server/kaname_server/test/browser/sign_in_browser_test.mjs <chrome binary>
//
// Needs: the web app built (`mise run build:web`), the development Redis up
// (`mise run server:setup`, then `docker compose up --detach --wait` in
// server/kaname_server), Docker, free ports 80 and 8080.
//
// Nothing here sleeps. Every wait is for an event: a harness event (an
// authorization page reached, a request served), a DevTools event (a target
// attached, a frame navigated, a load fired) or a DOM change. One generous
// hang guard stops a hung run and says what it was waiting for. The closing
// page's two-second timer is a real browser timer, except in the scenarios
// that need an order it cannot give: there a script installed in the tab holds
// it and the test fires it once the order is set.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const root = resolve(import.meta.dirname, '../../../..');
const serverDir = join(root, 'server/kaname_server');
const chromePath = process.argv[2] ?? process.env.KANAME_CHROME;
if (!chromePath) {
  console.error('Give the Chrome binary as the first argument or KANAME_CHROME.');
  process.exit(2);
}

const origin = 'http://localhost';
const hangGuardMs = 10 * 60 * 1000;

// What the page says is read from the app's own strings, never retyped here.
const arb = JSON.parse(readFileSync(join(root, 'app/lib/l10n/app_en.arb'), 'utf8'));
const words = (key, name) => arb[key].replace('{name}', name);

// ---------------------------------------------------------------------------
// Event logs: every wait scans what already happened, then waits for more.

const pending = new Set();

class Log {
  items = [];
  #waiters = [];
  push(item) {
    this.items.push(item);
    for (const wake of this.#waiters.splice(0)) wake();
  }
  get length() {
    return this.items.length;
  }
  async wait(what, predicate, from = 0) {
    const entry = { what };
    pending.add(entry);
    if (process.env.KANAME_BROWSER_TRACE) console.error(`wait: ${what}`);
    try {
      for (let i = from; ; ) {
        for (; i < this.items.length; i++) {
          if (predicate(this.items[i])) return { item: this.items[i], index: i };
        }
        await new Promise((wake) => this.#waiters.push(wake));
      }
    } finally {
      pending.delete(entry);
    }
  }
}

// ---------------------------------------------------------------------------
// Processes.

const children = new Set();
const groups = new Set();
const profiles = new Map();
const chromeStops = new WeakMap();
let cleanupFailed = false;
let caddyName = null;

function spawnTracked(command, args, options) {
  const child = spawn(command, args, options);
  if (child.pid) {
    children.add(child);
    if (options.detached && process.platform !== 'win32') groups.add(child);
    child.once('exit', () => children.delete(child));
  }
  return child;
}

const exited = (child) =>
  !child.pid || child.exitCode !== null || child.signalCode !== null
    ? Promise.resolve()
    : new Promise((done) => child.once('exit', done));

/**
 * Signals the whole process group of [child], when it leads one.
 *
 * Chrome runs its helper processes in the browser's process group, so a
 * signal to the group reaches them too.
 */
function signalGroup(child, signal) {
  try {
    process.kill(-child.pid, signal);
  } catch (error) {
    if (error.code !== 'ESRCH') throw error;
  }
}

/** Whether any process of [child]'s group is still running. */
function groupAlive(child) {
  try {
    process.kill(-child.pid, 0);
    return true;
  } catch (error) {
    if (error.code !== 'ESRCH') throw error;
    return false;
  }
}

/**
 * Waits until no process of [child]'s group is left, for at most [seconds].
 *
 * Returns whether the group is empty.
 */
async function waitForEmptyGroup(child, seconds) {
  for (let attempt = 0; attempt < seconds * 10; attempt++) {
    if (!groupAlive(child)) return true;
    await new Promise((done) => setTimeout(done, 100));
  }
  return !groupAlive(child);
}

/**
 * Stops Chrome and waits until its helper processes are gone.
 *
 * Chrome spawns helpers that keep writing to the profile directory after
 * the browser process itself has exited, and deleting the profile while one
 * of them is still alive fails with ENOTEMPTY. A returned kill does not mean
 * the children are gone, so the group is waited for.
 */
async function stopChrome(child) {
  if (!groups.has(child)) {
    if (children.has(child)) child.kill('SIGKILL');
    await exited(child);
    return;
  }

  for (const signal of ['SIGTERM', 'SIGKILL']) {
    signalGroup(child, signal);
    if (await waitForEmptyGroup(child, 10)) {
      groups.delete(child);
      await exited(child);
      return;
    }
  }

  throw new Error(`Chrome process group ${child.pid} is not empty after SIGKILL`);
}

function reportCleanupError(error) {
  cleanupFailed = true;
  console.error(error);
}

// Share the stop with final cleanup if a signal arrives during browser.close().
function removeChrome(child) {
  if (!chromeStops.has(child)) {
    chromeStops.set(child, (async () => {
      const profile = profiles.get(child);
      try {
        await stopChrome(child);
        rmSync(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 });
        profiles.delete(child);
      } catch (error) {
        reportCleanupError(new Error(`Could not clean up Chrome profile ${profile}`, { cause: error }));
      }
    })());
  }
  return chromeStops.get(child);
}

/** Resolves with the first match of [pattern] in the child's [stream]. */
function outputMatch(child, stream, pattern, what) {
  return new Promise((resolveMatch, reject) => {
    let buffer = '';
    child[stream].setEncoding('utf8');
    child[stream].on('data', (chunk) => {
      buffer += chunk;
      const match = buffer.match(pattern);
      if (match) resolveMatch(match);
    });
    child.once('error', reject);
    child.once('exit', (code) =>
      reject(new Error(`${what}: the process exited (${code}) before it was ready:\n${buffer}`)),
    );
  });
}

// ---------------------------------------------------------------------------
// The harness: the server in process and the CCP stand-in.

const harness = {
  log: new Log(),
  async start() {
    this.child = spawnTracked('dart', ['run', 'test/browser/harness.dart'], {
      cwd: serverDir,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    this.child.stderr.on('data', (chunk) => process.stderr.write(`[harness] ${chunk}`));
    const [, ports] = await outputMatch(this.child, 'stdout', /(\{"ready":.*\})\n/, 'harness');
    const { standin, control } = JSON.parse(ports).ready;
    this.standin = standin;
    this.control = `http://127.0.0.1:${control}`;
    this.pump();
  },
  /** Long-polls the harness for its events; each answer is a new event. */
  async pump() {
    for (let next = 0; ; ) {
      let answer;
      try {
        answer = await (await fetch(`${this.control}/events?after=${next}`)).json();
      } catch {
        return; // The harness is gone.
      }
      next = answer.next;
      for (const event of answer.events) {
        if (process.env.KANAME_BROWSER_TRACE) console.error(`harness: ${JSON.stringify(event)}`);
        this.log.push(event);
      }
    }
  },
  async release(state, character) {
    const reply = await fetch(`${this.control}/release`, {
      method: 'POST',
      body: JSON.stringify({ state, character }),
    });
    assert.equal(reply.status, 200, 'the harness released the authorization page');
  },
  async advanceReportClock() {
    const reply = await fetch(`${this.control}/advance-report-clock`, { method: 'POST' });
    assert.equal(reply.status, 200, 'the report clock advanced after the browser read');
  },
  async stop() {
    if (!this.child) return;
    try {
      await fetch(`${this.control}/quit`, { method: 'POST' });
    } catch {
      this.child.kill('SIGTERM');
    }
    await exited(this.child);
  },
};

// ---------------------------------------------------------------------------
// Caddy: the shipped Caddyfile, the pinned image, the built web app.

const caddy = {
  async start() {
    const compose = readFileSync(join(root, 'deploy/compose.yaml'), 'utf8');
    const image = compose.match(/^\s*image:\s*(caddy:\S+)/m)?.[1];
    assert.ok(image, 'deploy/compose.yaml names the Caddy image');
    caddyName = `kaname-browser-check-${process.pid}`;
    // Host network: Caddy listens on :80 as the Caddyfile says and reaches the
    // in-process server, which the Caddyfile calls `server`, on 127.0.0.1:8080.
    this.child = spawnTracked(
      'docker',
      [
        'run', '--rm', '--name', caddyName,
        '--network', 'host',
        '--add-host', 'server:127.0.0.1',
        '--volume', `${join(root, 'deploy/Caddyfile')}:/etc/caddy/Caddyfile:ro`,
        '--volume', `${join(root, 'app/build/web')}:/srv:ro`,
        image,
      ],
      { stdio: ['ignore', 'pipe', 'pipe'] },
    );
    this.log = '';
    for (const stream of [this.child.stderr, this.child.stdout]) {
      stream.on('data', chunk => { this.log += chunk; });
    }
    this.drained = new Promise(done => this.child.once('close', done));
    await outputMatch(this.child, 'stderr', /serving initial configuration/, 'caddy');
  },
  async stop() {
    if (!this.child?.pid) return;
    await new Promise((done, reject) => {
      const stop = spawn('docker', ['stop', '--time', '2', caddyName], { stdio: 'ignore' });
      stop.once('error', reject);
      stop.once('exit', done);
    });
    await exited(this.child);
    // Docker may have exited before both log pipes close.
    await this.drained;
  },
};

// ---------------------------------------------------------------------------
// One Chrome, driven over the DevTools protocol.

/**
 * Starts Chrome with a fresh profile. [hold] decides, for the tabs it opens
 * from here on, whether the closing page's two-second timer waits for the test.
 */
async function launchBrowser(size = '1000,800') {
  const profile = mkdtempSync(join(tmpdir(), 'kaname-browser-check-'));
  const child = spawnTracked(
    chromePath,
    [
      '--headless', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
      '--no-first-run', '--no-default-browser-check', '--disable-gpu',
      '--enable-unsafe-swiftshader', '--use-angle=swiftshader',
      `--window-size=${size}`, 'about:blank',
    ],
    // Its own process group, so the helpers can be signalled and waited for
    // when Chrome is stopped.
    { stdio: ['ignore', 'ignore', 'pipe'], detached: process.platform !== 'win32' },
  );
  profiles.set(child, profile);
  const [, wsUrl] = await outputMatch(child, 'stderr', /DevTools listening on (ws:\S+)/, 'chrome');
  const ws = new WebSocket(wsUrl);
  await new Promise((open, fail) => {
    ws.addEventListener('open', open);
    ws.addEventListener('error', () => fail(new Error('DevTools WebSocket failed')));
  });

  const log = new Log();
  const replies = new Map();
  let nextId = 0;
  const send = (method, params = {}, sessionId) =>
    new Promise((done, fail) => {
      const id = ++nextId;
      replies.set(id, { done, fail, method });
      ws.send(JSON.stringify({ id, method, params, sessionId }));
    });
  const browser = { hold: false, tabs: new Map(), log, send, profile, child };

  ws.addEventListener('message', (message) => {
    const data = JSON.parse(message.data);
    if (data.id !== undefined) {
      const reply = replies.get(data.id);
      replies.delete(data.id);
      if (data.error) reply.fail(new Error(`${reply.method}: ${data.error.message}`));
      else reply.done(data.result);
      return;
    }
    log.push(data);
    if (process.env.KANAME_BROWSER_TRACE && /^(Target|Runtime.exception|Log.entry|Page.frameNav)/.test(data.method)) {
      console.error(`cdp: ${data.method} ${JSON.stringify(data.params).slice(0, 300)}`);
    }
    handle(data).catch((error) => log.push({ method: 'harness.error', error }));
  });

  // The hold script, installed before any page script runs. Only the closing
  // page is touched. `__seen` resolves with the answer the starting tab gives;
  // with [hold], the closing page's two-second timer is kept in `__fire`.
  const shim = (hold) => `(() => {
    if (location.pathname !== '/auth/esi/callback') return;
    window.__seen = new Promise((resolveSeen) => {
      try {
        const channel = new BroadcastChannel('kaname-sign-in');
        channel.addEventListener('message', (event) => {
          if (event.data && event.data.type === 'kaname-sign-in-seen') resolveSeen(event.data);
        });
      } catch (error) {}
    });
    if (${hold}) {
      const real = window.setTimeout;
      window.setTimeout = function (fn, delay) {
        if (delay === 2000) { window.__fire = fn; return 0; }
        return real.apply(this, arguments);
      };
    }
  })();`;

  async function handle(event) {
    if (event.method === 'Target.attachedToTarget') {
      const { sessionId, targetInfo, waitingForDebugger } = event.params;
      if (targetInfo.type !== 'page') {
        if (waitingForDebugger) await send('Runtime.runIfWaitingForDebugger', {}, sessionId);
        return;
      }
      const tab = { targetId: targetInfo.targetId, sessionId, opener: targetInfo.openerId ?? null };
      browser.tabs.set(tab.targetId, tab);
      tab.ready = (async () => {
        await send('Page.enable', {}, sessionId);
        await send('Network.enable', {}, sessionId);
        if (browser.noWasmGC) {
          // Simulate a browser that can't validate the loader's first Wasm probe.
          await send('Page.addScriptToEvaluateOnNewDocument', {
            source: `{
              const validate = WebAssembly.validate;
              WebAssembly.validate = () => {
                WebAssembly.validate = validate;
                return false;
              };
            }`,
          }, sessionId);
        }
        await send('Fetch.enable', { patterns: [
          { urlPattern: 'https://login.eveonline.com/*' },
          { urlPattern: 'https://images.evetech.net/*' },
        ] }, sessionId);
        await send('Page.addScriptToEvaluateOnNewDocument', { source: shim(browser.hold) }, sessionId);
        if (waitingForDebugger) await send('Runtime.runIfWaitingForDebugger', {}, sessionId);
      })();
      await tab.ready;
      log.push({ method: 'harness.tabReady', targetId: tab.targetId });
    } else if (event.method === 'Fetch.requestPaused') {
      const { requestId, request } = event.params;
      const url = new URL(request.url);
      // The server's authorization address is CCP's own. The stand-in takes
      // its place, on a different site from the app.
      if (url.hostname === 'images.evetech.net') {
        if (browser.blockPictures) {
          await send('Fetch.failRequest', { requestId, errorReason: 'ConnectionRefused' }, event.sessionId);
        } else {
          // One opaque pixel, served without making a real image request in CI.
          await send('Fetch.fulfillRequest', {
            requestId, responseCode: 200,
            responseHeaders: [
              { name: 'Content-Type', value: 'image/png' },
              { name: 'Access-Control-Allow-Origin', value: '*' },
            ],
            body: 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
          }, event.sessionId);
        }
        log.push({ method: 'harness.picture', sessionId: event.sessionId, request });
      } else if (url.pathname === '/authorize') {
        await send(
          'Fetch.fulfillRequest',
          {
            requestId,
            responseCode: 302,
            responseHeaders: [
              { name: 'Location', value: `http://127.0.0.1:${harness.standin}/authorize${url.search}` },
            ],
          },
          event.sessionId,
        );
      } else {
        await send('Fetch.failRequest', { requestId, errorReason: 'ConnectionRefused' }, event.sessionId);
      }
    }
  }

  await send('Target.setAutoAttach', { autoAttach: true, waitForDebuggerOnStart: true, flatten: true });

  const tabFor = (tab) => makeTab(browser, tab);

  /** Opens a tab on [url] and waits until the page has committed. */
  browser.open = async (url) => {
    const from = log.length;
    const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
    await log.wait(`tab ${targetId} ready`, (e) => e.method === 'harness.tabReady' && e.targetId === targetId, from);
    const tab = tabFor(browser.tabs.get(targetId));
    await tab.navigate(url);
    return tab;
  };

  /** The tab a press opened: the next page target to attach. */
  browser.nextTab = async (from, openerTab) => {
    const { item } = await log.wait(
      'a tab opened by the press',
      (e) => e.method === 'harness.tabReady' && browser.tabs.get(e.targetId)?.opener === openerTab.targetId,
      from,
    );
    return tabFor(browser.tabs.get(item.targetId));
  };

  browser.close = async () => {
    try {
      ws.close();
    } catch {}
    await removeChrome(child);
  };
  return browser;
}

function makeTab(browser, tab) {
  const { send, log } = browser;
  const { sessionId, targetId } = tab;
  const self = {
    targetId,
    sessionId,
    async viewport(width, height) {
      await send('Emulation.setDeviceMetricsOverride', {
        width, height, deviceScaleFactor: 1, mobile: false,
      }, sessionId);
      assert.deepEqual(await self.eval('[innerWidth, innerHeight]'), [width, height]);
    },
    async scheme(value) {
      await send('Emulation.setEmulatedMedia', {
        features: [{ name: 'prefers-color-scheme', value }],
      }, sessionId);
    },
    async capture(path) {
      await self.eval('new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)))');
      const { data } = await send('Page.captureScreenshot', { format: 'png' }, sessionId);
      writeFileSync(path, Buffer.from(data, 'base64'));
    },
    async key(key, windowsVirtualKeyCode) {
      for (const type of ['keyDown', 'keyUp']) {
        await send('Input.dispatchKeyEvent', {
          type, key, code: key, windowsVirtualKeyCode,
        }, sessionId);
      }
    },
    async gone(text) {
      await self.eval(`new Promise((done) => {
        const check = () => {
          const present = [...document.querySelectorAll('flt-semantics')].some((node) =>
            (node.getAttribute('aria-label') || node.textContent || '') === ${JSON.stringify(text)});
          if (!present) {
            observer.disconnect();
            done(true);
          }
        };
        const observer = new MutationObserver(check);
        observer.observe(document, { subtree: true, childList: true, attributes: true });
        check();
      })`);
    },
    /** Index into the browser's event log, to start a wait from. */
    mark: () => log.length,
    async navigate(url) {
      const from = log.length;
      await send('Page.navigate', { url }, sessionId);
      return self.mainFrame(url.split('#')[0], from);
    },
    /** Waits for a main-frame navigation whose address starts with [prefix]. */
    async mainFrame(prefix, from) {
      const { item, index } = await log.wait(
        `${targetId} navigates to ${prefix}`,
        (e) =>
          e.method === 'Page.frameNavigated' &&
          e.sessionId === sessionId &&
          !e.params.frame.parentId &&
          e.params.frame.url.startsWith(prefix),
        from,
      );
      const { url, urlFragment = '' } = item.params.frame;
      return { url: url + urlFragment, index };
    },
    /** Waits for the next main-frame navigation after [from], whatever its address. */
    async nextMainFrame(from) {
      const { item, index } = await log.wait(
        `${targetId} navigates again`,
        (e) =>
          e.method === 'Page.frameNavigated' && e.sessionId === sessionId && !e.params.frame.parentId,
        from,
      );
      const { url, urlFragment = '' } = item.params.frame;
      return { url: url + urlFragment, index };
    },
    /** Waits until the current document has loaded, so its scripts have run. */
    async loaded() {
      await self.eval(`new Promise((done) =>
        document.readyState === 'complete' ? done(true) : addEventListener('load', () => done(true)))`);
    },
    async eval(expression) {
      if (process.env.KANAME_BROWSER_TRACE) console.error(`eval ${targetId.slice(0, 4)}: ${expression.replace(/\s+/g, ' ').slice(0, 120)}`);
      const reply = await send(
        'Runtime.evaluate',
        { expression, awaitPromise: true, returnByValue: true },
        sessionId,
      );
      if (reply.exceptionDetails) throw new Error(`evaluate failed: ${JSON.stringify(reply.exceptionDetails)}`);
      return reply.result.value;
    },
    /** Waits until the semantics tree has a requested label; returns its text and box. */
    async label(text) {
      const labels = JSON.stringify(Array.isArray(text) ? text : [text]);
      // A hung label wait names its text, and the hang guard prints what the
      // tab's semantics tree held instead.
      const entry = {
        what: `${targetId.slice(0, 4)} shows one of ${labels}`,
        shown: () =>
          self.eval(`JSON.stringify([...document.querySelectorAll('flt-semantics')]
            .map((n) => n.getAttribute('aria-label') || n.textContent || '')
            .filter((t) => t.trim()))`),
      };
      pending.add(entry);
      try {
        return await self.findLabel(labels);
      } finally {
        pending.delete(entry);
      }
    },
    async findLabel(labels) {
      const box = await self.eval(`new Promise((done) => {
        const find = () => {
          const placeholder = document.querySelector('flt-semantics-placeholder');
          if (placeholder) placeholder.click();
          // The most specific node: ancestors repeat their children's text.
          const area = (node) => { const r = node.getBoundingClientRect(); return r.width * r.height; };
          // A button label may also start a shorter explanatory paragraph.
          const text = (node) => node.getAttribute('aria-label') || node.textContent || '';
          const labels = ${labels};
          const matches = [...document.querySelectorAll('flt-semantics')]
            .filter((node) => area(node) > 0 && labels.some((label) => text(node).includes(label)))
            .sort((a, b) => area(a) - area(b));
          const node = matches.find((node) => labels.includes(text(node))) ?? matches[0];
          return node && [node, labels.find((label) => text(node).includes(label))];
        };
        const check = () => {
          const match = find();
          if (!match) return;
          const [node, text] = match;
          const r = node.getBoundingClientRect();
          observer.disconnect();
          done({ text, x: r.x + r.width / 2, y: r.y + r.height / 2 });
        };
        const observer = new MutationObserver(check);
        observer.observe(document, { subtree: true, childList: true, attributes: true, characterData: true });
        check();
      })`);
      return box;
    },
    /**
     * Waits for the starting tab's answer on this closing page's channel, as
     * the shim records it in `__seen`; a hung wait names this tab.
     */
    async answered() {
      const entry = { what: `${targetId.slice(0, 4)} hears the starting tab's answer` };
      pending.add(entry);
      try {
        return await self.eval('window.__seen');
      } finally {
        pending.delete(entry);
      }
    },
    /** Whether the semantics tree has a node for [text] right now. */
    has: (text) =>
      self.eval(`[...document.querySelectorAll('flt-semantics')].some((node) =>
        (node.getAttribute('aria-label') || node.textContent || '').includes(${JSON.stringify(text)}))`),
    /** A real press on the control named [text]: the window the press opens is allowed. */
    async press(text) {
      // The drawer can already expose its labels while sliding in. Wait for
      // an on-screen target that stays put across a frame before pressing it.
      let previous = await self.label(text);
      let x, y;
      for (;;) {
        const [width, height] = await self.eval(`new Promise((done) =>
          requestAnimationFrame(() => done([innerWidth, innerHeight])))`);
        ({ x, y } = await self.label(text));
        if (x > 0 && x < width && y > 0 && y < height && x === previous.x && y === previous.y) break;
        previous = { x, y };
      }
      if (process.env.KANAME_BROWSER_TRACE) {
        console.error('press at', x, y, await self.eval(`JSON.stringify([...document.querySelectorAll('flt-semantics')].map((n) => [n.getAttribute('role'), n.getAttribute('aria-label'), n.textContent, JSON.stringify(n.getBoundingClientRect())]).concat([[document.elementFromPoint(${x}, ${y})?.tagName]]))`));
      }
      await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y }, sessionId);
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 }, sessionId);
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 }, sessionId);
    },
    async location() {
      return self.eval('location.href');
    },
    async back() {
      const { currentIndex, entries } = await send('Page.getNavigationHistory', {}, sessionId);
      assert.ok(currentIndex > 0, 'there is a previous history entry');
      await send('Page.navigateToHistoryEntry', { entryId: entries[currentIndex - 1].id }, sessionId);
    },
    /**
     * Brings the tab to the front, as a pilot switching back to it would.
     * Chrome draws no frame for a hidden tab, so a Flutter page shows its new
     * state only once it is in front; its code runs either way.
     */
    async front() {
      await send('Page.bringToFront', {}, sessionId);
    },
    async close() {
      await send('Target.closeTarget', { targetId });
    },
  };
  return self;
}

// ---------------------------------------------------------------------------
// Scenario steps shared by the scenarios.

const accountSettings = '/settings/account';

/** Opens [path] signed out, presses the sign-in button and returns the starting tab, the EVE tab and the attempt's state. */
async function pressSignIn(browser, path) {
  const starter = await browser.open(`${origin}${path}`);
  const marks = { browser: browser.log.length, harness: harness.log.length };
  await starter.press(arb.gateSignInButton);
  const eve = await browser.nextTab(marks.browser, starter);
  const { item } = await harness.log.wait(
    'the stand-in reaches the authorization page',
    (e) => e.type === 'authorize',
    marks.harness,
  );
  return { starter, eve, state: item.state };
}

/** Releases the stand-in for [state] as [character]; returns the callback request. */
async function finishAtStandIn(state, character, from) {
  await harness.release(state, character);
  const { item } = await harness.log.wait(
    'the cross-site callback is served',
    (e) => e.type === 'request' && e.path === '/auth/esi/callback' && e.method === 'GET',
    from,
  );
  return item;
}

const outcomeOf = (tab) =>
  tab.eval(`JSON.parse(document.getElementById('kaname-data').textContent).outcome`);

// ---------------------------------------------------------------------------
// The scenarios.

const scenarios = [];
const scenario = (name, body) => scenarios.push({ name, body });

scenario('Native browser fallback and code selection', async () => {
  const browser = await launchBrowser();
  try {
    for (const delivery of ['phone', 'code']) {
      const begin = await fetch(`${origin}/auth/esi/begin`, {
        method: 'POST', headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ native: true, nativeReturn: 1, delivery, proofDigest: 'a'.repeat(64) }),
      });
      assert.equal(begin.status, 200);
      const started = await begin.json();
      assert.equal(started.delivery, delivery);
      const state = new URL(started.authorizationUrl).searchParams.get('state');
      const url = `${origin}/auth/esi/callback?state=${state}&code=code-410`;
      const tab = await browser.open('about:blank');
      await tab.viewport(390, 740);
      // The test browser must never open the installed application.
      await browser.send('Network.setBlockedURLs', { urls: ['io.github.sh1ny.kaname:*'] }, tab.sessionId);
      await tab.navigate(url);
      await tab.loaded();
      for (const scheme of ['dark', 'light']) {
        await tab.scheme(scheme);
        assert.equal(await tab.eval('document.title'), 'Kaname sign-in');
        assert.equal(await tab.eval('document.querySelectorAll("script").length'), 0);
        if (delivery === 'phone') {
          assert.deepEqual(await tab.eval(`(() => {
            const a = document.querySelector('a');
            return [a.innerText, a.clientHeight >= 44, a.offsetWidth === a.parentElement.clientWidth,
                    document.querySelector('meta[http-equiv]').content === '0;url=' + a.href];
          })()`), ['Open Kaname', true, true, true]);
        } else {
          // A second click on an existing selection clears it. Start each
          // scheme with no selection, as on first arrival.
          await tab.eval('getSelection().removeAllRanges()');
          const {x, y} = await tab.eval('document.querySelector("code").getBoundingClientRect().toJSON()');
          for (const type of ['mousePressed', 'mouseReleased']) {
            await browser.send('Input.dispatchMouseEvent', {
              type, x: x + 17, y: y + 20, button: 'left', clickCount: 1,
            }, tab.sessionId);
          }
          assert.match(await tab.eval('getSelection().toString()'), /^[A-Za-z0-9_-]{22}$/);
        }
      }
      const requests = browser.log.items.filter((e) => e.method === 'Network.requestWillBeSent' &&
        e.sessionId === tab.sessionId && /^https?:/.test(e.params.request.url));
      assert.deepEqual(requests.map(e => e.params.request.url).filter(u => u !== `${origin}/favicon.ico`), [url]);
    }
  } finally { await browser.close(); }
});

scenario('Browser that gets the fallback', async () => {
  const browser = await launchBrowser();
  browser.noWasmGC = true;
  try {
    const tab = await browser.open(`${origin}/`);
    await tab.label(arb.gateSignInButton);
    const requests = browser.log.items
      .filter((e) => e.method === 'Network.requestWillBeSent' && e.sessionId === tab.sessionId)
      .map((e) => new URL(e.params.request.url))
      .filter((url) => url.protocol === 'http:' || url.protocol === 'https:');
    assert(requests.every((url) => url.origin === origin), 'app files load from the install');
    assert(requests.some((url) => url.pathname === '/main.dart.js'));
    assert(requests.some((url) => url.pathname.endsWith('/canvaskit.wasm')));
    assert(!requests.some((url) => url.pathname === '/main.dart.wasm'));
  } finally {
    await browser.close();
  }
});

for (const noWasmGC of [false, true]) {
  scenario(`Optional pictures do not supply app assets (${noWasmGC ? 'CanvasKit' : 'skwasm'})`, async () => {
    const browser = await launchBrowser('1200,1100');
    browser.noWasmGC = noWasmGC;
    browser.hold = true;
    try {
      const from = harness.log.length;
      const { starter, eve, state } = await pressSignIn(browser, accountSettings);
      await finishAtStandIn(state, 410, from);
      await eve.answered();
      await starter.front();
      for (const blocked of [false, true]) {
        browser.blockPictures = blocked;
        const tab = blocked ? await browser.open(`${origin}${accountSettings}`) : starter;
        await tab.label(arb.accountMain);
        await tab.label(words('accountMoreFor', 'Pilot 410'));
        await browser.log.wait('intercepted public portrait', (e) => e.method === 'harness.picture' && e.sessionId === tab.sessionId);
        // Initials are decorative (excluded from the accessibility tree).
        // Observe the card after the intercepted request instead of adding
        // redundant semantics solely for the test.
        if (blocked) {
          await tab.press(words('accountMoreFor', 'Pilot 410'));
          await tab.label(arb.characterNever);
          assert.equal(await tab.has(arb.accountFailed), false);
        }
        const urls = [];
        for (const e of browser.log.items) {
          if (e.sessionId !== tab.sessionId || e.method !== 'Network.requestWillBeSent') continue;
          const { request } = e.params;
          const url = new URL(request.url);
          if (!['http:', 'https:'].includes(url.protocol)) continue;
          if (url.origin === origin) {
            urls.push(url.pathname);
          } else {
            assert.equal(url.origin, 'https://images.evetech.net');
            assert.match(url.pathname, /^\/(characters\/\d+\/portrait|(corporations|alliances)\/\d+\/logo)$/);
            for (const header of Object.keys(request.headers)) {
              assert.doesNotMatch(header, /^(authorization|cookie|x-kaname-.*)$/i);
            }
          }
        }
        assert(urls.some((path) => noWasmGC ? path.endsWith('/canvaskit.wasm') : /\/skwasm[^/]*\.wasm$/.test(path)));
        assert(urls.includes(noWasmGC ? '/main.dart.js' : '/main.dart.wasm'));
      }
    } finally { await browser.close(); }
  });
}

scenario('sign-in on the press, cookie, starting tab, generated RPC, add-character and Skills', async () => {
  // Keep the roster on screen without changing layout under the next press.
  const browser = await launchBrowser('1280,1650');
  browser.hold = true; // the answer is observed before the timer fires
  try {
    const from = harness.log.length;
    const { starter, eve, state } = await pressSignIn(browser, accountSettings);

    // The tab opened on the press, and it went to CCP's address, which the
    // test sent to the stand-in: the harness saw that attempt's state.
    assert.notEqual(eve.targetId, starter.targetId, 'the press opened another tab');

    const callbackFrom = eve.mark();
    const callback = await finishAtStandIn(state, 410, from);
    // The callback is cross-site and sets the Strict, HttpOnly, Secure cookie.
    assert.equal(callback.secFetchSite, 'cross-site');
    assert.equal(callback.status, 200);
    assert.match(callback.setCookie, /^__Host-kaname-session=[A-Za-z0-9_-]{43};/);
    for (const attribute of ['Secure', 'HttpOnly', 'SameSite=Strict', 'Path=/']) {
      assert.ok(callback.setCookie.includes(attribute), `the cookie has ${attribute}`);
    }
    await eve.mainFrame(`${origin}/auth/esi/callback`, callbackFrom);
    await eve.loaded();
    assert.equal(await outcomeOf(eve), 'signedIn');
    // Chrome kept it as the same kind of cookie.
    const { cookies } = await browser.send('Network.getCookies', { urls: [origin] }, starter.sessionId);
    const kept = cookies.find((c) => c.name === '__Host-kaname-session');
    assert.ok(kept, 'the browser stored the session cookie');
    assert.equal(kept.sameSite, 'Strict');
    assert.equal(kept.httpOnly, true);
    assert.equal(kept.secure, true);
    assert.equal(kept.path, '/');

    // The starting tab, still behind the EVE tab, answers it with no press
    // or focus; the EVE tab stays put. In front again, it shows the sign-in.
    const seen = await eve.answered();
    assert.equal(seen.type, 'kaname-sign-in-seen');
    await starter.front();
    await starter.label(words('gateSignedInAs', 'Pilot 410'));
    await eve.eval('window.__fire()');
    assert.ok((await eve.location()).startsWith(`${origin}/auth/esi/callback`), 'the answered EVE tab stays on the callback');

    // A generated RPC the starting tab makes carries the cookie and succeeds.
    const { item: rpc } = await harness.log.wait(
      'a generated RPC with the cookie succeeds',
      (e) => e.type === 'request' && e.path === '/memberRoster/ordered' && e.cookie && e.named && e.status === 200,
      from,
    );
    assert.equal(rpc.secFetchSite, 'same-origin');
    // A 200 is not a roster: the call can answer a typed denial or
    // unavailable. The starting tab must show the signed-in character as its
    // main, and neither failure text.
    await starter.label(arb.accountMain);
    await starter.label('Pilot 410');
    for (const failure of [arb.esiSignedOut, arb.esiRosterUnavailable, arb.esiRosterBusy]) {
      assert.equal(await starter.has(failure), false, `the roster shows no failure: ${failure}`);
    }
    assert.equal(await starter.has('Pilot 411'), false, 'the second character is not linked yet');

    // Add-character finishes on the callback; the starting tab hears it.
    const linkFrom = { browser: browser.log.length, harness: harness.log.length };
    await starter.press(words('menuLabel', 'Pilot 410'));
    await starter.label(arb.menuCharacters);
    await starter.label(arb.menuBrowser);
    await starter.press(arb.menuAddHint);
    await starter.press(arb.gateSignInButton);
    const linkTab = await browser.nextTab(linkFrom.browser, starter);
    const { item: linkAuth } = await harness.log.wait(
      'the add-character attempt reaches the stand-in',
      (e) => e.type === 'authorize',
      linkFrom.harness,
    );
    const linkMark = linkTab.mark();
    await finishAtStandIn(linkAuth.state, 411, linkFrom.harness);
    await linkTab.mainFrame(`${origin}/auth/esi/callback`, linkMark);
    await linkTab.loaded();
    assert.equal(await outcomeOf(linkTab), 'linked');
    // The starting tab answers from behind the link tab, then shows the result.
    assert.equal((await linkTab.answered()).type, 'kaname-sign-in-seen');
    await starter.front();
    await starter.label(words('accountAdded','Pilot 411'));
    // The roster refreshes by itself: with no press on the starting tab it
    // lists the character just linked. A stale roster waits here until the
    // test's own hang guard fails it.
    await starter.label('Pilot 411');
    assert.ok((await linkTab.location()).startsWith(`${origin}/auth/esi/callback`), 'add-character finishes on the callback');

    await starter.press(words('accountMoreFor', 'Pilot 411'));
    await starter.label(arb.characterNever);
    await starter.press(arb.characterAllow);
    await starter.label(words('characterApproval', 'Pilot 411'));
    const allowFrom = { browser: browser.log.length, harness: harness.log.length };
    await starter.press(arb.characterEve);
    const approval = await browser.nextTab(allowFrom.browser, starter);
    const { item: challenge } = await harness.log.wait(
      'the scoped attempt reaches the stand-in',
      (e) => e.type === 'authorize', allowFrom.harness,
    );
    assert.equal(challenge.skills, true);
    const approvalMark = approval.mark();
    await finishAtStandIn(challenge.state, 411, allowFrom.harness);
    await approval.mainFrame(`${origin}/auth/esi/callback`, approvalMark);
    await approval.loaded();
    assert.equal(await outcomeOf(approval), 'granted');
    assert.equal((await approval.answered()).type, 'kaname-sign-in-seen');
    await starter.front();
    await starter.label(arb.characterAllowed);
    assert.equal(await starter.has('1,200 skill points'), false);
    await starter.press(arb.characterRead);
    await starter.label('1,200 skill points');
    await starter.press(arb.characterRemove);
    await starter.label(words('characterRemoveTitle', 'Pilot 411'));
    await starter.press(arb.characterRemoveAction);
    await starter.label(arb.characterNever);
    assert.equal(await starter.has('1,200 skill points'), false);
    assert.equal(await starter.has(arb.characterReread), false);
  } finally {
    await browser.close();
  }
});

/**
 * The starting tab is closed before the callback, so nobody answers: the EVE
 * tab navigates after its own two seconds, to the stored return address, and
 * opens signed in as the session it was issued.
 */
async function closedStarter(path, landing, check, { character = 410, noAccess = false } = {}) {
  const browser = await launchBrowser();
  try {
    const from = harness.log.length;
    const { starter, eve, state } = await pressSignIn(browser, path);
    await starter.close();
    const mark = eve.mark();
    await finishAtStandIn(state, character, from);
    const callback = await eve.mainFrame(`${origin}/auth/esi/callback`, mark);
    const landed = await eve.nextMainFrame(callback.index + 1);
    assert.equal(landed.url, `${origin}${landing}`, 'the exact landing address');
    await eve.front();
    await eve.label(noAccess ? arb.gateNoAccessTitle : words('gateSignedInAs', `Pilot ${character}`));
    await check?.(eve);
  } finally {
    await browser.close();
  }
}

scenario('closed starter restores a Settings bookmark without an alias in history', () => {
  const legacy = '/settings?pane=one&x=%C3%A9#account';
  const canonical = `${origin}${accountSettings}?pane=one&x=%C3%A9`;
  return closedStarter(legacy, legacy, async (tab) => {
    await tab.label(arb.accountAdd);
    assert.equal(await tab.location(), canonical, 'sign-in normalizes the entire return address');
    await tab.navigate(`${origin}/settings/about`);
    await tab.label(arb.settingsLicenceHint);
    await tab.back();
    await tab.label(arb.accountAdd);
    assert.equal(await tab.location(), canonical, 'Back restores the canonical account link');
  });
});

scenario('closed starter restores the game-data heading and repeated query values', () => {
  const legacy = '/settings?pane=one&pane=two#game-data';
  return closedStarter(legacy, legacy, async (tab) => {
    await tab.label(arb.settingsDeviceGameData);
    assert.equal(await tab.location(), `${origin}/settings/server?pane=one&pane=two#game-data`);
  });
});

scenario('the old report bookmark opens the Admin report for its administrator', () => {
  const legacy = '/settings/static-data/report';
  return closedStarter(legacy, legacy, async (tab) => {
    const { text: outcome } = await tab.label(
      [arb.sdReportNoPrevious, arb.sdReportUnavailable, arb.adminAccessDenied,
        arb.adminAccessUnavailable, arb.notFoundTitle],
    );
    assert.equal(await tab.location(), `${origin}/admin/static-data/report`);
    assert.equal(outcome, arb.sdReportNoPrevious);
    await harness.advanceReportClock();
  });
});

scenario('the old report bookmark stays behind the gate for an account with no access', () => {
  // 411 joined the administrator's account above; 412 is a separate account.
  const legacy = '/settings/static-data/report';
  return closedStarter(legacy, legacy, async (tab) => {
    assert.equal(await tab.location(), `${origin}${legacy}`);
    assert.equal(await tab.has(arb.sdReportTitle), false);
  }, { character: 412, noAccess: true });
});

for (const [width, height] of [[1440, 900], [390, 844]]) {
  scenario(`signed-in legacy access retains query and fragment without a Back loop at ${width}px`, () => {
    const appearance = '/settings/appearance';
    const access = '/corp/access';
    const pages = [
      ['appearance', appearance, arb.settingsAppearance],
      ['install-health', '/admin/health', arb.installDatabase],
      ['static-data', '/admin/static-data', arb.sdInstallEmpty],
      ['change-report', '/admin/static-data/report', arb.sdReportNoPrevious],
      ['corp-access', access, arb.corpNew],
    ];
    return closedStarter(appearance, appearance, async (tab) => {
      await tab.viewport(width, height);
      await tab.label(arb.settingsAppearance);
      if (width === 390) {
        await tab.press(arb.settingsPagesOpen);
        await tab.label(arb.settingsPagesClose);
        await tab.key('Escape', 27);
        await tab.gone(arb.settingsPagesClose);
        // Enter can reopen the drawer only if Escape returned to its opener.
        await tab.key('Enter', 13);
        await tab.label(arb.settingsPagesClose);
        assert.equal(await tab.has(arb.pageAccessManagement), false);
        await tab.key('Escape', 27);
        await tab.gone(arb.settingsPagesClose);
      }
      const tail = '?via=old&via=bookmark#members';
      await tab.navigate(`${origin}/settings/access${tail}`);
      await tab.label(arb.corpNew);
      assert.equal(await tab.location(), `${origin}${access}${tail}`);
      await tab.back();
      await tab.label(arb.settingsAppearance);
      assert.equal(await tab.location(), `${origin}${appearance}`);
      const evidence = process.env.KANAME_BROWSER_EVIDENCE_DIR;
      for (const theme of evidence ? ['light', 'dark'] : ['light']) {
        await tab.scheme(theme);
        for (const [name, path, label] of pages) {
          if (await tab.location() !== `${origin}${path}`) {
            await tab.navigate(`${origin}${path}`);
          }
          const alternatives = name === 'change-report'
            ? [label, arb.sdReportUnavailable, arb.adminAccessUnavailable]
            : label;
          const matched = await tab.label(alternatives);
          assert.equal(matched.text, label, `${name} at ${width}px in ${theme}`);
          assert.equal(await tab.location(), `${origin}${path}`);
          if (name === 'change-report') await harness.advanceReportClock();
          if (evidence) {
            await tab.capture(join(evidence, `${name}-${width}-${theme}.png`));
          }
        }
      }
    });
  });
}

scenario('closed starter lands on / for a rejected return address', () =>
  // Over 1,024 bytes once JSON-encoded: the server stores `/` instead.
  closedStarter(`/settings?pad=${'a'.repeat(1100)}#account`, '/'));

scenario('an EVE tab that lands after another sign-in replaced the cookie says so', async () => {
  const browser = await launchBrowser();
  browser.hold = true;
  try {
    const from = harness.log.length;
    // Two starting tabs of one browser, each with an attempt of its own.
    const first = await pressSignIn(browser, '/');
    const second = await pressSignIn(browser, '/');
    assert.notEqual(first.state, second.state);

    // The first starter goes away, so nobody answers its EVE tab.
    await first.starter.close();
    const firstMark = first.eve.mark();
    await finishAtStandIn(first.state, 410, from);
    await first.eve.mainFrame(`${origin}/auth/esi/callback`, firstMark);
    await first.eve.loaded();
    assert.equal(await outcomeOf(first.eve), 'signedIn');

    // The second sign-in finishes and replaces the cookie; its starter answers.
    const secondMark = second.eve.mark();
    await harness.release(second.state, 410);
    await second.eve.mainFrame(`${origin}/auth/esi/callback`, secondMark);
    await second.eve.loaded();
    assert.equal((await second.eve.answered()).type, 'kaname-sign-in-seen');
    await second.starter.front();
    await second.starter.label(words('gateSignedInAs', 'Pilot 410'));

    // Now the first EVE tab's timer runs: nothing answered it, so it lands.
    const landMark = first.eve.mark();
    await first.eve.eval('window.__fire()');
    const landed = await first.eve.nextMainFrame(landMark);
    assert.equal(landed.url, `${origin}/`);
    await first.eve.front();
    await first.eve.label(arb.gateReplaced);
    assert.equal(
      await first.eve.has(words('gateSignedInAs', 'Pilot 410')),
      false,
      'the tab never says it signed in as the first session',
    );
  } finally {
    await browser.close();
  }
});

// ---------------------------------------------------------------------------
// Run.

// End with the real upstream unavailable. The proxy must not serialize a
// callback URL, proof, referring page or answer into an error response or log.
scenario('Unsafe content reaches the callback', async () => {
  const sentinel = 'synthetic-proxy-auth-sentinel';
  const callback = `${origin}/auth/esi/callback?state=${sentinel}&code=${sentinel}`;
  const headers = { Referer: `${origin}/?answer=${sentinel}`,
    Cookie: `__Host-kaname-session=${sentinel}`, Authorization: `Bearer ${sentinel}`,
    'X-Kaname-Session': sentinel };
  const malformed = await fetch(callback, { headers });
  assert.equal(malformed.status, 400);
  assert.ok(!(await malformed.text()).includes(sentinel));
  await harness.stop();
  harness.child = null;
  const failure = await fetch(callback, { headers });
  assert.equal(failure.status, 502);
  assert.ok(!(await failure.text()).includes(sentinel));
  assert.ok(!JSON.stringify([...failure.headers]).includes(sentinel));
  await caddy.stop();
  caddy.child = null;
  assert.ok(!caddy.log.includes(sentinel), 'proxy leaked private sign-in data');
  assert.equal(failure.headers.get('cache-control'), 'no-store');
  assert.equal(failure.headers.get('referrer-policy'), 'no-referrer');
  assert.equal(failure.headers.get('x-content-type-options'), 'nosniff');
});

let cleanupJob;
function cleanup() {
  return cleanupJob ??= (async () => {
    const results = await Promise.allSettled([
      harness.stop(),
      caddy.stop(),
      ...Array.from(profiles.keys(), removeChrome),
    ]);
    for (const result of results) {
      if (result.status === 'rejected') reportCleanupError(result.reason);
    }
    await Promise.allSettled(Array.from(children, async (child) => {
      // Chrome's group stop already ran, even if it could not confirm exit.
      if (profiles.has(child)) return;
      try {
        child.kill('SIGKILL');
        await exited(child);
      } catch (error) {
        reportCleanupError(error);
      }
    }));
  })();
}

const guard = setTimeout(async () => {
  console.error('hang guard: still waiting for:');
  for (const { what, shown } of pending) {
    console.error(`  - ${what}`);
    if (!shown) continue;
    const seen = await Promise.race([
      shown().catch((error) => `unreadable: ${error}`),
      new Promise((done) => setTimeout(() => done('no answer'), 5000)),
    ]);
    console.error(`    the tab shows: ${seen}`);
  }
  await cleanup();
  process.exit(1);
}, hangGuardMs);

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, async () => {
    console.error(`${signal}: still waiting for:`);
    for (const { what } of pending) console.error(`  - ${what}`);
    await cleanup();
    process.exit(130);
  });
}

let failed = 0;
try {
  await harness.start();
  await caddy.start();
  for (const { name, body } of scenarios) {
    try {
      await body();
      console.log(`ok - ${name}`);
    } catch (error) {
      failed++;
      console.log(`not ok - ${name}`);
      console.error(error);
    }
  }
} catch (error) {
  failed++;
  console.error(error);
} finally {
  clearTimeout(guard);
  await cleanup();
}
process.exit(failed === 0 && !cleanupFailed ? 0 : 1);
