const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8');

function fixture(profile = 'default', privateMode = false) {
  let observe, factory, topWindow;
  const apiCalls = [];
  const ExtensionParent = {
    apiManager: { global: { windowTracker: { getId: win => win.id } } },
    ParentAPIManager: { callAndLog(context, data, callable) {
      apiCalls.push({ context, data });
      return callable();
    } },
  };
  const opened = [], routed = [], attributes = {}, remembered = [], scripts = [];
  const opener = {};
  const popup = {
    id: 17,
    messageManager: { loadFrameScript: script => scripts.push(script) },
    document: { documentElement: { setAttribute: (key, value) => { attributes[key] = value; } } },
    addEventListener(event, fn, options) {
      if (event === 'unload') assert.equal(options.capture, true);
      this[event] = fn;
    },
    gBrowser: {
      updateTitlebar() {},
    },
  };
  class Little {
    get windowSize() { return { width: 1100, height: 700 }; }
    rememberWindowSize(size) { remembered.push(size); }
    open(options) {
      if (options.fail) throw new Error('test open failure');
      opened.push({ ...this.windowSize, options });
      return popup;
    }
  }
  const little = new Little();
  const routing = { routeUri(url, options) { routed.push({ url, options }); return 'existing-space'; } };
  vm.runInNewContext(source, {
    URL,
    encodeURIComponent,
    Cu: { importGlobalProperties() {}, reportError() {} },
    Ci: { nsIFile: {}, nsIComponentRegistrar: {} },
    Components: {
      ID: value => value,
      manager: { QueryInterface: () => ({ registerFactory(_id, _name, _contract, value) { factory = value; } }) },
    },
    ChromeUtils: {
      generateQI: () => function() { return this; },
      importESModule: () => ({
        ZenLittleWindow: little, gZenSpaceRoutingManager: routing,
        BrowserWindowTracker: { getTopWindow: () => opener },
        ExtensionParent,
        PrivateBrowsingUtils: { permanentPrivateBrowsing: privateMode },
      }),
    },
    Services: {
      wm: { getMostRecentWindow: () => topWindow || opener },
      catMan: { addCategoryEntry(category, entry) {
        assert.equal(category, 'command-line-handler');
        assert.ok(entry < 'm-browser', 'Handle reels before regular browser startup');
      } },
      dirsvc: { get: () => ({ leafName: profile }) },
      obs: { addObserver(fn, topic) { assert.equal(topic, 'final-ui-startup'); observe = fn; } },
    },
  });
  observe();
  return { little, routing, opened, routed, popup, attributes, remembered, scripts, opener,
    apiCalls, ExtensionParent, setTopWindow(win) { topWindow = win; },
    command: factory?.createInstance('nsICommandLineHandler') };
}
for (const url of [
  'https://www.instagram.com/reel/C1x_23-/?igsh=share',
  'https://instagram.com/reels/C1x_23-',
  'https://m.instagram.com/share/reel/C1x_23-/',
]) {
  const f = fixture();
  assert.equal(f.routing.routeUri(url, { fromExternal: true }), 'little-window');
  const options = { url, userContextId: 2, fromAnotherApplication: true, triggeringPrincipal: {} };
  assert.equal(f.little.open(options), f.popup, 'Use the actual native Little Zen result');
  assert.equal(f.opened[0].width, 500);
  assert.equal(f.opened[0].height, 1000);
  assert.equal(f.opened[0].options, options, 'Preserve the native container, principal and return-to-app behavior');
  f.popup.DOMContentLoaded();
  f.popup.load();
  assert.equal(f.scripts.length, 1, 'Install audio handling in the reel browser only');
  assert.equal(f.attributes.titlepreface, 'Instagram Reel — ');
  assert.deepEqual(f.little.windowSize, { width: 1100, height: 700 }, 'Other Little Zen windows keep their saved size');
  const unload = { eventPhase: 2 };
  f.popup.unload(unload);
  f.little.rememberWindowSize({ width: 500, height: 1000 });
  assert.equal(f.remembered.length, 0, 'Reels must not overwrite the ordinary Little Zen size');
  unload.eventPhase = 0;
  f.little.rememberWindowSize({ width: 1100, height: 700 });
  assert.equal(f.remembered.length, 1, 'A following ordinary window must still save its size');
}
for (const url of [
  'https://www.instagram.com/p/post/', 'https://www.instagram.com/reels/',
  'https://instagram.com.example.org/reel/id/', 'https://example.org/reel/id/',
  'https://instagram.com@evil.example/reel/id/', 'https://user@instagram.com/reel/id/',
  'http://instagram.com/reel/id/', 'javascript:alert(1)', 'not a URL',
]) {
  const f = fixture(), options = { fromExternal: true };
  assert.equal(f.routing.routeUri(url, options), 'existing-space', url);
  assert.equal(f.routed[0].options, options);
  f.little.open({ url });
  assert.equal(f.opened[0].width, 1100);
  assert.equal(f.scripts.length, 0, 'Other windows do not get audio handling');
}
{
  const f = fixture();
  assert.throws(() => f.little.open({ url: 'https://instagram.com/reel/id/', fail: true }));
  assert.deepEqual(f.little.windowSize, { width: 1100, height: 700 });
}
assert.equal(fixture('other').routing.routeUri('https://instagram.com/reel/id/', {}), 'existing-space');

