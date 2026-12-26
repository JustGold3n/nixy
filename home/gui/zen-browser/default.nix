{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  extensions = import ./extensions.nix;
  startpage = "http://127.0.0.1:8888";
in {
  imports = [
    inputs.zen-browser.homeModules.twilight
    ../../lib/browser-startpage
  ];

  config = lib.mkIf ((config.var.hostname or "") == "nixtop") {
    xdg.dataFile."applications/zen-twilight.desktop".source = pkgs.runCommand "zen-twilight.desktop" {} ''
      substitute ${config.programs.zen-browser.package}/share/applications/zen-twilight.desktop "$out" \
        --replace-fail 'Exec=zen-twilight ' 'Exec=${config.programs.zen-browser.package}/bin/zen-twilight '
    '';
    stylix.targets.zen-browser = {
      profileNames = ["default"];
      # Keep the fonts; Suzuha's GTK palette supplies live browser colors.
      enableCss = false;
    };

    programs.zen-browser = {
      enable = true;
      enablePrivateDesktopEntry = true;
      setAsDefaultBrowser = true;

      # Apply selected extension settings without replacing unrelated preferences.
      unwrappedPackage = let
        zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.twilight-unwrapped.override {
          inherit (config.programs.zen-browser) policies enablePrivateDesktopEntry;
        };
      in
        zen.overrideAttrs (old: {
          postInstall =
            (old.postInstall or "")
            + ''
              cat ${./enhancer-autoconfig.js} ${./foxyproxy-autoconfig.js} ${./reel-popup.js} > "$out/lib/${zen.libName}/browser.cfg"
              chmod u+w "$out/lib/${zen.libName}/defaults/pref"
              cat > "$out/lib/${zen.libName}/defaults/pref/enhancer.js" <<'EOF'
              pref("general.config.filename", "browser.cfg");
              pref("general.config.obscure_value", 0);
              pref("general.config.sandbox_enabled", false);
              EOF
            '';
        });

      activationFragments.default = [
        {
          priority = 20;
          requiresLock = true;
          skipSubject = "essential containers";
          text = let
            profilePath = "${config.xdg.configHome}/zen/default";
            updateEssentials = import "${inputs.zen-browser}/hm-module/lib/state-writer.nix" {inherit pkgs lib;};
          in ''
            ${updateEssentials {
              name = "zen-essential-containers";
              logPrefix = "zen-essentials";
              subject = "essential containers";
              skipSubject = "essential containers";
              stateFile = "${profilePath}/zen-sessions.jsonlz4";
              lockFile = "${profilePath}/.parentlock";
              slurpfiles = {};
              jqFilterFile = ./essential-containers.jq;
              preChecks = ''
                [[ -f "$STATE_FILE" ]] || exit 0
              '';
            }}
          '';
        }
        {
          priority = 110;
          requiresLock = true;
          skipSubject = "copy shortcut action";
          text = let
            shortcutsFile = "${config.xdg.configHome}/zen/default/zen-keyboard-shortcuts.json";
          in ''
            if [[ -f ${lib.escapeShellArg shortcutsFile} ]]; then
              shortcuts_tmp="$(${pkgs.coreutils}/bin/mktemp ${lib.escapeShellArg "${shortcutsFile}.XXXXXX"})"
              ${lib.getExe pkgs.jq} '(.shortcuts[] | select(.id == "zen-copy-url")).action = "cmd_copy"' \
                ${lib.escapeShellArg shortcutsFile} > "$shortcuts_tmp"
              ${pkgs.coreutils}/bin/mv "$shortcuts_tmp" ${lib.escapeShellArg shortcutsFile}
            fi
          '';
        }
      ];

      policies =
        (import ./policies.nix {inherit lib startpage;})
        // {
          ExtensionSettings = extensions.settings;
        };

      profiles.default =
        (import ./profile.nix {inherit lib startpage;})
        // {
          extensionButtons = extensions.buttons;
        };
    };

    home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
      directories = [
        ".config/zen"
        ".pki" # NSS database (client certificates)
      ];
    };
  };
}
