{
  vim = {
    globals.mapleader = " ";
    keymaps =
      (import ./keymaps/editing.nix)
      ++ (import ./keymaps/terminal.nix)
      ++ (import ./keymaps/interface.nix)
      ++ (import ./keymaps/shell.nix)
      ++ (import ./keymaps/navigation.nix)
      ++ (import ./keymaps/disabled.nix);
  };
}
