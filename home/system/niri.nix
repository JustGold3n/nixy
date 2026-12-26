args @ {
  config,
  lib,
  pkgs,
  osConfig,
  scripts,
  ...
}: {
  # Keep desktop package and service definitions at the original merge position.
  config = lib.mkMerge [
    (import ./niri/desktop.nix args)
    (import ./niri/idle.nix args)
    {
      xdg.configFile."niri/config.kdl".text = import ./niri/config.nix {
        inherit config lib pkgs osConfig scripts;
      };
    }
  ];
}
