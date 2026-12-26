{
  enableExtraDiagnostics = true;
  enableFormat = true;
  enableTreesitter = true;

  python = {
    enable = true;
    lsp = {
      enable = true;
      servers = ["pyright"];
    };
  };
  rust = {
    enable = true;
    treesitter.enable = true;
    lsp.enable = true;
    format = {
      enable = true;
      type = ["rustfmt"];
    };
    dap = {
      enable = true;
      debugger = ["codelldb"];
    };
    extensions.crates-nvim.enable = true;
  };
  toml.enable = true;
  astro = {
    enable = true;
    treesitter.enable = true;
    lsp = {
      enable = true;
      servers = ["astro-language-server"];
    };
    # nvf includes prettier-plugin-astro with this formatter.
    format = {
      enable = true;
      type = ["prettier"];
    };
  };
  go.enable = true;
  markdown = {
    enable = true;
    format.type = ["prettier"];
    extensions = {
      markview-nvim = {
        enable = true;
        setupOpts = {
          preview = {
            hybrid_modes = ["n"];
          };
        };
      };
    };
    extraDiagnostics.enable = false;
  };
  typescript = {
    enable = true;
    # vtsls preset used instead: ts_ls here misses .tsx filetypes
    lsp.servers = [];
  };
  css.enable = true;
  svelte.enable = true;
  html.enable = true;
  bash.enable = true;
  nix.enable = true;
  lua.enable = true;
}
