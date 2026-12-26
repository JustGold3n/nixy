{
  config,
  lib,
  modulesPath,
  ...
}: {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = ["xhci_pci" "thunderbolt" "nvme"];
  boot.initrd.kernelModules = [];
  boot.kernelModules = ["kvm-intel"];
  boot.extraModulePackages = [];

  # Current disk-backed layout. Remove these storage declarations when
  # enabling the prepared impermanence layout in disko.nix.
  fileSystems."/" = {
    device = "/dev/mapper/luks-a8791708-eebd-4b9b-84e5-ff7a215b217a";
    fsType = "btrfs";
  };

  boot.initrd.luks.devices."luks-a8791708-eebd-4b9b-84e5-ff7a215b217a".device = "/dev/disk/by-uuid/a8791708-eebd-4b9b-84e5-ff7a215b217a";

  fileSystems."/nix" = {
    device = "/dev/mapper/luks-a8791708-eebd-4b9b-84e5-ff7a215b217a";
    fsType = "btrfs";
    options = ["subvol=nix"];
  };

  fileSystems."/home" = {
    device = "/dev/mapper/luks-a8791708-eebd-4b9b-84e5-ff7a215b217a";
    fsType = "btrfs";
    options = ["subvol=home"];
    neededForBoot = true;
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/1E98-2D28";
    fsType = "vfat";
    options = ["fmask=0077" "dmask=0077"];
  };

  # Swap is managed in ../../nixos/laptop-memory.nix.

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  # Raptor Lake uses the modern media driver; omit legacy Intel VA-API/OpenCL.
  hardware.intelgpu.vaapiDriver = "intel-media-driver";
  services.xserver.videoDrivers = ["modesetting"];
}
