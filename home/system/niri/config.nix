{
  config,
  lib,
  pkgs,
  osConfig,
  scripts,
}: let
  colors = config.lib.stylix.colors;
  inherit
    (import ./commands.nix {inherit lib pkgs osConfig scripts;})
    amane
    tools
    scratch
    lock
    ;
  # Niri resolves letter shortcuts across layouts, but number-row symbols need
  # explicit aliases for the same physical keys on Czech keyboards.
  czechNumberKeys = ["plus" "ecaron" "scaron" "ccaron" "rcaron" "zcaron" "yacute" "aacute" "iacute"];
  numberKeys = i:
    [(toString i)]
    ++ lib.optional (lib.elem "cz" (lib.splitString "," config.var.keyboardLayout))
    (builtins.elemAt czechNumberKeys (i - 1));
in ''
  cursor {
    xcursor-theme "${config.home.pointerCursor.name}"
    xcursor-size ${toString config.home.pointerCursor.size}
  }
  input {
    keyboard {
      xkb {
        layout "${config.var.keyboardLayout}"
        variant "${config.var.keyboardVariant or ""}"
        options "grp:alt_shift_toggle,caps:escape"
      }
      repeat-delay 300
      repeat-rate 50
      numlock
    }
    touchpad {
      tap
      natural-scroll
      click-method "clickfinger"
    }
    focus-follows-mouse max-scroll-amount="0%"
  }

  // Switch events run while locked too, including lid-open without suspend.
  switch-events {
    lid-open { spawn "${amane}" "ipc" "call" "fingerprint-restart"; }
  }

  output "eDP-1" {
    scale 1
    position x=0 y=0
  }
  output "Samsung Electric Company S24A31x 0000000000001" {
    position x=0 y=-1080
  }
  output "AOC U34G2G1 0x00000E06" {
    mode "3440x1440@99.98"
    scale 1
  }

  layout {
    // Show Suzuha's wallpaper, which is placed in the overview backdrop.
    background-color "transparent"
    gaps ${toString config.theme.gaps-out}
    center-focused-column "on-overflow"
    default-column-width { proportion 0.5; }
    preset-column-widths {
      proportion 0.33333
      proportion 0.5
      proportion 0.66667
    }
    focus-ring {
      width ${toString config.theme.border-size}
      active-color "#${colors.base0D}"
      inactive-color "#${colors.base03}"
    }
    border { off; }
  }
  prefer-no-csd
  // Broad, softly textured frost. Applications make their backgrounds
  // translucent while keeping text opaque. Blur strength is global in Niri.
  blur {
    passes 5
    offset 4.0
    noise 0.035
    saturation 1.15
  }
  layer-rule {
    match namespace="^wallpaper$"
    place-within-backdrop true
  }
  layer-rule {
    match namespace="^suzuha-(bar|panels)$"
    background-effect {
      blur true
      xray true
    }
  }
  // Panels supply an animated blur region, so this shared frost stays
  // inside their shapes and leaves the gaps between panels untouched.
  layer-rule {
    match namespace="^amane-tray-menu$"
    geometry-corner-radius 12
    background-effect {
      blur true
      xray true
    }
  }
  screenshot-path "~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png"
  hotkey-overlay { skip-at-startup; }
  ${lib.concatMapStringsSep "\n" (i: ''workspace "${toString i}"'') (lib.range 1 9)}
  workspace "scratch"
  window-rule {
    geometry-corner-radius ${toString config.theme.rounding}
    clip-to-geometry true
  }
  window-rule {
    match app-id=r#"^(foot|footclient|niri-tools|amane|neovide)$"#
    match app-id=r#"^herdr-terminal\."#
    match app-id=r#"^io\.github\.lgse\.Strata(\.FileChooser)?$"#
    background-effect {
      blur true
      xray true
    }
  }
  window-rule {
    match app-id=r#"^(org\.keepassxc\.KeePassXC|keepassxc)$"#
    open-focused false
  }
  ${lib.optionalString (osConfig.networking.hostName == "nixtop") ''
    // Keep the focus ring around Strata without filling its translucent background.
    window-rule {
      match app-id=r#"^io\.github\.lgse\.Strata(\.FileChooser)?$"#
      draw-border-with-background false
    }
    // Quick Unlock uses the Polkit agent; keep KeePassXC's main window tiled.
    window-rule {
      match app-id=r#"^(org\.keepassxc\.KeePassXC|keepassxc)$"#
      exclude app-id=r#"^(org\.keepassxc\.KeePassXC|keepassxc)$"# title=r#"(^KeePassXC\*?$| - KeePassXC$)"#
      open-floating true
      open-focused true
      default-column-width { fixed 600; }
      default-window-height { fixed 360; }
    }
    window-rule {
      match app-id=r#"(?i)^polkit-gnome-authentication-agent-1$"#
      open-floating true
      open-focused true
      default-column-width { fixed 500; }
    }
  ''}
  window-rule {
    match app-id=r#"^(ONLYOFFICE)$"#
    open-focused true
    open-maximized true
    open-maximized-to-edges false
  }
  window-rule {
    match app-id=r#"^(thunderbird)$"#
    open-focused true
    open-maximized true
    open-maximized-to-edges false
  }
  window-rule {
    match app-id=r#"^(thunderbird|Thunderbird|org\.mozilla\.Thunderbird)$"#
    open-focused false
  }
  window-rule {
    match app-id=r#"(?i)^(zen|zen-browser|zen-twilight|app\.zen_browser\.zen)$"#
    exclude title="^Picture-in-Picture$"
    ${lib.optionalString (osConfig.networking.hostName == "nixtop") ''exclude title="^Instagram Reel"''}
    open-maximized true
    open-maximized-to-edges true
  }
  ${lib.optionalString (osConfig.networking.hostName == "nixtop") ''
    window-rule {
      match app-id=r#"(?i)^(zen|zen-browser|zen-twilight|app\.zen_browser\.zen)$"# title="^Instagram Reel"
      open-floating true
      open-maximized false
      open-maximized-to-edges false
      default-column-width { fixed 500; }
      default-window-height { fixed 1000; }
    }
    window-rule {
      match app-id=r#"^net\.jasette\.Jasette\.media$"#
      open-floating true
      open-maximized false
      default-column-width {}
      default-window-height {}
    }
  ''}
  window-rule {
    match app-id=r#"(?i)^(steam|com\.valvesoftware\.Steam)$"#
    match app-id=r#"(?i)^(discord|discordcanary|discordptb|vesktop|com\.discordapp\.Discord|dev\.vencord\.Vesktop)$"#
    default-column-width { proportion 0.75; }
    open-maximized true
    open-maximized-to-edges false
  }
  // Steam's X11 desktop toasts otherwise open in the floating layout's center.
  window-rule {
    match app-id=r#"(?i)^(steam|com\.valvesoftware\.Steam)$"# title=r#"^notificationtoasts_.*_desktop$"#
    open-floating true
    open-focused false
    default-column-width {}
    default-window-height {}
    default-floating-position x=16 y=16 relative-to="bottom-right"
    focus-ring { off; }
    border { off; }
  }
  window-rule {
    match app-id="^niri-tools$"
    open-floating true
    default-column-width { fixed 1000; }
    default-window-height { fixed 700; }
  }

  binds {
    Mod+F1 repeat=false hotkey-overlay-title="Search all shortcuts" { spawn "${lib.getExe tools}" "shortcuts"; }
    Mod+F2 repeat=false hotkey-overlay-title="Search Niri actions" { spawn "${lib.getExe tools}" "actions"; }
    Mod+Alt+F9 repeat=false hotkey-overlay-title="Stop a screencast" { spawn "${lib.getExe tools}" "actions" "--action" "stop-cast"; }
    Mod+X repeat=false hotkey-overlay-title="Power menu" { spawn "${amane}" "ipc" "call" "power"; }
    Mod+Y repeat=false hotkey-overlay-title="Background apps / system tray" { spawn "${amane}" "ipc" "call" "tray"; }
    Mod+Return hotkey-overlay-title="Open terminal" { spawn "${config.home.sessionVariables.TERMINAL}"; }
    Mod+E { spawn "strata"; }
    Mod+T { spawn "${config.programs.zen-browser.package}/bin/zen-twilight"; }
    Mod+D { spawn "amane" "ipc" "call" "launcher" "toggle"; }
    Mod+Space { spawn "amane" "ipc" "call" "launcher" "toggle"; }
    Mod+N { spawn "amane" "ipc" "call" "utility" "toggle" "notifications"; }
    Mod+C { spawn "amane" "ipc" "call" "control" "toggle"; }
    Mod+Comma { spawn "amane" "ipc" "call" "settings"; }
    Mod+Shift+W { spawn "amane" "ipc" "call" "wallpaper" "toggle"; }
    Mod+Shift+P hotkey-overlay-title="Terminal sessions" { spawn "amane" "ipc" "call" "launcher" "${
    if osConfig.networking.hostName == "nixtop"
    then "showHerdr"
    else "showTmux"
  }"; }
    Mod+Escape { spawn "${lib.getExe lock}"; }
    ${lib.optionalString (osConfig.networking.hostName != "nixtop") ''
    Ctrl+B { spawn "${scripts.clipboard-menu}/bin/clipboard-menu"; }
  ''}
    Ctrl+Shift+F repeat=false hotkey-overlay-title="Amane clipboard history" { spawn "${amane}" "ipc" "call" "clipboard"; }

    Mod+Q { close-window; }
    Mod+F { fullscreen-window; }
    Mod+Shift+F { toggle-window-floating; }
    // Mod+Shift+D repeat=false hotkey-overlay-title="Toggle focus mode" { spawn "${amane}" "ipc" "call" "focus"; }
    Mod+S repeat=false hotkey-overlay-title="Toggle scratch workspace" { spawn "${lib.getExe scratch}"; }
    Mod+Shift+S repeat=false hotkey-overlay-title="Send window to scratch" { move-window-to-workspace "scratch" focus=false; }
    Mod+Tab { toggle-overview; }
    Mod+H { focus-column-left; }
    Mod+J { focus-window-down; }
    Mod+K { focus-window-up; }
    Mod+L { focus-column-right; }
    // Monitor focus and column stacking.
    Mod+Shift+H { focus-monitor-previous; }
    Mod+Shift+L { focus-monitor-next; }
    Mod+Shift+J hotkey-overlay-title="Split bottom window into its own column" { expel-window-from-column; }
    Mod+Shift+K hotkey-overlay-title="Add next window to current column" { consume-window-into-column; }
    Mod+Ctrl+Shift+H { move-column-left; }
    Mod+Ctrl+Shift+J { move-window-down; }
    Mod+Ctrl+Shift+K { move-window-up; }
    Mod+Ctrl+Shift+L { move-column-right; }
    Mod+Ctrl+H { focus-monitor-left; }
    Mod+Ctrl+L { focus-monitor-right; }
    Mod+R { switch-preset-column-width; }
    // Niri provides Super+left-drag to move and Super+right-drag to resize.
    Mod+Minus { set-column-width "-10%"; }
    Mod+Equal { set-column-width "+10%"; }
    Mod+Page_Up { focus-workspace-up; }
    Mod+Page_Down { focus-workspace-down; }
    Mod+Shift+Page_Up { move-column-to-workspace-up; }
    Mod+Shift+Page_Down { move-column-to-workspace-down; }
    Mod+Shift+E { quit; }
    Mod+Shift+Slash { show-hotkey-overlay; }
    Print { screenshot; }
    ${lib.optionalString (osConfig.networking.hostName == "nixtop") ''
    Shift+Print repeat=false hotkey-overlay-title="Copy text from selected area (English/Czech)" { spawn "${lib.getExe (pkgs.callPackage ../screenshot-ocr/package.nix {})}"; }
  ''}
    Mod+Print { screenshot-window; }
    Mod+Shift+Print { screenshot-screen; }

    XF86AudioRaiseVolume allow-when-locked=true { spawn "${pkgs.wireplumber}/bin/wpctl" "set-volume" "-l" "1.0" "@DEFAULT_AUDIO_SINK@" "5%+"; }
    XF86AudioLowerVolume allow-when-locked=true { spawn "${pkgs.wireplumber}/bin/wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
    XF86AudioMute allow-when-locked=true { spawn "${pkgs.wireplumber}/bin/wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
    XF86AudioMicMute allow-when-locked=true { spawn "${pkgs.wireplumber}/bin/wpctl" "set-mute" "@DEFAULT_AUDIO_SOURCE@" "toggle"; }
    XF86AudioPlay allow-when-locked=true { spawn "${pkgs.playerctl}/bin/playerctl" "play-pause"; }
    XF86AudioPause allow-when-locked=true { spawn "${pkgs.playerctl}/bin/playerctl" "play-pause"; }
    XF86AudioNext allow-when-locked=true { spawn "${pkgs.playerctl}/bin/playerctl" "next"; }
    XF86AudioPrev allow-when-locked=true { spawn "${pkgs.playerctl}/bin/playerctl" "previous"; }
    XF86AudioStop allow-when-locked=true { spawn "${pkgs.playerctl}/bin/playerctl" "stop"; }
    XF86MonBrightnessUp allow-when-locked=true { spawn "${pkgs.brightnessctl}/bin/brightnessctl" "set" "+5%"; }
    XF86MonBrightnessDown allow-when-locked=true { spawn "${pkgs.brightnessctl}/bin/brightnessctl" "set" "5%-"; }
    ${builtins.readFile ./extra-bindings.kdl}
    ${lib.concatMapStringsSep "\n" (i:
    lib.concatMapStringsSep "\n" (key: ''
      Mod+${key} { focus-workspace "${toString i}"; }
      Mod+Shift+${key} { move-window-to-workspace "${toString i}"; }
      Mod+Ctrl+Shift+${key} { move-column-to-workspace "${toString i}"; }
      Mod+Ctrl+${key} { move-column-to-workspace "${toString i}"; }
      Mod+Alt+${key} { focus-column ${toString i}; }
      Mod+Alt+Shift+${key} { focus-window-in-column ${toString i}; }
      Mod+Alt+Ctrl+${key} { move-column-to-index ${toString i}; }
      Mod+Alt+Ctrl+Shift+${key} { move-workspace-to-index ${toString i}; }
    '') (numberKeys i)) (lib.range 1 9)}
  }
  // Suzuha exports its wallpaper-derived palette; Niri watches for changes.
  include optional=true "${config.home.homeDirectory}/.local/state/amane/niri-colors.kdl"
  include optional=true "${config.home.homeDirectory}/.local/state/amane/niri-cursor.kdl"
  include optional=true "${config.home.homeDirectory}/.local/state/amane/niri-focus-mode.kdl"
''
