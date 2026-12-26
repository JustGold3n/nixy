{
  pkgs,
  config,
  lib,
  osConfig,
  ...
}: let
  isNixtop = (config.var.hostname or "") == "nixtop";
  calendar = pkgs.callPackage ../../../nixos/packages/thunderbird-calendar {};
  inherit
    (import ../../lib/tray.nix {inherit pkgs osConfig;})
    useNiri
    notificationService
    trayStartupTarget
    waitForTray
    ;
  inherit
    (import ./tray.nix {inherit config lib pkgs useNiri;})
    birdtray
    configureBirdtray
    openThunderbird
    ;
in {
  home.packages =
    lib.optional (!isNixtop) pkgs.thunderbird
    ++ lib.optional (isNixtop && useNiri) birdtray;

  home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
    directories = [".thunderbird"];
  };

  programs.thunderbird = lib.mkIf isNixtop {
    enable = true;
    package = pkgs.thunderbird.overrideAttrs (old: {
      # Chromium's newer Fontconfig caches can crash Thunderbird's Fontconfig.
      buildCommand =
        old.buildCommand
        + ''
          wrapProgram "$executablePath" \
            --set XDG_CACHE_HOME ${lib.escapeShellArg "${config.xdg.cacheHome}/thunderbird"}
        '';
    });
    policies.Preferences = import ./preferences.nix;
  };

  # Reuse the background application when its desktop entry is launched.
  xdg.desktopEntries.thunderbird = lib.mkIf isNixtop {
    name = "Thunderbird";
    genericName = "Email Client";
    comment = "Read and write email or RSS feeds, or manage calendars";
    exec = "${lib.getExe openThunderbird} %U";
    icon = "thunderbird";
    terminal = false;
    categories = ["Network" "Chat" "Email" "Feed" "GTK" "News"];
    mimeType = [
      "message/rfc822"
      "x-scheme-handler/mailto"
      "text/calendar"
      "text/x-vcard"
    ];
    settings = {
      Keywords = "mail;email;e-mail;messages;rss;calendar;address book;addressbook;chat;";
      StartupNotify = "false";
      StartupWMClass = "thunderbird";
    };
  };

  systemd.user.services.thunderbird = lib.mkIf isNixtop {
    Unit = {
      Description = "Thunderbird background mail client with tray controls";
      After = ["graphical-session.target" notificationService];
      Wants = [notificationService];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "exec";
      ExecStartPre =
        lib.optionals useNiri ["${waitForTray}" "${configureBirdtray}"]
        ++ ["${calendar}/bin/thunderbird-calendar --enable-cache"];
      ExecStart =
        if useNiri
        then "${birdtray}/bin/birdtray"
        else "${config.programs.thunderbird.finalPackage}/bin/thunderbird -mail";
      # Birdtray controls Thunderbird's Xwayland window through X11.
      Environment = lib.optionals useNiri ["MOZ_ENABLE_WAYLAND=0" "GDK_BACKEND=x11" "QT_QPA_PLATFORM=xcb"];
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [trayStartupTarget];
  };
}
