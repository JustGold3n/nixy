{
  pkgs,
  lib,
  ...
}: {
  vim = {
    extraPackages = with pkgs; [
      cargo
      clippy
      rustc
    ];

    diagnostics = import ./languages/diagnostics.nix {inherit lib;};
    treesitter = {
      enable = true;
      autotagHtml = true;
      context.enable = true;
      highlight.enable = true;
      textobjects.enable = true;
      grammars = [
        pkgs.vimPlugins.nvim-treesitter.grammarPlugins.http
        pkgs.vimPlugins.nvim-treesitter.grammarPlugins.tsx
      ];
    };
    lsp = import ./languages/lsp.nix {inherit pkgs lib;};
    languages = import ./languages/enabled.nix;
    formatter = {
      conform-nvim = {
        enable = true;
        setupOpts.format_on_save = {
          lsp_format = "fallback";
        };
      };
    };
    debugger.nvim-dap.ui.enable = true;
  };
}