// Containers creates its replacement without a window ID, then removes the original.
// A popup is excluded from Firefox's normal-window lookup, even when it is the only window.
{
  const f = fixture();
  f.little.open({ url: 'https://instagram.com/reel/id/' });
  f.setTopWindow(f.popup);
  const call = (id, properties, path = 'tabs.create') => {
    const data = { path, args: [properties] };
    const context = { extension: { id } };
    const result = f.ExtensionParent.ParentAPIManager.callAndLog(context, data, () => properties.windowId);
    assert.equal(f.apiCalls.at(-1).context, context, 'Keep the original extension security context');
    return result;
  };
  assert.equal(call('@testpilot-containers', { windowId: null }), f.popup.id,
    'Create the container replacement inside the reel popup before removing the original');
  assert.equal(call('@testpilot-containers', { windowId: 99 }), 99, 'Keep an explicit target window');
  assert.equal(call('other-extension', { windowId: null }), null, 'Leave other extensions alone');
  assert.equal(call('@testpilot-containers', { windowId: null }, 'other.api'), null);
  f.setTopWindow({ id: 23 });
  assert.equal(call('@testpilot-containers', { windowId: null }), null, 'Keep normal browser behavior outside reels');
}

function commandLine(args) {
  return {
    args: [...args], preventDefault: false,
    get length() { return this.args.length; },
    getArgument(i) { return this.args[i]; },
    removeArguments(start, end) { this.args.splice(start, end - start + 1); },
    findFlag(flag) { return this.args.findIndex(arg => arg.replace(/^-+/, '').toLowerCase() === flag); },
  };
}
const reel = 'https://www.instagram.com/reel/C1x_23/';
for (const args of [[reel], ['--url', reel], ['-url', reel], ['--name', 'zen-twilight', reel]]) {
  const f = fixture(), cmd = commandLine(args);
  f.command.handle(cmd);
  assert.equal(f.opened.length, 1);
  assert.equal(f.opened[0].options.url, reel);
  assert.equal(f.opened[0].options.openerWindow, f.opener);
  assert.equal(cmd.preventDefault, true, 'A handled reel must not create a default browser window');
  assert.ok(!cmd.args.includes(reel) && !cmd.args.includes('--url') && !cmd.args.includes('-url'));
}
{
  const f = fixture(), cmd = commandLine(['https://example.org/', reel]);
  f.command.handle(cmd);
  assert.deepEqual(cmd.args, ['https://example.org/'], 'Other URLs remain for normal browser handling');
}
for (const args of [['--private-window', reel], ['--new-window', reel], ['--search', reel], ['--screenshot', reel], ['https://instagram.com/p/post/']]) {
  const f = fixture(), cmd = commandLine(args);
  f.command.handle(cmd);
  assert.equal(f.opened.length, 0);
  assert.equal(cmd.preventDefault, false);
  assert.deepEqual(cmd.args, args);
}
{
  const f = fixture('default', true), cmd = commandLine([reel]);
  f.command.handle(cmd);
  assert.equal(f.opened.length, 0, 'Permanent private browsing must not send links to a regular-profile popup');
}
{
  const f = fixture(), cmd = commandLine([reel]);
  f.little.open = () => { throw new Error('test failure'); };
  f.command.handle(cmd);
  assert.deepEqual(cmd.args, [reel], 'A failed open must not discard the URL');
  assert.equal(cmd.preventDefault, false);
}
{
  const f = fixture();
  f.little.open({ url: reel });
  f.popup.DOMContentLoaded();
  f.popup.load();
  const frameSource = decodeURIComponent(f.scripts[0].split(',').slice(1).join(','));
  const events = {}, document = { querySelectorAll: () => [] };
  let handlingInput = false;
  const content = { document, location: { href: reel }, windowUtils: {
    setHandlingUserInput(value) {
      assert.equal(value, true);
      handlingInput = true;
      return { destruct() { handlingInput = false; } };
    },
  } };
  vm.runInNewContext(frameSource, {
    URL, content,
    addEventListener(name, fn, capture) { assert.equal(capture, true); events[name] = fn; },
  });
  const video = () => ({
    localName: 'video', ownerDocument: document, defaultMuted: true, muted: true,
    volume: 0, plays: 0, paused: true, autoplay: true,
    play() { assert.equal(handlingInput, true); this.plays++; return Promise.resolve(); },
  });
  const starting = video(); starting.paused = false;
  events.play?.({ target: starting, type: 'play' });
  assert.equal(starting.muted, false, 'Unmute at the start of playback, before the first playing event');
  assert.equal(starting.volume, 1);
  assert.equal(starting.plays, 0, 'The page already requested playback');
  events.playing({ target: starting, type: 'playing' });
  starting.muted = true;
  events.play?.({ target: starting, type: 'play' });
  assert.equal(starting.muted, true, 'Keep a manual mute when playback resumes');
  const first = video();
  events.loadeddata({ target: first, type: 'loadeddata' });
  assert.equal(first.muted, false);
  assert.equal(first.defaultMuted, false);
  assert.equal(first.volume, 1);
  assert.equal(first.plays, 1, 'Resume after an audible-autoplay restriction');
  assert.equal(handlingInput, false, 'Release the temporary input scope');
  events.playing({ target: first, type: 'playing' });
  first.muted = true;
  events.playing({ target: first, type: 'playing' });
  events.loadeddata({ target: first, type: 'loadeddata' });
  assert.equal(first.muted, true, 'Keep a later user mute, including pause/resume');
  assert.equal(first.plays, 1);
  const next = video(); next.volume = 0.3;
  events.playing({ target: next, type: 'playing' });
  assert.equal(next.muted, false, 'A following video starts with audio');
  assert.equal(next.volume, 0.3, 'Preserve an existing nonzero volume');
  const preload = video(); preload.autoplay = false;
  events.loadeddata({ target: preload, type: 'loadeddata' });
  assert.equal(preload.muted, true, 'Do not start a paused video that was only preloaded');
  assert.equal(preload.plays, 0);
  preload.paused = false;
  events.playing({ target: preload, type: 'playing' });
  assert.equal(preload.muted, false, 'Enable audio when the page starts that video');
  const iframe = video(); iframe.ownerDocument = {};
  events.playing({ target: iframe, type: 'playing' });
  assert.equal(iframe.muted, true, 'Ignore embedded third-party players');
  for (const url of ['https://example.org/reel/id/', 'https://instagram.com/p/post/']) {
    content.location.href = url;
    const other = video();
    events.playing({ target: other, type: 'playing' });
    assert.equal(other.muted, true, 'Stop applying audio changes after navigating away');
  }
}
console.log('Native Little Zen routing, dimensions, reel audio, session/container preservation and fallback checks passed');
