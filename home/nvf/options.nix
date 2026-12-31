{
  lib,
  options,
  ...
}: {
  vim = {
    viAlias = false;
    vimAlias = true;
    withNodeJs = true;
    options = {
      autoindent = true;
      smartindent = true;
      shiftwidth = 2;
      foldlevel = 99;
      foldcolumn = "auto:1";
      mouse = "";
      mousemoveevent = false;
      fillchars = "eob:‿,fold: ,foldopen:▼,foldsep:⸽,foldclose:⏵";
      signcolumn = "yes";
      tabstop = 2;
      softtabstop = 2;
      wrap = false;
    };
    globals.navic_silence = true;
    clipboard = {
      enable = true;
      registers = "unnamedplus";
    };
    luaConfigRC.osc52-clipboard = ''
      vim.g.clipboard = {
        name = 'OSC 52',
        copy = {
          ['+'] = require('vim.ui.clipboard.osc52').copy '+',
          ['*'] = require('vim.ui.clipboard.osc52').copy '*',
        },
        paste = {
          ['+'] = require('vim.ui.clipboard.osc52').paste '+',
          ['*'] = require('vim.ui.clipboard.osc52').paste '*',
        },
      }
    '';
    luaConfigRC.wallpaper-theme = lib.nvim.dag.entryAfter ["pluginConfigs"] (builtins.readFile ./wallpaper.lua);
    theme =
      {enable = true;}
      // (
        if options.vim.theme ? themes
        then {
          default = lib.mkForce "catppuccin";
          themes.catppuccin = {
            enable = true;
            setupOpts = {
              flavour = lib.mkForce "mocha";
              transparent_background = lib.mkForce true;
              float.transparent = lib.mkForce true;
            };
          };
          # Keep the integrations NVF enabled by default for the legacy theme.
          catppuccin.integrations = lib.genAttrs [
            "alpha"
            "bufferline"
            "fidget"
            "gitsigns"
            "hop"
            "leap"
            "lsp_saga"
            "navic"
            "noice"
            "notify"
            "nvimtree"
            "telescope"
            "treesitter_context"
            "which_key"
          ] (_: {enable = lib.mkDefault true;});
        }
        else {
          # The standalone flake can still use its older NVF pin.
          name = lib.mkForce "catppuccin";
          style = lib.mkForce "mocha";
          transparent = lib.mkForce true;
        }
      );
  };
}
