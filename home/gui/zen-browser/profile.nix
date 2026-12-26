{
  lib,
  startpage,
}: {
  isDefault = true;

  userChrome = ''
    ${builtins.readFile ./wallpaper.css}

    /* Keep search-engine labels, including :p, white in the address bar. */
    #urlbar-search-mode-indicator-title,
    #urlbar .searchmode-switcher-title {
      color: #fff !important;
    }

    /* Hide action buttons inside the address field, including on hover. */
    #urlbar #page-action-buttons,
    #urlbar #zen-copy-url-button,
    #urlbar .unified-extensions-item {
      display: none !important;
    }

    .tabbrowser-tab .tab-audio-button,
    .tabbrowser-tab .tab-icon-overlay:is([soundplaying], [muted], [activemedia-blocked]):not([crashed]) {
      display: none !important;
    }
  '';

  # Custom keyboard shortcut overrides.
  keyboardShortcuts = [
    {
      id = "zen-copy-url";
      key = "c";
      modifiers = {
        accel = true;
        alt = false;
        control = false;
        meta = false;
        shift = true;
      };
    }
    {
      id = "key_quitApplication";
      disabled = true;
    }
    {
      id = "key_close";
      key = "q";
      modifiers = {
        accel = true;
        alt = false;
        control = false;
        meta = false;
        shift = false;
      };
    }
  ];

  settings = import ./preferences.nix {inherit lib startpage;};

  search = {
    force = true;
    default = "startpage";
    privateDefault = "startpage";
    engines.startpage = {
      name = "Startpage";
      urls = [{template = "https://www.startpage.com/do/search?q={searchTerms}";}];
      definedAliases = ["@sp"];
    };
    engines.chatgpt-temporary = {
      name = "ChatGPT Temporary Chat";
      urls = [{template = "https://chatgpt.com/?temporary-chat=true&q={searchTerms}";}];
      definedAliases = [":p"];
    };
  };
}
