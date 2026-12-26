# Shared system defaults. Keep this entry point for existing host imports.
args @ {
  config,
  lib,
  pkgs,
  ...
}: {
  # Compose here to preserve this module's position when list options merge.
  config = lib.mkMerge [
    (import ./networking.nix args)
    (import ./maintenance.nix args)
    (import ./locale.nix args)
    (import ./desktop-services.nix args)
    (import ./base-packages.nix args)
  ];
}
