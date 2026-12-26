# Zoxide is a cd replacement
{
  config,
  lib,
  ...
}: {
  programs.zoxide = {
    enable = true;
    enableFishIntegration = true;
    # Let zoxide own cd and its completions, including interactive cdi.
    options = lib.optionals ((config.var.hostname or "") == "nixtop") ["--cmd" "cd"];
  };
}
