const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const source = fs.readFileSync(process.argv[2], 'utf8');
function navigate(value, enabled = true) {
  const listeners = {};
  const input = { value, focus() {}, hasAttribute: () => enabled,
    addEventListener: (event, handler) => { listeners[event] = handler; } };
  const location = {};
  vm.runInNewContext(source, {
    location,
    window: { addEventListener: (_, handler) => handler() },
    document: {
      getElementById: id => id === 'search' ? input : { addEventListener() {} },
      querySelector: () => null,
    },
  });
  listeners.keydown.call(input, { key: 'Enter' });
  return new URL(location.href);
}

for (const value of [':p explain Nix', '  :P  česky & x=#?  ', ':p']) {
  const url = navigate(value);
  assert.equal(url.origin, 'https://chatgpt.com');
  assert.equal(url.searchParams.get('temporary-chat'), 'true');
  assert.equal(url.searchParams.get('q'), value.trim().slice(2).trim());
}
assert.equal(navigate(':pizza').hostname, 'duckduckgo.com');
assert.equal(navigate(':p explain Nix', false).hostname, 'duckduckgo.com');
assert.equal(navigate('example.org').href, 'https://example.org/');
