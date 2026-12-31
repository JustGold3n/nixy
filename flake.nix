{
  # https://github.com/anotherhadi/nixy
  description = ''
    Nixy provides a customizable NixOS setup with Niri, the Suzuha desktop shell, and TUIs.
  '';

  inputs = {
    amane = {
      # Suzuha's local patches target this Amane revision.
      url = "github:MystiaFin/amane/0f4092a49227ccf64d82f1123ba0bb50effd9d26";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    codex = {
      # GitHub's latest endpoint excludes prereleases.
      url = "https://github.com/openai/codex/releases/latest/download/codex-package-x86_64-unknown-linux-musl.tar.zst";
      flake = false;
    };
    default-creds = {
      url = "github:anotherhadi/default-creds";
      flake = false;
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium-browser = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    impermanence.url = "github:nix-community/impermanence";
    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    loaf = {
      url = "github:m-uvex/loaf-fm/v0.2.0";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nur = {
      # Later revisions remove anotherhadi's TUIs used by the Home Manager modules.
      url = "github:nix-community/nur/fb96c3469ebca27ad60556fa1b5c96505a803960";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nvf-config = {
      url = "path:./home/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nvf.follows = "nvf";
    };
    nvf.url = "github:notashelf/nvf";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    strata = {
      url = "github:lgse/strata/v1.2.1";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    suzuha = {
      # Keep compatible with the Amane pin and the local patches. Newer Suzuha
      # requires per-app audio APIs that this Amane revision does not provide.
      url = "github:MystiaFin/suzuha/69f4f9c3aee484959528b5178c92a3d80d17e3da";
      flake = false;
    };
    tldr-pages-src = {
      url = "github:tldr-pages/tldr";
      flake = false;
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager";
    };

    # Server
    nixarr.url = "github:nix-media-server/nixarr";
    default-creds-web.url = "github:anotherhadi/default-creds-web";
  };

  outputs = inputs @ {
    nixpkgs,
    nixpkgs-unstable,
    git-hooks,
    ...
  }: let
    system = "x86_64-linux";
    pkgs-unstable = import nixpkgs-unstable {
      inherit system;
      config.allowUnfree = true;
    };
    pkgs = nixpkgs.legacyPackages.${system};
    args = {
      inherit
        inputs
        nixpkgs
        system
        pkgs-unstable
        pkgs
        ;
    };
    merge = nixpkgs.lib.foldl nixpkgs.lib.recursiveUpdate {};
    supportedSystems = ["x86_64-linux" "aarch64-linux"];

    forAllSystems = f:
      nixpkgs.lib.genAttrs supportedSystems
      (system: f system (import nixpkgs {inherit system;}));
  in
    merge [
      (import ./home/tui/nixy/flake.nix args)
      {
        formatter.${system} = pkgs.alejandra;
        packages.${system} = {
          nvim = inputs.nvf-config.packages.${system}.nvim;
          nixy-tools = pkgs.callPackage ./nixos/packages/nixy-tools {};
          strata = pkgs-unstable.callPackage ./nixos/packages/strata {inherit inputs;};
          suzuha = pkgs-unstable.callPackage ./nixos/packages/suzuha {inherit inputs;};
        };
        checks.${system} = import ./nixos/checks.nix {inherit pkgs pkgs-unstable inputs;};
        apps.${system}.nvim =
          inputs.nvf-config.apps.${system}.nvim
          // {meta.description = "Neovim with the repository's NVF configuration";};
        nixosConfigurations = {
          nixtop = import ./hosts/laptop/flake.nix args;
          h-work = import ./hosts/work/flake.nix args;
          jack = import ./hosts/server/flake.nix args;
        };
        devShells = forAllSystems (system: pkgs: {
          default = import ./shell.nix {
            inherit pkgs;
            gitHooksLib = git-hooks.lib.${system};
          };
        });
      }
    ];
}
