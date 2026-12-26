{
  config,
  lib,
  osConfig,
  pkgs,
  pkgs-unstable,
  ...
}: let
  appId = "net.jasette.Jasette";
  homeDirectory = config.home.homeDirectory;
  stateDirectory = "${config.xdg.stateHome}/jasette-updates";
  baseline = import ./package.nix {inherit lib pkgs pkgs-unstable homeDirectory;};
  select = command: ''
    package=${baseline}
    if [[ -x ${lib.escapeShellArg "${stateDirectory}/current/bin/${command}"} ]]; then
      current_revision="$(${pkgs.jq}/bin/jq -r '.rev // empty' ${lib.escapeShellArg "${stateDirectory}/current/share/jasette/release.json"} 2>/dev/null || true)"
      # Use the patched baseline when the updater still has the same source
      # without the latest desktop patches. Keep newer upstream releases preferred.
      if [[ "$current_revision" != ${lib.escapeShellArg baseline.sourceInfo.rev} || -e ${lib.escapeShellArg "${stateDirectory}/current/share/jasette/message-refresh"} ]]; then
        package=${lib.escapeShellArg "${stateDirectory}/current"}
      fi
    fi
  '';
  startClient = pkgs.writeShellScript "jasette-start-client" ''
    ${select "jasette-client"}
    exec "$package/bin/jasette-client" "$@"
  '';
  launcher = pkgs.writeShellApplication {
    name = "jasette";
    runtimeInputs = [pkgs.util-linux pkgs.jq osConfig.programs.niri.package];
    text = ''
      umask 077
      mkdir -p ${lib.escapeShellArg stateDirectory}
      focus_existing() {
        local window
        [[ -n ''${NIRI_SOCKET:-} ]] &&
          window=$(niri msg --json windows | jq -r --arg app_id ${lib.escapeShellArg appId} \
            '[.[] | select(.app_id == $app_id)] | max_by(.id) | .id // empty') &&
          [[ -n $window ]] && niri msg action focus-window --id "$window"
      }

      if focus_existing; then
        exit 0
      fi
      # Only one desktop can use the profile. Hold deployment until it closes.
      if flock --nonblock --close --conflict-exit-code 75 ${lib.escapeShellArg "${stateDirectory}/client.lock"} \
        flock --shared --close ${lib.escapeShellArg "${stateDirectory}/deploy.lock"} ${startClient} "$@"; then
        exit 0
      else
        status=$?
      fi
      if [[ $status == 75 ]]; then
        focus_existing || true
        exit 0
      fi
      exit "$status"
    '';
  };
  serverLauncher = pkgs.writeShellScriptBin "jasette-local-server" ''
    ${select "jasette-local-server"}
    exec "$package/bin/jasette-local-server" "$@"
  '';
  service = {
    Unit.Description = "Jasette background sync on this PC";
    Service = {
      ExecStartPre = "${lib.getExe serverLauncher} --local-client";
      ExecStart = "${lib.getExe serverLauncher} --ecoute 127.0.0.1 --port 47800 --bin /app/lib/jasette --services whatsapp,signal,telegram,messenger,instagram,slack,discord";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStopSec = 45;
      UMask = "0077";
    };
    Install.WantedBy = ["default.target"];
  };
  updateConfig = pkgs.writeText "jasette-update.json" (builtins.toJSON {
    inherit appId stateDirectory homeDirectory baseline;
    stable = pkgs.path;
    unstable = pkgs-unstable.path;
    flatpak = pkgs.flatpak.outPath;
    systemd = pkgs.systemd.outPath;
    builder = ./package.nix;
    packageDirectory = ../../../nixos/packages/jasette;
  });
  updater = pkgs.writeShellApplication {
    name = "jasette-update";
    runtimeInputs = [pkgs.python3 pkgs.nix pkgs.flatpak pkgs.ostree pkgs.systemd pkgs.libnotify];
    text = ''exec python3 ${./update.py} ${updateConfig} "$@"'';
  };
  desktop = pkgs.makeDesktopItem {
    name = appId;
    desktopName = "Messenger";
    genericName = "Messaging";
    comment = "Messaging connections run locally on this PC";
    exec = "${lib.getExe launcher} %U";
    icon = "${homeDirectory}/.local/share/flatpak/exports/share/icons/hicolor/scalable/apps/${appId}.svg";
    categories = ["Network" "InstantMessaging"];
  };
  package = pkgs.symlinkJoin {
    name = "jasette-local";
    paths = [launcher serverLauncher updater desktop];
  };
in
  lib.mkIf ((config.var.hostname or "") == "nixtop") {
    home.packages = [package pkgs.flatpak];
    xdg.dataFile."applications/${appId}.desktop".source = "${desktop}/share/applications/${appId}.desktop";
    xdg.dataFile."dbus-1/services/org.freedesktop.portal.Flatpak.service".source = "${pkgs.flatpak}/share/dbus-1/services/org.freedesktop.portal.Flatpak.service";
    systemd.user.services = {
      jasette-local-server = service;
      jasette-update = {
        Unit.Description = "Update Jasette while preserving local sync and desktop styling";
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe updater;
          UMask = "0077";
          Nice = 10;
          TimeoutStartSec = "2h";
        };
      };
    };
    systemd.user.timers.jasette-update = {
      Unit.Description = "Check hourly for Jasette releases";
      Timer = {
        OnCalendar = "hourly";
        RandomizedDelaySec = "10m";
        Persistent = true;
      };
      Install.WantedBy = ["timers.target"];
    };
    home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
      directories = [".var/app/${appId}" ".local/state/jasette-updates"];
    };
  }
