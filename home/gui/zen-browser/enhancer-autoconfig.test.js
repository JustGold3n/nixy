const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const source = fs.readFileSync(process.argv[2], 'utf8');
const addonId = 'enhancerforyoutube@maximerf.addons.mozilla.org';

async function check({ id = addonId, profile = 'default', backendEnabled = true, fail = false } = {}) {
  const data = { wideplayer: false, volume: 37, customscript: 'keep me' };
  const errors = [];
  let ready, notifications = 0, closed = false, writes = 0;
  const set = async settings => {
    writes++;
    if (fail) throw new Error('storage unavailable');
    Object.assign(data, settings);
    return { wideplayer: { oldValue: false, newValue: true } };
  };
  const modules = {
    ExtensionParent: { apiManager: { on(event, handler) {
      assert.equal(event, 'ready');
      ready = handler;
    } } },
    ExtensionStorageIDB: {
      selectBackend: async () => ({ backendEnabled, storagePrincipal: { deserialize: () => 'principal' } }),
      open: async () => ({ set, close() { closed = true; } }),
      notifyListeners: () => { notifications++; },
    },
    ExtensionStorage: { set: async (target, settings) => {
      assert.equal(target, addonId);
      await set(settings);
    } },
  };
  vm.runInNewContext(source, {
    ChromeUtils: { importESModule: () => modules },
    Services: { dirsvc: { get: () => ({ leafName: profile }) } },
    Ci: { nsIFile: {} },
    Cu: { reportError: error => errors.push(String(error)) },
  });
  await ready('ready', { id, hasPermission: () => false });
  const target = id === addonId && profile === 'default';
  assert.equal(writes, Number(target));
  assert.equal(data.wideplayer, target && !fail);
  assert.equal(data.volume, 37);
  assert.equal(data.customscript, 'keep me');
  assert.equal(closed, target && backendEnabled);
  assert.equal(notifications, Number(target && backendEnabled && !fail));
  assert.equal(errors.length, Number(target && fail));
}

(async () => {
  await check();
  await check({ backendEnabled: false });
  await check({ id: 'another-addon@example.org' });
  await check({ profile: 'another-profile' });
  await check({ fail: true });
})();
