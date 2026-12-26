{
  config,
  lib,
  pkgs,
  useNiri,
}: let
  birdtraySettings = "${config.xdg.configHome}/birdtray-config.json";
  birdtray = pkgs.callPackage ../../../nixos/packages/birdtray {};
  birdtrayDefaults = pkgs.writeText "birdtray-startup.json" (builtins.toJSON {
    "common/showhidethunderbird" = true;
    "common/launchthunderbird" = true;
    "common/hidewhenminimized" = true;
    "common/exitthunderbirdonquit" = true;
    "common/monitorthunderbirdwindow" = true;
    "common/restartthunderbird" = true;
    "common/hidewhenstarted" = true;
    "common/hidewhenrestarted" = true;
    "common/startClosedThunderbird" = true;
    "common/hideWhenStartedManually" = false;
    "common/showDialogIfNoAccountsConfigured" = false;
    "common/showunreademailcount" = false;
    "advanced/tbcmdline" = ["${config.programs.thunderbird.finalPackage}/bin/thunderbird" "-mail"];
    "advanced/tbwindowmatch" = "Mozilla Thunderbird";
    "advanced/tbprocessname" = "thunderbird";
    "advanced/updateOnStartup" = false;
    "advanced/onlyShowIconOnUnreadMessages" = false;
    "advanced/notificationfontminsize" = 4;
    "advanced/notificationfontmaxsize" = 512;
    "advanced/watchfiletimeout" = 150;
    "advanced/unreadopacitylevel" = 0.75;
  });
  configureBirdtray = pkgs.writeShellScript "birdtray-configure" ''
    set -eu
    umask 077
    settings=${lib.escapeShellArg birdtraySettings}
    ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$settings")"
    if [[ ! -e "$settings" ]]; then
      printf '{}\n' > "$settings"
    fi
    temporary="$(${pkgs.coreutils}/bin/mktemp "$settings.XXXXXX")"
    trap '${pkgs.coreutils}/bin/rm -f "$temporary"' EXIT
    ${lib.getExe pkgs.jq} -s '.[0] * .[1]' "$settings" ${birdtrayDefaults} > "$temporary"
    ${pkgs.coreutils}/bin/mv "$temporary" "$settings"
    trap - EXIT
  '';
  openThunderbird = pkgs.writeShellApplication {
    name = "open-thunderbird";
    runtimeInputs = [pkgs.systemd];
    text =
      if useNiri
      then ''
        systemctl --user start thunderbird.service
        export MOZ_ENABLE_WAYLAND=0 GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb
        if (( $# > 0 )); then
          ${config.programs.thunderbird.finalPackage}/bin/thunderbird "$@" &
        fi
        exec ${birdtray}/bin/birdtray --show-tb
      ''
      else ''
        exec ${config.programs.thunderbird.finalPackage}/bin/thunderbird "$@"
      '';
  };
in {
  inherit birdtray configureBirdtray openThunderbird;
}
