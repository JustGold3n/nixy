# My shell configuration
{
  config,
  lib,
  pkgs,
  ...
}: let
  isNixtop = (config.var.hostname or "") == "nixtop";
  programs = config.programs;
  # Generate integrations at build time so opening a terminal only sources them.
  integrations = pkgs.runCommand "fish-integrations" {} ''
    mkdir -p "$out"
    ${lib.getExe programs.fzf.package} --fish > "$out/fzf.fish"
    ${lib.getExe programs.zoxide.package} init fish ${lib.escapeShellArgs programs.zoxide.options} > "$out/zoxide.fish"
    ${lib.getExe programs.starship.package} init fish --print-full-init > "$out/starship.fish"
    ${lib.getExe programs.direnv.package} hook fish > "$out/direnv.fish"
    for script in "$out"/*.fish; do
      ${lib.getExe programs.fish.package} --no-config --no-execute "$script"
    done
  '';
in {
  home.packages = with pkgs; [
    bat
    mmv
    ripgrep
  ];

  home.sessionVariables = {
    COLORTERM = "truecolor";
    MANPAGER = "bat -l man -p";
  };

  programs.fish = {
    enable = true;

    shellAliases = import ./fish/aliases.nix {inherit pkgs lib isNixtop;};

    functions = import ./fish/functions.nix;

    interactiveShellInit = lib.mkMerge [
      (lib.mkIf isNixtop (lib.mkBefore ''
        source ${integrations}/fzf.fish
      ''))
      (builtins.readFile ./fish/interactive.fish)
      (lib.mkIf isNixtop (lib.mkAfter ''
        # Named ANSI colors follow Suzuha's palette in open and new terminals.
        set --global fish_color_normal normal
        set --global fish_color_command brblue
        set --global fish_color_param normal
        set --global fish_color_quote brgreen
        set --global fish_color_redirection brcyan
        set --global fish_color_end brmagenta
        set --global fish_color_error brred
        set --global fish_color_autosuggestion brblack
        set --global fish_color_comment brblack
        set --global fish_color_operator brcyan
        set --global fish_color_escape brcyan
        set --global fish_color_search_match --background=black
        set --global fish_color_selection --background=black
        set --global fish_color_cwd brblue
        set --global fish_color_cwd_root brred
        set --global fish_color_user brgreen
        set --global fish_color_host normal
        set --global fish_color_host_remote brcyan
        set --global fish_color_status brred
        set --global fish_color_cancel --reverse
        set --global fish_color_valid_path --underline
        set --global fish_pager_color_progress brblack
        set --global fish_pager_color_background normal
        set --global fish_pager_color_prefix normal --bold
        set --global fish_pager_color_completion brblack
        set --global fish_pager_color_description brblack
        set --global fish_pager_color_selected_background --background=black
        set --global fish_pager_color_selected_prefix normal --bold
        set --global fish_pager_color_selected_completion normal
        set --global fish_pager_color_selected_description normal
        set --global fish_pager_color_secondary_background normal
        set --global fish_pager_color_secondary_prefix normal --bold
        set --global fish_pager_color_secondary_completion brblack
        set --global fish_pager_color_secondary_description brblack

        source ${integrations}/zoxide.fish
        if test "$TERM" != "dumb"
          source ${integrations}/starship.fish
        end
        if not functions -q __direnv_export_eval
          source ${integrations}/direnv.fish
        end
      ''))
    ];
  };

  programs.fzf.enableFishIntegration = lib.mkIf isNixtop (lib.mkForce false);
  programs.zoxide.enableFishIntegration = lib.mkIf isNixtop (lib.mkForce false);
  programs.starship.enableFishIntegration = lib.mkIf isNixtop (lib.mkForce false);
  programs.direnv.enableFishIntegration = lib.mkIf isNixtop (lib.mkForce false);
}
