# Secure Boot via lanzaboote (signed systemd-boot + unified kernel images)
#
# One-time setup requires approval before key creation, activation, enrollment,
# and reboot. Install and verify signed boot files before changing firmware keys.
# See ../docs/secure-boot.md for the setup and recovery steps.
{
  pkgs,
  lib,
  ...
}: {
  boot = {
    loader = {
      efi.canTouchEfiVariables = true;
      systemd-boot = {
        enable = lib.mkForce false;
        consoleMode = "auto";
        configurationLimit = 8;
      };
    };

    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      # Keep key creation and firmware enrollment as explicit, approved steps.
      autoGenerateKeys.enable = false;
      autoEnrollKeys.enable = false;
    };

    tmp.cleanOnBoot = true;
    kernelPackages = pkgs.linuxPackages; # _latest, _zen, _hardened, _rt, _rt_latest, etc.

    # Silent boot
    kernelParams = [
      "quiet"
      "splash"
      "rd.systemd.show_status=false"
      "rd.udev.log_level=3"
      "udev.log_priority=3"
    ];
    consoleLogLevel = 0;
    initrd.verbose = false;
  };

  environment.systemPackages = [pkgs.sbctl];

  # To avoid systemd services hanging on shutdown
  systemd.settings.Manager = {
    DefaultTimeoutStopSec = "10s";
  };

  environment.persistence."/persist".directories = [
    {
      directory = "/var/lib/sbctl";
      mode = "0700";
    }
  ];
}
