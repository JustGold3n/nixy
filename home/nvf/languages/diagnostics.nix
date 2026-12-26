{lib}: {
  enable = true;
  config = {
    signs = {
      text = lib.generators.mkLuaInline ''
        {
          [vim.diagnostic.severity.ERROR] = " ",
          [vim.diagnostic.severity.WARN] = " ",
          [vim.diagnostic.severity.HINT] = " ",
          [vim.diagnostic.severity.INFO] = " ",
        }
      '';
    };
    severity_sort = true;
    underline = true;
    update_in_insert = true;
    virtual_text.source = "if_many";
    virtual_lines.current_line = true;
    float.source = true;
  };
  nvim-lint = {
    enable = true;
  };
}
