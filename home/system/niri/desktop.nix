{
  lib,
  pkgs,
  osConfig,
  scripts,
  ...
}: let
  inherit
    (import ./commands.nix {inherit lib pkgs osConfig scripts;})
    niri
    amane
    lock
    keepawake
    ;
in {
  home.packages = with pkgs; [
    keepawake
    brightnessctl
    playerctl
    papirus-icon-theme
    adw-gtk3
    qt6.qtwayland
    libsForQt5.qt5.qtwayland
  ];
  qt.enable = true;
  gtk = {
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
  };
  home.sessionVariables = {
    QT_QPA_PLATFORM = "wayland;xcb";
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    QT_STYLE_OVERRIDE = lib.mkForce "Fusion";
    XDG_ICON_DIR = "${pkgs.papirus-icon-theme}/share/icons/Papirus";
  };

  services.polkit-gnome = {
    enable = true;
    package =
      if osConfig.networking.hostName == "nixtop"
      then pkgs.callPackage ../../../nixos/packages/polkit-gnome {}
      else pkgs.polkit_gnome;
  };
  xdg.desktopEntries = {
    lock = {
      name = "Lock Screen";
      exec = lib.getExe lock;
      icon = "system-lock-screen";
      categories = ["System"];
    };
    logout = {
      name = "Logout";
      exec = "${niri}/bin/niri msg action quit";
      icon = "system-log-out";
      categories = ["System"];
    };
    suzuha-settings = {
      name = "Desktop Settings";
      exec = "amane ipc call settings";
      icon = "preferences-system";
      categories = ["Settings"];
    };
    amane-clipboard = {
      name =
        if osConfig.networking.hostName == "nixtop"
        then "Clipboard History"
        else "Amane Clipboard History";
      exec = "${amane} ipc call clipboard";
      icon = "edit-paste-symbolic";
      categories = ["Utility"];
      comment = "Search and restore clipboard history";
      settings.Keywords = "clipboard;history;paste;cliphist;";
    };
  };
}
