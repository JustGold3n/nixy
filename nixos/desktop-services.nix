{pkgs, ...}: {
  services = {
    libinput.enable = true;
    gnome.gnome-keyring.enable = true;
    psd = {
      enable = true;
      resyncTimer = "10m";
    };
    dbus = {
      implementation = "broker";
      packages = with pkgs; [
        gcr
        gnome-settings-daemon
      ];
    };
    gvfs.enable = true;
    upower = {
      enable = true;
      percentageLow = 10;
      percentageCritical = 5;
      percentageAction = 3;
    };
    power-profiles-daemon.enable = true;
    udisks2.enable = true;
  };

  programs.dconf.enable = true;

  xdg.portal = {
    xdgOpenUsePortal = false;
    config = {
      common.default = ["gtk"];
    };

    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
    ];
  };

  security.rtkit.enable = true;
}
