# Portable preferences only: omit account IDs, sessions, timestamps and migrations.
{
  lib,
  startpage,
}: {
  # Startup and session restoration.
  "browser.startup.homepage" = startpage;
  "browser.startup.page" = 3;
  "zen.welcome-screen.seen" = true;
  "zen.workspaces.continue-where-left-off" = true;

  # Navigation and language preferences from zen/default/prefs.js.
  "browser.bookmarks.showMobileBookmarks" = true;
  "browser.ctrlTab.sortByRecentlyUsed" = true;
  "browser.toolbars.bookmarks.visibility" = "never";
  "browser.translations.neverTranslateLanguages" = "cs";
  "browser.urlbar.suggest.searches" = false;
  "browser.warnOnQuitShortcut" = false;
  "sidebar.visibility" = "hide-on-close";
  "zen.urlbar.behavior" = "float";
  # Keep the single-toolbar top bar from appearing on hover.
  "zen.view.experimental-no-window-controls" = true;

  # Desktop integration.
  "clipboard.autocopy" = true;
  "widget.use-xdg-desktop-portal.file-picker" = 1;

  # Privacy settings selected in the browser.
  "browser.contentblocking.category" = "custom";
  "network.dns.disablePrefetch" = true;
  "network.http.referer.disallowCrossSiteRelaxingDefault.top_navigation" = true;
  "network.http.speculative-parallel-limit" = 0;
  "network.prefetch-next" = false;
  "nimbus.rollouts.enabled" = false;
  "privacy.annotate_channels.strict_list.enabled" = true;
  "privacy.bounceTrackingProtection.mode" = 1;
  "privacy.clearOnShutdown.offlineApps" = true;
  "privacy.clearOnShutdown.siteSettings" = true;
  "privacy.clearOnShutdown_v2.formdata" = true;
  "privacy.clearOnShutdown_v2.siteSettings" = true;
  "privacy.donottrackheader.enabled" = true;
  "privacy.fingerprintingProtection" = true;
  "privacy.query_stripping.enabled" = true;
  "privacy.query_stripping.enabled.pbmode" = true;
  "privacy.trackingprotection.allow_list.convenience.enabled" = false;
  "privacy.trackingprotection.consentmanager.skip.pbmode.enabled" = false;
  "privacy.trackingprotection.emailtracking.enabled" = true;
  "privacy.trackingprotection.socialtracking.enabled" = true;

  # Keep password handling in KeePassXC.
  "signon.autofillForms" = false;
  "signon.generation.enabled" = false;
  "signon.management.page.breach-alerts.enabled" = false;

  # Follow Suzuha's GTK colors at startup and after wallpaper changes.
  "extensions.activeThemeID" = "default-theme@mozilla.org";
  "zen.view.window.scheme" = lib.mkForce 2;
  "zen.theme.accent-color" = "AccentColor";
  "zen.theme.use-system-colors" = true;
  "browser.theme.native-theme" = true;
  "widget.gtk.libadwaita-colors.enabled" = false;
  "widget.non-native-theme.use-theme-accent" = true;
  "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
  "zen.theme.hide-unified-extensions-button" = false;

  # Media and fullscreen behavior.
  "extensions.pictureinpicture.enable_picture_in_picture_overrides" = true;
  "full-screen-api.enabled" = true;
  "full-screen-api.transition-duration.enter" = "0 0";
  "full-screen-api.transition-duration.leave" = "0 0";
  "media.ffmpeg.vaapi.enabled" = true;
  "zen.library.media.enabled" = true;

  # New-tab preferences.
  "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.addons" = true;
  "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.features" = true;
  "browser.newtabpage.activity-stream.system.showWeatherOptIn" = false;
}
