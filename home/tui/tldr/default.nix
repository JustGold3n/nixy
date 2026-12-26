# TLDR provides simplified, example-based help pages for shell commands
{
  config,
  pkgs,
  inputs,
  ...
}: let
  # Reuse the immutable page source instead of copying it into a second store path.
  installPages =
    if (config.var.hostname or "") == "nixtop"
    then "ln -s"
    else "cp -r";
  tealdeerCache = pkgs.runCommand "tealdeer-tldr-cache" {} ''
    mkdir -p $out/tldr-pages
    for d in ${inputs.tldr-pages-src}/pages ${inputs.tldr-pages-src}/pages.*; do
      [ -d "$d" ] || continue
      ${installPages} "$d" "$out/tldr-pages/$(basename "$d")"
    done
    if [ -d "$out/tldr-pages/pages" ] && [ ! -d "$out/tldr-pages/pages.en" ]; then
      mv "$out/tldr-pages/pages" "$out/tldr-pages/pages.en"
    fi
  '';
in {
  programs = {
    tealdeer = {
      enable = true; # Fast tldr client
      enableAutoUpdates = false;
      settings.directories.cache_dir = "${tealdeerCache}";
    };
    fish.shellAliases."tldr" = "tldr --quiet";
  };
}
