// Use Zen's native Little Zen routing and UI for Instagram reels.
{
  Cu.importGlobalProperties(["URL"]);
  const isReel = value => {
    try {
      const url = new URL(value);
      return url.protocol === "https:" && !url.username && !url.password &&
        ["instagram.com", "www.instagram.com", "m.instagram.com"].includes(url.hostname) &&
        /^\/(?:reels?|share\/reel)\/[A-Za-z0-9_-]+\/?$/.test(url.pathname);
    } catch {
      return false;
    }
  };

  function enableReelAudio(isReel) {
    const started = new WeakSet();
    const unmute = event => {
      const video = event.target;
      if (video.localName !== "video" || video.ownerDocument !== content.document ||
          !isReel(content.location.href) || started.has(video) ||
          (event.type === "loadeddata" && video.paused && !video.autoplay)) {
        return;
      }
      // Carry the user's explicit reel-open action through audible-autoplay checks.
      const input = content.windowUtils.setHandlingUserInput(true);
      try {
        video.defaultMuted = false;
        video.muted = false;
        if (!video.volume) {
          video.volume = 1;
        }
        if (event.type === "playing") {
          started.add(video);
        } else if (event.type === "loadeddata") {
          video.play().catch(() => {});
        }
      } finally {
        input.destruct();
      }
    };
    addEventListener("loadeddata", unmute, true);
    addEventListener("play", unmute, true);
    addEventListener("playing", unmute, true);
    for (const video of content.document.querySelectorAll("video")) {
      if (video.readyState >= 2) {
        unmute({ target: video, type: video.paused ? "loadeddata" : "playing" });
      }
    }
  }

  Services.obs.addObserver(() => {
    if (Services.dirsvc.get("ProfD", Ci.nsIFile).leafName !== "default") {
      return;
    }
    const { gZenSpaceRoutingManager: routing } = ChromeUtils.importESModule(
      "resource:///modules/zen/spacerouting/ZenSpaceRoutingManager.sys.mjs"
    );
    const { ZenLittleWindow: little } = ChromeUtils.importESModule(
      "resource:///modules/zen/littlewindow/ZenLittleWindow.sys.mjs"
    );
    const route = routing.routeUri;
    routing.routeUri = function(url, options) {
      return isReel(url) ? "little-window" : route.call(this, url, options);
    };

    const nativeSize = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(little), "windowSize").get;
    let openingReel = false;
    Object.defineProperty(little, "windowSize", {
      get() { return openingReel ? { width: 500, height: 1000 } : nativeSize.call(this); },
    });
    const closingReels = new Set();
    const remember = little.rememberWindowSize;
    little.rememberWindowSize = function(size) {
      // Closing a reel must not replace the saved size for ordinary Little Zen windows.
      let closingReel = false;
      for (const reference of closingReels) {
        const event = reference.deref();
        if (event?.eventPhase) {
          closingReel = true;
        } else {
          closingReels.delete(reference);
        }
      }
      if (!closingReel) {
        return remember.call(this, size);
      }
    };
    const reelWindows = new WeakSet();
    const open = little.open;
    little.open = function(options = {}) {
      const previous = openingReel;
      openingReel = isReel(options.url);
      try {
        const popup = open.call(this, options);
        if (openingReel && popup) {
          reelWindows.add(popup);
          popup.addEventListener("DOMContentLoaded", () => {
            popup.document.documentElement.setAttribute("titlepreface", "Instagram Reel — ");
            popup.document.title = "Instagram Reel";
            popup.gBrowser?.updateTitlebar();
            popup.addEventListener("unload", event => {
              closingReels.add(new WeakRef(event));
            }, { once: true, capture: true });
          }, { once: true });
          popup.addEventListener("load", () => {
            popup.messageManager.loadFrameScript(
              "data:application/javascript," + encodeURIComponent(`(${enableReelAudio})(${isReel});`),
              true
            );
          }, { once: true });
        }
        return popup;
      } finally {
        openingReel = previous;
      }
    };

    // Zen's default cold-start handler creates a regular window before routing links.
    const { BrowserWindowTracker } = ChromeUtils.importESModule(
      "resource:///modules/BrowserWindowTracker.sys.mjs"
    );
    const { ExtensionParent } = ChromeUtils.importESModule(
      "resource://gre/modules/ExtensionParent.sys.mjs"
    );
    const parentAPI = ExtensionParent.ParentAPIManager;
    const callAndLog = parentAPI.callAndLog;
    parentAPI.callAndLog = function(context, data, callable) {
      if (context.extension.id === "@testpilot-containers" &&
          data.path === "tabs.create" && data.args[0].windowId === null) {
        const popup = Services.wm.getMostRecentWindow("navigator:browser");
        if (reelWindows.has(popup)) {
          // Containers otherwise excludes popups, then closes the original tab anyway.
          data.args[0].windowId = ExtensionParent.apiManager.global.windowTracker.getId(popup);
        }
      }
      return callAndLog.call(this, context, data, callable);
    };
    const { PrivateBrowsingUtils } = ChromeUtils.importESModule(
      "resource://gre/modules/PrivateBrowsingUtils.sys.mjs"
    );
    const command = {
      QueryInterface: ChromeUtils.generateQI(["nsICommandLineHandler"]),
      helpInfo: "",
      handle(cmdLine) {
        if (PrivateBrowsingUtils.permanentPrivateBrowsing ||
            ["private", "private-window", "browser", "new-window", "new-tab", "search", "screenshot", "headless"]
              .some(flag => cmdLine.findFlag(flag, false) !== -1)) {
          return;
        }
        for (let i = cmdLine.length - 1; i >= 0; i--) {
          const url = cmdLine.getArgument(i);
          if (!isReel(url)) {
            continue;
          }
          const previous = i ? cmdLine.getArgument(i - 1) : "";
          const urlFlag = /^--?url$/i.test(previous);
          if (previous.startsWith("-") && !urlFlag) {
            continue;
          }
          try {
            if (!little.open({
              url,
              openerWindow: BrowserWindowTracker.getTopWindow({ private: false }),
              fromAnotherApplication: true,
            })) {
              continue;
            }
          } catch {
            Cu.reportError("Zen reel launcher could not open Little Zen.");
            continue;
          }
          cmdLine.removeArguments(urlFlag ? i - 1 : i, i);
          if (urlFlag) {
            i--;
          }
          cmdLine.preventDefault = true;
        }
      },
    };
    const contract = "@nixos.local/zen-reel-command-line;1";
    Components.manager.QueryInterface(Ci.nsIComponentRegistrar).registerFactory(
      Components.ID("{3141743f-5e64-4e16-967e-a7f247595e4a}"),
      "Instagram reel Little Zen launcher", contract,
      {
        QueryInterface: ChromeUtils.generateQI(["nsIFactory"]),
        createInstance(iid) { return command.QueryInterface(iid); },
      }
    );
    Services.catMan.addCategoryEntry("command-line-handler", "a-nixos-reels", contract, false, true);
  }, "final-ui-startup");
}
