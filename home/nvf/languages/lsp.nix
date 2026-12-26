{
  pkgs,
  lib,
}: {
  enable = true;
  presets = {
    tailwindcss-language-server = {
      enable = true;
    };
    vtsls = {
      enable = true;
    };
  };
  trouble.enable = true;
  lspSignature.enable = true;
  lspconfig.enable = true;
  formatOnSave = false;
  mappings.format = null;
  inlayHints.enable = true;
  servers.nil.settings.nix.autoArchive = true;
  servers.astro-language-server.before_init = lib.mkForce (lib.generators.mkLuaInline ''
    function(_, config)
      local typescript = config.init_options.typescript
      if not typescript.tsdk or typescript.tsdk == "" then
        local project_sdk = util.get_typescript_server_path(config.root_dir)
        -- Astro needs the JavaScript SDK, which TypeScript 7 no longer ships.
        local has_sdk = project_sdk ~= "" and vim.uv.fs_stat(project_sdk .. "/typescript.js")
        typescript.tsdk = has_sdk and project_sdk
          or "${pkgs.typescript}/lib/node_modules/typescript/lib"
      end
    end
  '');
  servers.rust-analyzer.flags.debounce_text_changes = 100;
  servers.rust-analyzer.settings."rust-analyzer" = {
    cargo = {
      allTargets = true;
      buildScripts.enable = true;
      targetDir = true;
    };
    checkOnSave = true;
    check = {
      allTargets = true;
      command = "clippy";
      workspace = true;
      extraArgs = [
        "--"
        "--no-deps"
        "-Wclippy::all"
        "-Wclippy::pedantic"
        "-Wclippy::nursery"
      ];
    };
    diagnostics = {
      enable = true;
      experimental.enable = true;
      styleLints.enable = true;
    };
    completion = {
      autoimport.enable = true;
      callable.snippets = "fill_arguments";
      fullFunctionSignatures.enable = true;
      postfix.enable = true;
    };
    inlayHints = {
      closureReturnTypeHints.enable = "with_block";
      lifetimeElisionHints.enable = "skip_trivial";
    };
    procMacro.enable = true;
  };
  otter-nvim = {
    enable = true;
    setupOpts = {
      buffers.set_filetype = true;
      lsp = {
        diagnostic_update_event = [
          "BufWritePost"
          "InsertLeave"
        ];
      };
    };
  };
  lspkind.enable = true;
  lspsaga = {
    enable = true;
    setupOpts = {
      ui = {
        code_action = "";
      };
      lightbulb = {
        sign = false;
        virtual_text = true;
      };
      symbol_in_winbar.enable = false;
    };
  };
}
