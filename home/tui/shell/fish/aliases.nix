{
  pkgs,
  lib,
  isNixtop,
}:
{
  # Change default
  vim = "nvim";
  vi = "nvim";
  ls = "eza --icons=always --no-quotes";
  tree = "eza --icons=always --tree --no-quotes";
  mkdir = "mkdir -p";
  nix-shell = "nix-shell --command fish";
  grep = "rg --color=auto";
  diff = "diff --color=auto";
  df = "df -h";

  # Shortcuts
  open = "${pkgs.xdg-utils}/bin/xdg-open";
  zmv = "mmv";

  notes = "nvim ~/Notes/index.md --cmd 'cd ~/notes' -c ':lua Snacks.picker.smart()'";

  # Git
  g = "lazygit";
  ga = "git add";
  gc = "git commit";
  gp = "git push";
  gpl = "git pull";
  gs = "git status";
  gd = "git diff";
  gco = "git checkout";
  gcb = "git checkout -b";
  gbr = "git branch";
  grs = "git reset HEAD~1";
  grh = "git reset --hard HEAD~1";
  gaa = "git add .";
  gcm = "git commit -m";

  # Original binaries
  ocat = "/run/current-system/sw/bin/cat";
  ols = "/run/current-system/sw/bin/ls";
  ocd = "builtin cd";

  # Typos
  clera = "clear";
  celar = "clear";
  claer = "clear";
  sl = "ls";
}
// lib.optionalAttrs isNixtop {
  find = "fd";
  z = "cd";
  zi = "cdi";
}
// lib.optionalAttrs (!isNixtop) {
  cd = "z";
}
