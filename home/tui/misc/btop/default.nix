{
  config,
  pkgs,
  ...
}: let
  btopPackage =
    if (config.var.hostname or "") == "nixtop"
    then pkgs.btop
    else pkgs.btop.override {cudaSupport = true;};
in {
  programs.btop = {
    enable = true;
    package = btopPackage;
    settings = {
      theme_background = false;
      vim_keys = true;
      shown_boxes = "cpu mem net proc gpu0";
    };
  };

  xdg.desktopEntries.btop = {
    name = "btop++";
    exec = "${pkgs.foot}/bin/foot -e ${btopPackage}/bin/btop";
    comment = "Ressources monitor (btop)";
    categories = ["Settings"];
    terminal = false;
    settings.Keywords = "ressource;ressources;btop;usage;monitoring;cpu;gpu;memory";
  };
}
