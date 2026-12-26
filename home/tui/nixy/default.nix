# Nixy: a searchable workstation menu and scriptable maintenance commands.
{
  config,
  lib,
  pkgs,
  osConfig ? {},
  ...
}: let
  package = import ./package.nix {
    inherit pkgs;
    inherit (config.programs.nixy) configDirectory host;
  };
in {
  options.programs.nixy = {
    enable = lib.mkEnableOption "nixy";
    configDirectory = lib.mkOption {
      type = lib.types.str;
      default = "$HOME/.config/nixos";
      description = "Path to the NixOS configuration directory";
    };
    host = lib.mkOption {
      type = lib.types.str;
      default = osConfig.networking.hostName or "nixtop";
      description = "Default NixOS flake output to build and activate";
    };
  };

  config = lib.mkIf config.programs.nixy.enable {
    home.packages = [package];
    xdg.configFile."fish/completions/nixy.fish".source = ./nixy.fish;
    xdg.desktopEntries.nixy = {
      name = "Nixy";
      comment = "System maintenance, desktop controls and laptop status";
      exec = "${package}/bin/nixy";
      terminal = true;
      icon = "preferences-system";
      categories = ["System" "Settings"];
    };
  };
}
