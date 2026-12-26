{
  config,
  lib,
  pkgs,
  ...
}: let
  isNixtop = (config.var.hostname or "") == "nixtop";
in {
  environment = {
    variables = {
      PASSWORD_STORE_DIR = "$HOME/.local/share/password-store";
    };
    # Enable Fish autocompletion for system packages (systemd, etc.).
    pathsToLink = ["/share/fish"];
    systemPackages = with pkgs;
      [
        bc
        comma
        curl
        fd
        file
        gcc
        git-ignore
        gnupg
        jpegoptim
        openssl
        optipng
        p7zip
        pfetch
        unrar
        unzip
        vim
        wget
        xdg-utils
        zip
      ]
      # Home Manager already selects btop and unstable Go on nixtop.
      ++ lib.optionals (!isNixtop) [btop go];
  };
}
