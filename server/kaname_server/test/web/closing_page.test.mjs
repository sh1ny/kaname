// Tests the closing page's compiled-in script with a fake channel, a fake
// timer and a fake sessionStorage. Run with `node --test`. Nothing here waits
// on real time: the two-second wait is a timer the test fires itself.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const source = readFileSync(
  fileURLToPath(new URL('../../lib/src/esi/closing_page.dart', import.meta.url)),
  'utf8',
);
const match = /static const script = r'''\n([\s\S]*?)''';/.exec(source);
assert.ok(match, 'the script constant is in closing_page.dart');
const script = match[1];

/** Runs the script against fakes and returns what it did. */
function run(data, { channelMissing = false, storageThrows = false } = {}) {
  const posted = [];
  const timers = [];
  const storage = new Map();
  const replaced = [];
  const channels = [];
  class FakeChannel {
    constructor(name) {
      if (channelMissing) throw new Error('no BroadcastChannel');
      this.name = name;
      this.onmessage = null;
      channels.push(this);
    }
    postMessage(message) {
      posted.push(message);
    }
  }
  const document = {
    getElementById(id) {
      assert.equal(id, 'kaname-data');
      return { textContent: JSON.stringify(data) };
    },
  };
  const sessionStorage = {
    setItem(key, value) {
      if (storageThrows) throw new Error('blocked');
      storage.set(key, value);
    },
  };
  const location = { replace: (address) => replaced.push(address) };
  const setTimeout = (callback, delay) => timers.push({ callback, delay });
  new Function(
    'document',
    'BroadcastChannel',
    'setTimeout',
    'sessionStorage',
    'location',
    script,
  )(document, FakeChannel, setTimeout, sessionStorage, location);
  return {
    posted,
    timers,
    storage,
    replaced,
    channels,
    answer: (message) => channels[0].onmessage({ data: message }),
    fire: () => timers.forEach((timer) => timer.callback()),
  };
}

const signedIn = {
  notice: 'notice-1',
  outcome: 'signedIn',
  name: 'Pilot',
  returnTo: '/settings/access?tab=groups#members',
  sessionRef: 'a'.repeat(32),
};

test('the page broadcasts its notice and outcome and nothing else', () => {
  const page = run(signedIn);
  assert.equal(page.channels[0].name, 'kaname-sign-in');
  assert.deepEqual(page.posted, [
    { type: 'kaname-sign-in', notice: 'notice-1', outcome: 'signedIn' },
  ]);
});

test('the starting tab was closed', () => {
  const page = run(signedIn);
  assert.equal(page.timers.length, 1);
  assert.equal(page.timers[0].delay, 2000);
  assert.deepEqual(page.replaced, []);
  page.fire();
  assert.deepEqual(JSON.parse(page.storage.get('kaname-landing')), {
    sessionRef: signedIn.sessionRef,
    name: 'Pilot',
  });
  assert.deepEqual(page.replaced, [signedIn.returnTo]);
});

test('the starting tab answers', () => {
  const page = run(signedIn);
  page.answer({ type: 'kaname-sign-in-seen', notice: 'notice-1' });
  page.fire();
  assert.deepEqual(page.replaced, []);
  assert.equal(page.storage.size, 0);
});

test('another tab answers', () => {
  const page = run(signedIn);
  page.answer({ type: 'kaname-sign-in-seen', notice: 'another-notice' });
  page.answer({ type: 'kaname-sign-in', notice: 'notice-1' });
  page.answer(null);
  page.fire();
  assert.deepEqual(page.replaced, [signedIn.returnTo]);
});

test('no outcome but a sign-in success ever navigates', () => {
  for (const outcome of [
    'cancelled',
    'failed',
    'eveDown',
    'ended',
    'granted',
    'notGranted',
    'linked',
    'notLinked',
    'onAnotherAccount',
    'ownershipChanged',
    'unconfirmed',
  ]) {
    const page = run({ ...signedIn, outcome });
    assert.equal(page.timers.length, 0, outcome);
    assert.deepEqual(page.replaced, [], outcome);
  }
});

test('a page with no return address never navigates', () => {
  const { returnTo, ...data } = signedIn;
  const page = run(data);
  assert.equal(page.timers.length, 0);
});

test('guest and no-access sign-ins navigate like a sign-in', () => {
  for (const outcome of ['guest', 'noAccess']) {
    const page = run({ ...signedIn, outcome });
    page.fire();
    assert.deepEqual(page.replaced, [signedIn.returnTo], outcome);
  }
});

test('the busy page broadcasts nothing', () => {
  const page = run({ notice: 'notice-1', outcome: 'busy' });
  assert.deepEqual(page.posted, []);
});

test('without a channel the page still navigates after the wait', () => {
  const page = run(signedIn, { channelMissing: true });
  assert.deepEqual(page.posted, []);
  page.fire();
  assert.deepEqual(page.replaced, [signedIn.returnTo]);
});

test('a blocked sessionStorage still navigates', () => {
  const page = run(signedIn, { storageThrows: true });
  page.fire();
  assert.deepEqual(page.replaced, [signedIn.returnTo]);
});
