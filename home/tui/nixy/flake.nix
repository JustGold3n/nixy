{
  pkgs,
  pkgs-unstable,
  system,
  ...
}: {
  packages.${system}.nixy = import ./package.nix {
    inherit pkgs;
    configDirectory = "$HOME/.config/nixos";
    fzf = pkgs-unstable.fzf;
  };

  homeManagerModules.nixy = {
    imports = [./default.nix];
  };
}
