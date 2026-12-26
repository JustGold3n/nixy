{config, ...}: {
  networking = {
    hostName = config.var.hostname;
    networkmanager.enable = true;
  };

  systemd.services.NetworkManager-wait-online.enable = false;
}
