{
  config,
  lib,
  ...
}: {
  imports = [./dell-touchpad-firmware.nix];

  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  # The root update service must be able to read this user-owned repository.
  programs.git = {
    enable = true;
    config.safe.directory = config.var.configDirectory;
  };

  # Kernel, firmware, graphics, libinput, libfprint and media drivers follow NixOS.
  system.autoUpgrade = {
    flake = lib.mkForce "${config.var.configDirectory}#${config.networking.hostName}";
    upgrade = false;
    persistent = true;
    randomizedDelaySec = "30min";
    # Replace the shared flags so unattended updates never commit local work.
    flags = lib.mkForce [
      "--refresh"
      "--flake"
      config.system.autoUpgrade.flake
      "--update-input"
      "nixpkgs"
      "--update-input"
      "nixos-hardware"
    ];
  };

  systemd.services.nixos-upgrade = {
    unitConfig.ConditionACPower = true;
    serviceConfig = {
      Nice = 19;
      IOSchedulingClass = "idle";
    };
  };

  services.fwupd.enable = true;

  systemd.services.fwupd-update = {
    description = "Update device firmware from LVFS";
    wants = ["network-online.target"];
    requires = ["fwupd-refresh.service"];
    after = ["network-online.target" "fwupd-refresh.service"];
    unitConfig.ConditionACPower = true;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${config.services.fwupd.package}/bin/fwupdmgr --assume-yes --no-reboot-check --no-unreported-check update";
      # fwupdmgr returns 2 when no updates are available.
      SuccessExitStatus = [2];
    };
  };

  systemd.timers.fwupd-update = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "04:30";
      RandomizedDelaySec = "30min";
      Persistent = true;
    };
  };

  environment.persistence."/persist".directories = [
    "/var/lib/fwupd"
  ];
}
