{
  config,
  lib,
  pkgs,
  ...
}: {
  config = lib.mkIf ((config.var.hostname or "") == "nixtop") {
    home.packages = [(pkgs.callPackage ./package.nix {})];
  };
}
