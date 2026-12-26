{config, ...}: {
  system.autoUpgrade = {
    enable = config.var.autoUpgrade;
    dates = "04:00";
    flake = config.var.configDirectory;
    flags = [
      "--update-input"
      "nixpkgs"
      "--commit-lock-file"
    ];
    allowReboot = false;
  };

  # Faster rebuilding
  documentation = {
    doc.enable = false;
    dev.enable = false;
    info.enable = false;
    nixos.enable = false;
  };
}
