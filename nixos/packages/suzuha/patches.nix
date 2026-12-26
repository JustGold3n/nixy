{
  inputs,
  pkgs,
  lib,
  keepawake,
  fastLock,
  wallpaperAccent,
  fontFamily,
  notificationCodes,
  herdrSessions,
}: let
  calendar = pkgs.callPackage ../thunderbird-calendar {};
in ''
  cp -r ${inputs.suzuha}/src cli/template/example/suzuha
  chmod -R u+w cli/template/example/suzuha
  patch -p1 < ${./suzuha-idle.patch}
  patch -p1 < ${./amane-bluetooth.patch}
  cp ${./amane-bluetooth-tests.rs} src/services/bluetooth/tests.rs
  mkdir -p src/dbus/signal
  cp ${./amane-dbus-signal-tests.rs} src/dbus/signal/tests.rs
  patch -p1 < ${./suzuha-auth.patch}
  patch -p1 < ${./suzuha-lock-layout.patch}
  ${lib.optionalString fastLock ''
    patch -p1 < ${./suzuha-fast-lock.patch}
    mkdir -p cli/template/example/suzuha/lock_screen/curtain
    cp ${./suzuha-lock-tests.rs} cli/template/example/suzuha/lock_screen/curtain/tests.rs
  ''}
  mkdir -p src/services/lock
  cp ${./suzuha-fingerprint.rs} src/services/lock/fingerprint.rs
  patch -p1 < ${./suzuha-workspaces.patch}
  patch -p1 < ${./suzuha-shortcuts.patch}
  ${lib.optionalString wallpaperAccent ''
    # Starship, Fish and fzf use bright blue as their shared wallpaper accent.
    patch -p1 < ${./suzuha-terminal-accent.patch}
    mkdir -p cli/template/example/suzuha/integrations/terminal
    cp ${./suzuha-terminal-tests.rs} cli/template/example/suzuha/integrations/terminal/tests.rs
  ''}
  patch -p1 < ${./suzuha-clipboard.patch}
  patch -p1 < ${./suzuha-keepawake.patch}
  patch -p1 < ${./suzuha-calculator.patch}
  cp ${./suzuha-calculator.rs} cli/template/example/suzuha/overlay/launcher/calculator.rs
  substituteInPlace cli/template/example/suzuha/overlay/launcher.rs \
    --replace-fail '@keepawake@' '${lib.getExe keepawake}'
  patch -p1 < ${./suzuha-notifications.patch}
  patch -p1 < ${./suzuha-notification-actions.patch}
  cp ${./amane-notification-activation.rs} src/wayland/activation.rs
  cp ${./amane-notification-tests.rs} src/services/notifications/tests.rs
  substituteInPlace src/services/notifications.rs \
    --replace-fail '@gtkLaunch@' '${pkgs.gtk3}/bin/gtk-launch' \
    --replace-fail '@birdtray@' '${lib.getExe (pkgs.callPackage ../birdtray {})}'
  patch -p1 < ${./suzuha-status.patch}
  cp ${./suzuha-status.rs} cli/template/example/suzuha/bar/status.rs
  patch -p1 < ${./suzuha-battery-care.patch}
  cp ${./suzuha-battery-care.rs} cli/template/example/suzuha/overlay/utility/battery_care.rs
  patch -p1 < ${./suzuha-security.patch}
  mkdir -p cli/template/example/suzuha/converter/job
  cp ${./suzuha-private-dir.rs} cli/template/example/suzuha/converter/job/private_dir.rs
  substituteInPlace cli/template/example/suzuha/converter/job/private_dir.rs \
    --replace-fail '@mktemp@' '${pkgs.coreutils}/bin/mktemp'
  substituteInPlace cli/template/example/suzuha/overlay/launcher/results.rs \
    --replace-fail '@sh@' '${pkgs.runtimeShell}'
  substituteInPlace cli/template/example/suzuha/overlay/control_center/art.rs \
    --replace-fail '@curl@' '${pkgs.curl}/bin/curl'
  patch -p1 < ${./amane-app-icons.patch}
  patch -p1 < ${./suzuha-glass.patch}
  patch -p1 < ${./amane-image-limit.patch}
  patch -p1 < ${./amane-image-tint.patch}
  cp ${./amane-image-tests.rs} src/graphics/image/tests.rs
  patch -p1 < ${./suzuha-wallpaper-focus.patch}
  cp ${./suzuha-wallpaper-tests.rs} cli/template/example/suzuha/overlay/launcher/wallpaper_tests.rs
  mv cli/template/example/suzuha/overlay/utility/calendar.rs cli/template/example/suzuha/overlay/calendar.rs
  patch -p1 < ${./suzuha-calendar.patch}
  patch -p1 < ${./suzuha-calendar-events.patch}
  patch -p1 < ${./suzuha-dynamic-height.patch}
  patch -p1 < ${./suzuha-hardening.patch}
  patch -p1 < ${./suzuha-polish.patch}
  mkdir -p cli/template/example/suzuha/overlay/calendar
  cp ${./suzuha-calendar-events.rs} cli/template/example/suzuha/overlay/calendar/events.rs
  substituteInPlace cli/template/example/suzuha/overlay/calendar/events.rs \
    --replace-fail '@calendarEvents@' '${calendar}/bin/thunderbird-calendar'
  cp ${./amane-background-effect.rs} src/wayland/background_effect.rs
  cp ${./suzuha-glass.rs} cli/template/example/suzuha/glass.rs
  mkdir -p cli/template/example/suzuha/liquid
  cp ${./suzuha-glass-region.rs} cli/template/example/suzuha/liquid/region.rs
  substituteInPlace cli/template/example/suzuha/liquid.rs src/wayland/background_effect.rs \
    --replace-fail '@liquidShader@' '${./suzuha-glass.wgsl}'
  mkdir -p src/services/apps/icons
  cp ${./amane-app-icons-tests.rs} src/services/apps/icons/tests.rs
  cp ${./amane-tray.rs} src/tray.rs
  cp ${./suzuha-tray.rs} cli/template/example/suzuha/bar/tray.rs
  substituteInPlace src/lib.rs --replace-fail 'mod dbus;' 'mod dbus; pub mod tray;'
  substituteInPlace src/dbus.rs --replace-fail 'mod convert;' 'pub(crate) mod convert;'
  substituteInPlace src/services.rs --replace-fail 'mod apps;' 'pub(crate) mod apps;'
  substituteInPlace src/services/apps.rs --replace-fail 'mod icons;' 'pub(crate) mod icons;'
  substituteInPlace cli/template/example/suzuha/main.rs \
    --replace-fail 'drop(Notifications::read());' 'drop(Notifications::read()); drop(amane::tray::Tray::read());' \
    --replace-fail '.lock(lock_screen::view)' '.window_per_monitor(bar::tray::dismiss).window_per_monitor(bar::tray::popup).ipc("tray", bar::tray::ipc).lock(lock_screen::view)'
  substituteInPlace cli/template/example/suzuha/bar.rs \
    --replace-fail 'mod system;' 'mod system; mod status; pub mod tray;' \
    --replace-fail 'system::view(&theme, third)' 'system::view(&theme, third, monitor)'
  substituteInPlace cli/template/example/suzuha/bar/system.rs \
    --replace-fail 'pub fn view(theme: &Theme, width: f32)' 'pub fn view(theme: &Theme, width: f32, monitor: &amane::Monitor)' \
    --replace-fail 'items.push(Box::new(tray(theme)));' 'if let Some(icons) = super::tray::icons(theme, monitor, width) { items.push(Box::new(icons)); } items.push(Box::new(tray(theme)));'
  cp ${./suzuha-clipboard.rs} cli/template/example/suzuha/overlay/launcher/clipboard.rs
  substituteInPlace cli/template/example/suzuha/overlay/launcher/clipboard.rs \
    --replace-fail '@cliphist@' '${pkgs.cliphist}/bin/cliphist' \
    --replace-fail '@wlcopy@' '${pkgs.wl-clipboard}/bin/wl-copy'
  cp ${./suzuha-focus.rs} cli/template/example/suzuha/focus.rs
  cp ${./suzuha-niri-colors.rs} cli/template/example/suzuha/integrations/niri.rs
  cp ${./suzuha-strata.rs} cli/template/example/suzuha/integrations/strata.rs
  substituteInPlace cli/template/example/suzuha/integrations.rs \
    --replace-fail 'mod gtk;' 'mod gtk; mod niri; mod strata;' \
    --replace-fail 'self.written = fingerprint;' 'niri::export(&theme); strata::export(&theme); self.written = fingerprint;'
  substituteInPlace src/services/lock/fingerprint.rs \
    --replace-fail '@pamtester@' '${pkgs.pamtester}/bin/pamtester'
  ${lib.optionalString (fontFamily != null) ''
    patch -p1 < ${./suzuha-typeset.patch}
    substituteInPlace cli/template/example/suzuha/fonts.rs \
      --replace-fail '"@uiFont@"' ${lib.escapeShellArg (builtins.toJSON fontFamily)}
    cp ${./suzuha-typeset-tests.rs} cli/template/example/suzuha/overlay/launcher/typography_tests.rs
  ''}
  ${lib.optionalString notificationCodes ''
    patch -p1 < ${./suzuha-notification-codes.patch}
    cp ${./amane-notification-code.rs} src/services/notifications/code.rs
    substituteInPlace src/services/notifications/code.rs \
      --replace-fail '@wlcopy@' '${pkgs.wl-clipboard}/bin/wl-copy'
  ''}
  ${lib.optionalString herdrSessions ''
    patch -p1 < ${./suzuha-herdr.patch}
    substituteInPlace cli/template/example/suzuha/overlay/launcher/results.rs \
      --replace-fail '@herdr@' '${lib.getExe pkgs.herdr}'
  ''}
  cat >> cli/template/example/Cargo.toml <<'EOF'

  [[bin]]
  name = "amane-example"
  path = "suzuha/main.rs"
  EOF
    substituteInPlace src/services/lock.rs \
      --replace-fail 'const PAM_SERVICE: &str = "login";' 'const PAM_SERVICE: &str = "amane";'
''
