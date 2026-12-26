// Keep Job's Work container on the SOCKS5 proxy provided by ssh -D 1080.
{
  const { ExtensionParent } = ChromeUtils.importESModule(
    "resource://gre/modules/ExtensionParent.sys.mjs"
  );

  ExtensionParent.apiManager.on("ready", async (_event, extension) => {
    if (
      extension.id !== "foxyproxy@eric.h.jung" ||
      Services.dirsvc.get("ProfD", Ci.nsIFile).leafName !== "default"
    ) {
      return;
    }

    let db;
    try {
      const { ExtensionStorageIDB } = ChromeUtils.importESModule(
        "resource://gre/modules/ExtensionStorageIDB.sys.mjs"
      );
      const { ExtensionStorage } = ChromeUtils.importESModule(
        "resource://gre/modules/ExtensionStorage.sys.mjs"
      );
      const backend = await ExtensionStorageIDB.selectBackend({ extension });
      if (backend.backendEnabled) {
        db = await ExtensionStorageIDB.open(
          backend.storagePrincipal.deserialize(globalThis, true),
          extension.hasPermission("unlimitedStorage")
        );
      }
      const current = db
        ? await db.get(null)
        : await ExtensionStorage.get(extension.id, null);
      const data = [...(current.data || [])];
      const index = data.findIndex(proxy =>
        proxy.hostname === "127.0.0.1" && String(proxy.port) === "1080"
      );
      const proxy = {
        username: "", password: "", cc: "", city: "", color: "",
        pac: "", pacString: "", proxyDNS: true,
        include: [], exclude: [], tabProxy: [],
        ...(index >= 0 ? data[index] : {}),
        active: true, title: "Job", type: "socks5", hostname: "127.0.0.1", port: "1080",
        proxyDNS: true, color: "#008000", username: "", password: "",
      };
      index >= 0 ? data[index] = proxy : data.push(proxy);
      const settings = {
        data,
        container: { ...current.container, "container-2": "127.0.0.1:1080" },
        mode: !current.mode || ["disable", "127.0.0.1:1080"].includes(current.mode)
          ? "direct" : current.mode,
        // Local proxy endpoints and container IDs must survive account sync.
        sync: false,
      };
      if (Object.entries(settings).every(([key, value]) =>
        JSON.stringify(current[key]) === JSON.stringify(value)
      )) {
        return;
      }
      if (db) {
        const changes = await db.set(settings);
        if (changes) {
          ExtensionStorageIDB.notifyListeners(extension.id, changes);
        }
      } else {
        await ExtensionStorage.set(extension.id, settings);
      }
      // FoxyProxy caches its routing rules in the background script.
      const { AddonManager } = ChromeUtils.importESModule(
        "resource://gre/modules/AddonManager.sys.mjs"
      );
      const addon = await AddonManager.getAddonByID(extension.id);
      await addon.reload();
    } catch (error) {
      Cu.reportError(`Zen FoxyProxy settings: ${error}`);
    } finally {
      db?.close();
    }
  });
}
