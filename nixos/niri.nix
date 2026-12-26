{
  pkgs,
  pkgs-unstable,
  inputs,
  lib,
  ...
}: let
  strata = pkgs-unstable.callPackage ./packages/strata {inherit inputs;};
in {
  programs.niri = {
    enable = true;
    useNautilus = false;
  };
  # Suzuha owns terminal palettes. Disable the system-wide Base16 Fish hook
  # as well as the Home Manager target: either hook resets new terminals.
  stylix.targets.fish.enable = false;
  environment.systemPackages = with pkgs; [
    wl-mirror
    xwayland-satellite
  ];
  environment.variables = {
    NIXOS_OZONE_WL = "1";
    MOZ_ENABLE_WAYLAND = "1";
  };

  # Each unlock attempt uses exactly one method. A password must not wait for
  # the fingerprint module, and fingerprint verification must not ask for a password.
  security.pam.services = {
    amane.fprintAuth = false;
    amane-fingerprint = {
      unixAuth = false;
      fprintAuth = true;
      rules.auth.fprintd.settings = {
        max-tries = 3;
        # The lock screen runs fingerprint PAM independently of password entry
        # and cancels it on unlock, so an idle scan does not need to time out.
        timeout = -1;
      };
    };
  };
  services.upower.enable = true;
  # Answer browser "Show in folder" requests even before Strata is opened.
  services.dbus.packages = [strata.fileManagerService];
  xdg.portal = {
    extraPortals = [strata.fileChooserPortal];
    config.niri."org.freedesktop.impl.portal.FileChooser" = lib.mkForce ["strata" "gtk"];
  };

  fonts.packages = with pkgs; [
    poppins
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only
    material-design-icons
  ];
}
