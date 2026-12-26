{
  lib,
  pkgs,
  pkgs-unstable,
  homeDirectory,
  flatpak ? pkgs.flatpak,
  systemd ? pkgs.systemd,
  packageDirectory ? ../../../nixos/packages/jasette,
  sourceInfo ? builtins.fromJSON (builtins.readFile (packageDirectory + "/source.json")),
}: let
  appId = "net.jasette.Jasette";
  dataDirectory = "${homeDirectory}/.var/app/${appId}/data/jasette";
  themeDirectory = "${homeDirectory}/.config/strata/themes";
  server = pkgs-unstable.callPackage packageDirectory {inherit sourceInfo;};
  bridges = pkgs-unstable.callPackage (packageDirectory + "/bridges.nix") {
    inherit (server) src;
    inherit sourceInfo;
  };
  bridgeClosure = pkgs.closureInfo {rootPaths = [bridges];};
  bridgeEnvironment = lib.concatMapStringsSep " \\\n" (name: "--env=JASETTE_${lib.toUpper name}=${bridges}/bin/jasette-${name}") ["wa" "signal" "telegram" "meta" "ig" "discord"];
  desktopApp = pkgs-unstable.callPackage (packageDirectory + "/desktop.nix") {
    inherit (server) src;
    inherit sourceInfo;
  };
  desktopWithLogins = pkgs.runCommand "jasette-desktop-with-logins-${desktopApp.version}" {inherit (desktopApp) meta;} ''
    mkdir -p $out/bin
    # current_exe resolves symlinks, so the executable must live beside its helpers.
    cp ${lib.getExe desktopApp} $out/bin/jasette
    for helper in ${desktopApp.src}/connexion/jasette-connexion*.py; do
      test -f "$helper"
      cp "$helper" "$out/bin/$(basename "$helper")"
      # GTK registration must stay inside the Flatpak application's allowed namespace.
      substituteInPlace "$out/bin/$(basename "$helper")" \
        --replace-fail 'ca.jasette.' '${appId}.'
    done
    patch --directory="$out/bin" -p1 < ${packageDirectory + "/english-login.patch"}
    # WebKit's nested Flatpak processes must use the runtime's matching libraries.
    cat > $out/bin/python3 <<'PYTHON_RUNTIME'
    #!/bin/sh
    unset LD_LIBRARY_PATH
    exec /usr/bin/python3 "$@"
    PYTHON_RUNTIME
    chmod +x $out/bin/python3
  '';
  desktopClosure = pkgs.closureInfo {rootPaths = [desktopWithLogins];};
  graphicsLibraryPath = "${lib.makeLibraryPath [pkgs-unstable.glibc pkgs-unstable.stdenv.cc.cc.lib]}:/usr/lib/x86_64-linux-gnu/GL/default/lib:/usr/lib/x86_64-linux-gnu:/app/lib";
  serverCommand = pkgs.writeShellScriptBin "jasette-local-server" ''
    filesystems=()
    while IFS= read -r path; do
      filesystems+=("--filesystem=$path:ro")
    done < ${bridgeClosure}/store-paths
    # Portal IDs restart with each notify-send process, replacing an old history item.
    exec ${flatpak}/bin/flatpak run --user --die-with-parent \
      --filesystem=${server}:ro \
      "''${filesystems[@]}" \
      ${bridgeEnvironment} \
      --env=${lib.escapeShellArg "JASETTE_DATA=${dataDirectory}"} \
      --env=JASETTE_DESKTOP_NOTIFICATIONS=1 \
      --env=NOTIFY_IGNORE_PORTAL=1 \
      --nosocket=x11 --nosocket=fallback-x11 --nosocket=wayland \
      --nosocket=pulseaudio --unshare=ipc --nodevice=dri \
      --nofilesystem=xdg-run/pipewire-0 \
      --no-talk-name=org.mpris.MediaPlayer2.spotify \
      --command=${server}/bin/jasette-serveur ${appId} "$@"
  '';
  launcher = pkgs.writeShellApplication {
    name = "jasette-client";
    runtimeInputs = [flatpak systemd];
    text = ''
      systemctl --user start flatpak-portal.service
      systemctl --user start jasette-local-server.service
      ${lib.getExe serverCommand} --local-client
      filesystems=()
      while IFS= read -r path; do
        filesystems+=("--filesystem=$path:ro")
      done < ${desktopClosure}/store-paths
      exec flatpak run --user \
        "''${filesystems[@]}" \
        --filesystem=${lib.escapeShellArg "${themeDirectory}:ro"} \
        --env=${lib.escapeShellArg "JASETTE_WALLPAPER_PALETTE=${themeDirectory}/amane.toml"} \
        --env=${lib.escapeShellArg "JASETTE_DATA=${dataDirectory}"} \
        --env=${lib.escapeShellArg "LD_LIBRARY_PATH=${graphicsLibraryPath}"} \
        --env=PATH=${desktopWithLogins}/bin:/app/bin:/usr/bin \
        --env=FONTCONFIG_FILE=/etc/fonts/fonts.conf \
        --env=NOTIFY_IGNORE_PORTAL=1 \
        --env=JASETTE_CONNEXION=${desktopWithLogins}/bin/jasette-connexion.py \
        --no-talk-name=org.mpris.MediaPlayer2.spotify \
        --nosocket=x11 --nosocket=fallback-x11 --unshare=ipc \
        --command=${lib.getExe desktopWithLogins} ${appId} "$@"
    '';
  };
  metadata = pkgs.runCommand "jasette-release-metadata" {} ''
    mkdir -p $out/share/jasette
    cp ${pkgs.writeText "jasette-release.json" (builtins.toJSON sourceInfo)} $out/share/jasette/release.json
    touch $out/share/jasette/message-editing
    touch $out/share/jasette/media-downloads
    touch $out/share/jasette/localized-dates
    touch $out/share/jasette/delivery-status
    touch $out/share/jasette/english-editing
    touch $out/share/jasette/edit-last-message
    touch $out/share/jasette/message-refresh
  '';
in
  pkgs.symlinkJoin {
    name = "jasette-release-${sourceInfo.version}";
    paths = [launcher serverCommand metadata];
    passthru = {inherit server desktopApp bridges sourceInfo;};
  }
