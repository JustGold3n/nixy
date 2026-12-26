{
  inputs,
  pkgs,
  lib,
  fastLock ? true,
  wallpaperAccent ? true,
  # A null family keeps upstream typography on other hosts.
  fontFamily ? "Rubik",
  notificationCodes ? true,
  herdrSessions ? true,
  ...
}: let
  amane = inputs.amane.packages.${pkgs.stdenv.hostPlatform.system}.default;
  keepawake = pkgs.callPackage ../keepawake {};
  lockFile =
    if herdrSessions
    then
      pkgs.writeText "Cargo.lock" (builtins.replaceStrings
        ["name = \"amane-example\"\nversion = \"0.1.0\"\ndependencies = [\n \"amane\","]
        ["name = \"amane-example\"\nversion = \"0.1.0\"\ndependencies = [\n \"amane\",\n \"serde_json\","]
        (builtins.readFile ./Cargo.lock))
    else ./Cargo.lock;
in
  amane.overrideAttrs (old: {
    pname = "suzuha";
    version = "0-unstable-${inputs.suzuha.shortRev or "dirty"}";
    __intentionallyOverridingVersion = true;

    # Keep the audited versions; the launcher reuses Amane's existing JSON crate.
    cargoDeps = pkgs.rustPlatform.importCargoLock {
      inherit lockFile;
    };

    # Build Suzuha as Amane's example workspace member. This reuses the exact
    # library, with the audited dependency lock above, without network access
    # or a compilation step at login.
    postPatch =
      (old.postPatch or "")
      + ''
        cp ${lockFile} Cargo.lock
      ''
      + (import ./patches.nix {
        inherit inputs pkgs lib keepawake fastLock wallpaperAccent fontFamily notificationCodes herdrSessions;
      });
    cargoBuildFlags = ["-p" "amane-cli" "-p" "amane-example"];
    # These authentication tests use isolated PAM fixtures, not a compositor or
    # real credentials. Cover cancellation, concurrent methods and stale results.
    doCheck = true;
    checkPhase = import ./checks.nix {inherit pkgs lib fastLock notificationCodes;};
    postInstall =
      (old.postInstall or "")
      + ''
        mv $out/bin/amane-example $out/bin/suzuha
      '';
    postFixup =
      (old.postFixup or "")
      + ''
        wrapProgram $out/bin/suzuha \
          --prefix PATH : ${lib.makeBinPath (with pkgs;
          [
            brightnessctl
            cava
            curl
            dconf
            ffmpeg
            foot
            imagemagick
            libnotify
            networkmanager
            niri
            pipewire
            procps
            pulseaudio
            systemd
            wf-recorder
            xdg-utils
          ]
          ++ [
            (
              if herdrSessions
              then pkgs.herdr
              else pkgs.tmux
            )
          ])} \
          --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath (with pkgs; [vulkan-loader wayland])}
      '';
    meta =
      (old.meta or {})
      // {
        description = "Suzuha desktop shell for Niri, built with Amane";
        homepage = "https://github.com/MystiaFin/suzuha";
        mainProgram = "suzuha";
      };
  })
