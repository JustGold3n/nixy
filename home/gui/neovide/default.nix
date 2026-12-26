{
  config,
  lib,
  ...
}:
lib.mkIf ((config.var.hostname or "") == "nixtop") {
  programs.neovide = {
    enable = true;
    settings.neovim-bin = "${config.programs.nvf.finalPackage}/bin/nvim";
  };

  programs.nvf.settings.vim.globals = {
    neovide_opacity = 0.68;
    neovide_normal_opacity = 1.0;
  };
}
