{
  pkgs,
  configDirectory,
  host ? "nixtop",
  fzf ? pkgs.fzf,
}:
pkgs.writeShellApplication {
  name = "nixy";
  runtimeInputs = [fzf pkgs.git pkgs.coreutils];
  text =
    ''
      # The literal HOME prefix is expanded safely by nixy.sh, without eval.
      # shellcheck disable=SC2016
      config_directory=${pkgs.lib.escapeShellArg configDirectory}
      target_host=${pkgs.lib.escapeShellArg host}
      gh_binary=${pkgs.lib.escapeShellArg "${pkgs.gh}/bin/gh"}
    ''
    + builtins.readFile ./nixy.sh;
}
