{
  inputs,
  nixpkgs,
  pkgs-unstable,
  system,
  ...
}:
nixpkgs.lib.nixosSystem {
  modules = [
    {
      nixpkgs.overlays = [
        inputs.nur.overlays.default
      ];
      # Keep kernel build inputs unchanged so cache.nixos.org binaries match.
      boot.kernelPackages = nixpkgs.lib.mkForce nixpkgs.legacyPackages.${system}.linuxPackages;
      _module.args = let
        graphifyPython = pkgs-unstable.python3.override {
          packageOverrides = _final: prev: {
            # Unstable marks the generator broken. Use the stable build-time CLI
            # while keeping the Tree-sitter bindings on Graphify's Python package set.
            tree-sitter-config = prev.tree-sitter-config.override {
              inherit (nixpkgs.legacyPackages.${system}.python3Packages) datamodel-code-generator;
            };
          };
        };
      in {
        inherit inputs;
        pkgs-unstable =
          pkgs-unstable
          // {
            graphify = pkgs-unstable.graphify.override {
              python3 = graphifyPython;
              python3Packages = graphifyPython.pkgs;
            };
          };
      };
    }
    # Dell XPS 9320: Intel CPU/iGPU, laptop power defaults, and SSD maintenance.
    inputs.nixos-hardware.nixosModules.common-cpu-intel
    inputs.nixos-hardware.nixosModules.common-pc-laptop
    inputs.nixos-hardware.nixosModules.common-pc-ssd
    inputs.home-manager.nixosModules.home-manager
    inputs.stylix.nixosModules.stylix
    inputs.sops-nix.nixosModules.sops
    inputs.nix-index-database.nixosModules.default
    inputs.impermanence.nixosModules.impermanence
    inputs.disko.nixosModules.disko
    inputs.lanzaboote.nixosModules.lanzaboote
    # Prepared for root-only impermanence. Migrate /persist to a subvolume
    # and remove the storage declarations in hardware-configuration.nix first.
    # ./disko.nix
    ./configuration.nix
  ];
}
