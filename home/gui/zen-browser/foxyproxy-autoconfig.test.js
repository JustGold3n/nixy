const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const source = fs.readFileSync(process.argv[2], 'utf8');
const addonId = 'foxyproxy@eric.h.jung';

async function check({ id = addonId, profile = 'default', backendEnabled = true, existing = false, fail = false, mode = 'disable' } = {}) {
  const other = { hostname: '127.0.0.1', port: '8080', type: 'http', username: 'keep', password: 'test-password' };
  const previous = { hostname: '127.0.0.1', port: '1080', type: 'http', active: false, username: 'job-user', password: 'stale-http-password', proxyDNS: false, color: '#ff0000', include: [{ pattern: 'keep' }] };
  const data = {
    data: existing ? [other, previous] : [other],
    container: { 'container-7': '127.0.0.1:8080' },
    mode, sync: true, theme: 'dark', passthrough: 'localhost',
  };
  let ready, writes = 0, reloads = 0, notifications = 0, closed = false;
  const errors = [];
  const set = async settings => {
    writes++;
    if (fail) throw new Error('storage unavailable');
    Object.assign(data, settings);
    return { data: { newValue: settings.data } };
  };
  const modules = {
    ExtensionParent: { apiManager: { on(event, handler) {
      assert.equal(event, 'ready'); ready = handler;
    } } },
    ExtensionStorageIDB: {
      selectBackend: async () => ({ backendEnabled, storagePrincipal: { deserialize: () => 'principal' } }),
      open: async () => ({ get: async () => data, set, close() { closed = true; } }),
      notifyListeners: () => { notifications++; },
    },
    ExtensionStorage: {
      get: async target => { assert.equal(target, addonId); return data; },
      set: async (target, settings) => { assert.equal(target, addonId); await set(settings); },
    },
    AddonManager: { getAddonByID: async target => {
      assert.equal(target, addonId);
      return { reload: async () => { reloads++; } };
    } },
  };
  vm.runInNewContext(source, {
    ChromeUtils: { importESModule: () => modules },
    Services: { dirsvc: { get: () => ({ leafName: profile }) } },
    Ci: { nsIFile: {} }, Cu: { reportError: error => errors.push(String(error)) },
  });
  const extension = { id, hasPermission: () => false };
  await ready('ready', extension);
  const target = id === addonId && profile === 'default';
  assert.equal(writes, Number(target));
  assert.equal(reloads, Number(target && !fail));
  assert.equal(notifications, Number(target && backendEnabled && !fail));
  assert.equal(closed, target && backendEnabled);
  assert.equal(errors.length, Number(target && fail));
  assert.deepEqual(data.data[0], other);
  assert.equal(data.theme, 'dark');
  assert.equal(data.passthrough, 'localhost');
  assert.equal(data.container['container-7'], '127.0.0.1:8080');
  if (target && !fail) {
    const job = data.data.filter(p => p.hostname === '127.0.0.1' && p.port === '1080');
    assert.equal(job.length, 1);
    assert.equal(job[0].type, 'socks5');
    assert.equal(job[0].proxyDNS, true);
    assert.equal(job[0].color, '#008000');
    assert.equal(job[0].username, '');
    assert.equal(job[0].password, '');
    assert.equal(job[0].active, true);
    assert.equal(data.container['container-2'], '127.0.0.1:1080');
    assert.equal(data.container['container-1'], undefined);
    assert.equal(data.mode, 'direct');
    assert.equal(data.sync, false);
    if (existing) {
      assert.deepEqual(job[0].include, [{ pattern: 'keep' }]);
    }
    await ready('ready', extension);
    assert.equal(writes, 1, 'configured startup must not write or reload again');
    assert.equal(reloads, 1);
  }
}

(async () => {
  await check();
  await check({ existing: true });
  await check({ existing: true, mode: '127.0.0.1:1080' });
  await check({ backendEnabled: false });
  await check({ id: 'another-addon@example.org' });
  await check({ profile: 'another-profile' });
  await check({ fail: true });
})();
