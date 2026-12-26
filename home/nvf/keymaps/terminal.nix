[
  # Terminal
  {
    key = "<leader>tt";
    mode = "n";
    silent = true;
    action = "<cmd>lua Snacks.terminal.toggle()<cr>";
    desc = "Toggle terminal";
  }
  {
    key = "<leader>tf";
    mode = "n";
    silent = true;
    action = "<cmd>lua Snacks.terminal.toggle(nil, { style = 'float' })<cr>";
    desc = "Toggle terminal (float)";
  }
  {
    key = "<leader>tg";
    mode = "n";
    silent = true;
    action = "<cmd>lua Snacks.lazygit()<cr>";
    desc = "Lazygit";
  }
  {
    key = "<leader>ts";
    mode = "v";
    silent = true;
    action = ":<C-u>SttrTransform<CR>";
    desc = "String Transform";
  }
  {
    key = "<leader>tj";
    mode = "n";
    silent = true;
    action = ":JwtTui<CR>";
    desc = "JWT TUI";
  }
  {
    key = "<leader>tj";
    mode = "v";
    silent = true;
    action = ":<C-u>JwtTuiOpen<CR>";
    desc = "JWT TUI";
  }
]
