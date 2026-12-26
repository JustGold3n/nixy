[
  # QOL
  {
    key = ">";
    mode = "v";
    silent = true;
    action = ">gv";
    desc = "Indent and keep selection";
  }
  {
    key = "<";
    mode = "v";
    silent = true;
    action = "<gv";
    desc = "Dedent and keep selection";
  }

  # Scroll and center
  {
    key = "<C-d>";
    mode = [
      "n"
      "v"
    ];
    silent = true;
    action = "<C-d>zz";
    desc = "Scroll down and center";
  }
  {
    key = "<C-u>";
    mode = [
      "n"
      "v"
    ];
    silent = true;
    action = "<C-u>zz";
    desc = "Scroll up and center";
  }

  # Move
  {
    key = "<C-h>";
    mode = "n";
    silent = true;
    action = "<C-w>h";
    desc = "Move to left window";
  }
  {
    key = "<C-j>";
    mode = "n";
    silent = true;
    action = "<C-w>j";
    desc = "Move to bottom window";
  }
  {
    key = "<C-k>";
    mode = "n";
    silent = true;
    action = "<C-w>k";
    desc = "Move to top window";
  }
  {
    key = "<C-l>";
    mode = "n";
    silent = true;
    action = "<C-w>l";
    desc = "Move to right window";
  }

  # Save
  {
    key = "<C-s>";
    mode = [
      "n"
      "i"
      "v"
    ];
    silent = true;
    action = "<cmd>w<cr>";
    desc = "Save file";
  }
]
