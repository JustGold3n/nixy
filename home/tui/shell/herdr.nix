{
  config,
  inputs,
  lib,
  osConfig,
  pkgs,
  pkgs-unstable,
  ...
}: let
  herdrClient = pkgs-unstable.herdr.overrideAttrs (old: {
    patches = (old.patches or []) ++ [./herdr-client.patch];
  });
  # Foot sends the Czech number-row symbols where Herdr expects digits.
  czechNumberOverrides = lib.optionals (lib.elem "cz" (lib.splitString "," config.var.keyboardLayout)) (
    lib.imap1 (i: key: ''--override=text-bindings.\x1b[${toString (48 + i)};7u=Control+Alt+${key}'')
    ["plus" "ecaron" "scaron" "ccaron" "rcaron" "zcaron" "yacute" "aacute" "iacute"]
  );
  terminal = pkgs.writeShellApplication {
    name = "herdr-terminal";
    runtimeInputs = [config.programs.foot.package osConfig.programs.niri.package pkgs.jq pkgs.python3 pkgs.util-linux];
    text = ''
      session=default
      if [[ $# == 5 && $1 == -- && ''${2##*/} == herdr && $3 == session && $4 == attach ]]; then
        # Suzuha invokes the configured terminal with this command for saved sessions.
        session=$5
      elif (( $# > 0 )); then
        exec foot "$@"
      fi

      if [[ ! $session =~ ^[a-zA-Z0-9._-]+$ ]]; then
        echo "Invalid Herdr session name: $session" >&2
        exit 1
      fi

      app_id="herdr-terminal.$session"
      foot_command=(foot --app-id "$app_id" --override=key-bindings.spawn-terminal=none
        ${lib.escapeShellArgs czechNumberOverrides}
        -- ${lib.getExe herdrClient} --session "$session")
      export HERDR_FOOT_PREFIX=1
      unset HERDR_START_WORKSPACE
      if (( $# == 0 )); then
        exec python3 ${./herdr-start.py} --terminal ${lib.getExe pkgs-unstable.herdr} "''${foot_command[@]}"
      fi

      if [[ -n ''${NIRI_SOCKET:-} ]] &&
        window=$(niri msg --json windows | jq -r --arg app_id "$app_id" \
          'first(.[] | select(.app_id == $app_id) | .id) // empty') &&
        [[ -n $window ]] && niri msg action focus-window --id "$window"; then
        exit 0
      fi

      # Keep the lock in flock so it is released when the Foot window closes,
      # even if Herdr's server and panes continue running.
      display=''${WAYLAND_DISPLAY:-wayland-0}
      flock --nonblock --close --conflict-exit-code 75 \
        "''${XDG_RUNTIME_DIR:?}/$app_id.''${display##*/}.lock" \
        "''${foot_command[@]}" || [[ $? == 75 ]]
    '';
  };
  footLauncher = pkgs.writeShellScriptBin "foot" ''
    exec ${lib.getExe terminal} "$@"
  '';
  codex = pkgs.callPackage ../../../nixos/packages/codex {inherit inputs;};
  startup = pkgs.writeShellApplication {
    name = "herdr-codex-start";
    runtimeInputs = [pkgs-unstable.herdr codex pkgs.python3];
    text = ''
      exec python3 ${./herdr-start.py} ${lib.getExe pkgs-unstable.herdr} \
        ${lib.escapeShellArg "${config.home.homeDirectory}/.config/nixos"}
    '';
  };
  settings = {
    onboarding = false;
    keys = {
      # The Foot client also enters prefix mode on a Ctrl+Alt tap.
      prefix = "ctrl+alt+space";
      focus_pane_left = ["prefix+h" "ctrl+alt+h" "ctrl+alt+left"];
      focus_pane_down = ["prefix+j" "ctrl+alt+j" "ctrl+alt+down"];
      focus_pane_up = ["prefix+k" "ctrl+alt+k" "ctrl+alt+up"];
      focus_pane_right = ["prefix+l" "ctrl+alt+l" "ctrl+alt+right"];
      previous_workspace = ["prefix+i" "ctrl+alt+i"];
      next_workspace = ["prefix+u" "ctrl+alt+u"];
      switch_workspace = "ctrl+alt+1..9";
      workspace_picker = ["prefix+w" "ctrl+alt+o"];
      new_tab = ["prefix+c" "ctrl+t"];
      new_workspace = ["prefix+shift+n" "ctrl+shift+n"];
      previous_tab = ["prefix+p" "ctrl+shift+tab"];
      next_tab = ["prefix+n" "ctrl+tab"];
      close_tab = ["prefix+shift+x" "ctrl+q"];
      zoom = ["prefix+z" "ctrl+alt+f"];
      resize_mode = ["prefix+r" "ctrl+alt+r"];
    };
    terminal = {
      default_shell = lib.getExe config.programs.fish.package;
      new_cwd = "home";
    };
    # ANSI colors follow Suzuha's live terminal palette without a second theme file.
    theme = {
      name = "terminal";
      custom = {
        panel_bg = "reset";
        sidebar_bg = "reset";
        active_row_bg = "black";
        selection_bg = "black";
        surface0 = "black";
        surface1 = "darkgray";
        surface_dim = "black";
        overlay0 = "darkgray";
        overlay1 = "gray";
        text = "reset";
        subtext0 = "gray";
        accent = "lightblue";
        mauve = "lightmagenta";
        green = "lightgreen";
        yellow = "lightyellow";
        red = "lightred";
        blue = "lightblue";
        teal = "lightcyan";
        peach = "lightyellow";
      };
    };
    ui = {
      prompt_new_tab_name = false;
      tab_bar_position = "bottom";
      tab_bar_right = [
        {type = "hostname";}
        {
          type = "datetime";
          format = "%Y-%m-%d %H:%M";
        }
      ];
    };
    update.version_check = false;
    session.resume_agents_on_restore = true;
  };
in {
  config = lib.mkIf ((config.var.hostname or "") == "nixtop") {
    home.packages = [pkgs-unstable.herdr terminal (lib.hiPrio footLauncher)];
    home.sessionVariables.TERMINAL = lib.getExe terminal;
    xdg.desktopEntries.foot = {
      name = "Terminal";
      exec = lib.getExe terminal;
      icon = "foot";
      categories = ["System" "TerminalEmulator"];
      settings.Keywords = "shell;prompt;command;herdr;foot;";
    };
    xdg.configFile."herdr/config.toml".source = (pkgs.formats.toml {}).generate "herdr-config.toml" settings;

    home.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
      directories = [".config/herdr" ".codex"];
    };

    systemd.user.services.herdr-codex = {
      Unit = {
        Description = "Prepare the NixOS Codex workspace in Herdr";
        After = ["graphical-session.target"];
        PartOf = ["graphical-session.target"];
      };
      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = lib.getExe startup;
        TimeoutStartSec = 90;
        Restart = "on-failure";
        RestartSec = 5;
        # Reconfiguring this setup service must leave live terminals running.
        KillMode = "process";
      };
      Install.WantedBy = ["graphical-session.target"];
    };
  };
}
