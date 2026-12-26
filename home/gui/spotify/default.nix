{
  config,
  lib,
  pkgs,
  pkgs-unstable,
  osConfig,
  ...
}: let
  spotify = pkgs-unstable.spotify;
  inherit
    (import ../../lib/tray.nix {inherit pkgs osConfig;})
    useNiri
    notificationService
    trayStartupTarget
    waitForTray
    ;
  configureSpotify = pkgs.writeShellScript "spotify-configure" ''
    set -eu
    umask 077
    shopt -s nullglob

    # Spotify stores close-to-tray in each account's preferences.
    for settings in "$1"/Users/*-user/prefs; do
      ${pkgs.gnused}/bin/sed -i '/^ui\.minimize_to_tray=/d' "$settings"
      printf '%s\n' 'ui.minimize_to_tray=true' >> "$settings"
    done
  '';
  hideSpotify = pkgs.writeShellScript "spotify-start-in-tray" ''
    set -euo pipefail
    for ((attempt = 0; attempt < 150; attempt++)); do
      window="$(${lib.getExe osConfig.programs.niri.package} msg --json windows | ${lib.getExe pkgs.jq} -r \
        'first(.[] | select((.app_id // "" | ascii_downcase) == "spotify") | .id) // empty')"
      if [[ -n "$window" ]] && ${lib.getExe pkgs.playerctl} --player=spotify status >/dev/null 2>&1; then
        exec ${lib.getExe osConfig.programs.niri.package} msg action close-window --id "$window"
      fi
      ${pkgs.coreutils}/bin/sleep 0.2
    done
    echo "Spotify did not become ready for background playback" >&2
    exit 1
  '';
in
  lib.mkIf ((config.var.hostname or "") == "nixtop") {
    home.packages = [spotify];
    programs.fish.shellAliases.spt = "spotify";

    xdg.mimeApps.defaultApplications."x-scheme-handler/spotify" = ["spotify.desktop"];

    home.activation.configureSpotify = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${configureSpotify} ${lib.escapeShellArg "${config.xdg.configHome}/spotify"}
    '';

    systemd.user.services.spotify = {
      Unit = {
        Description = "Spotify background music player";
        After = ["graphical-session.target" notificationService];
        Wants = [notificationService];
        PartOf = ["graphical-session.target"];
      };
      Service = {
        Type = "exec";
        ExecStartPre =
          lib.optional useNiri "${waitForTray}"
          ++ ["${configureSpotify} ${lib.escapeShellArg "${config.xdg.configHome}/spotify"}"];
        ExecStart = lib.getExe spotify;
        # Spotify's --minimized flag only works on Windows.
        ExecStartPost = lib.optional useNiri "${hideSpotify}";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = [trayStartupTarget];
    };

    home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
      directories = [".config/spotify"];
    };
  }
