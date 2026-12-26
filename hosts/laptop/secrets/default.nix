{
  pkgs,
  config,
  lib,
  ...
}: let
  username = config.var.username;
  home = "/home/${username}";
in {
  sops = {
    age.keyFile =
      if config.var.impermanenceEnabled
      then "/persist${home}/.config/sops/age/keys.txt"
      else "${home}/.config/sops/age/keys.txt";
    defaultSopsFile = ./secrets.yaml;
    secrets = {
      login-password-hash = {
        neededForUsers = true;
      };
      ssh-config = {
        owner = username;
        mode = "0600";
        path = "${home}/.ssh/config";
      };
      ssh-github-key = {
        owner = username;
        mode = "0600";
        path = "${home}/.ssh/github";
      };
      keepass = {
        owner = username;
      };
      openai-api-key = {
        owner = username;
        mode = "0600";
      };
    };
  };

  environment.systemPackages = with pkgs; [
    sops
    age
  ];
}
