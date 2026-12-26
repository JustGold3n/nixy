{
  config,
  lib,
  pkgs,
  ...
}: let
  defaultApps = import ./applications.nix {
    isNixtop = (config.var.hostname or "") == "nixtop";
  };

  mimeMap = import ./types.nix;

  nvim-foot = pkgs.makeDesktopItem {
    name = "nvim-foot";
    desktopName = "Neovim (Foot)";
    exec = ''${pkgs.foot}/bin/foot --title="Neovim Editor" -e nvim %F'';
    terminal = false;
    categories = ["Development" "TextEditor"];
    mimeTypes = mimeMap.code ++ mimeMap.text;
  };

  associations = lib.listToAttrs (
    lib.flatten (
      lib.mapAttrsToList
      (key: map (type: lib.nameValuePair type defaultApps.${key}))
      mimeMap
    )
  );
in {
  home.packages = [nvim-foot];

  xdg = {
    configFile."mimeapps.list".force = true;
    mimeApps = {
      enable = true;
      associations.added = associations;
      defaultApplications = lib.mapAttrs (_: lib.mkForce) associations;
    };

    userDirs = {
      enable = true;
      createDirectories = true;
      desktop = null;
      publicShare = null;
      templates = null;
      extraConfig = {
        NOTES = "${config.home.homeDirectory}/Notes";
        CYBER = "${config.home.homeDirectory}/Cyber";
      };
    };
  };
}
