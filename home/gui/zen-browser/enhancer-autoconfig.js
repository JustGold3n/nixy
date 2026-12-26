// AutoConfig requires a comment on the first line.
const { ExtensionParent } = ChromeUtils.importESModule(
  "resource://gre/modules/ExtensionParent.sys.mjs"
);

ExtensionParent.apiManager.on("ready", async (_event, extension) => {
  if (
    extension.id !== "enhancerforyoutube@maximerf.addons.mozilla.org" ||
    Services.dirsvc.get("ProfD", Ci.nsIFile).leafName !== "default"
  ) {
    return;
  }

  try {
    const settings = { wideplayer: true };
    const { ExtensionStorageIDB } = ChromeUtils.importESModule(
      "resource://gre/modules/ExtensionStorageIDB.sys.mjs"
    );
    const backend = await ExtensionStorageIDB.selectBackend({ extension });
    if (!backend.backendEnabled) {
      const { ExtensionStorage } = ChromeUtils.importESModule(
        "resource://gre/modules/ExtensionStorage.sys.mjs"
      );
      await ExtensionStorage.set(extension.id, settings);
      return;
    }

    const db = await ExtensionStorageIDB.open(
      backend.storagePrincipal.deserialize(globalThis, true),
      extension.hasPermission("unlimitedStorage")
    );
    try {
      const changes = await db.set(settings);
      if (changes) {
        ExtensionStorageIDB.notifyListeners(extension.id, changes);
      }
    } finally {
      db.close();
    }
  } catch (error) {
    Cu.reportError(`Zen Enhancer settings: ${error}`);
  }
});
