{
  pkgs,
  lib,
  fastLock,
  notificationCodes,
}: ''
  runHook preCheck
  # Nix's build sandbox has no login environment. Fixtures use fake PAM
  # policies, but the locker still needs a current-user identity to test.
  export USER=amane-test-user
  export CARGO_BUILD_JOBS="$NIX_BUILD_CORES"
  ${lib.optionalString fastLock ''
    cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example lock_screen::curtain::tests
  ''}
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example integrations::terminal::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib graphics::image::
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::apps::icons::tests
  ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::notifications::tests -- --test-threads=1
  ${lib.optionalString notificationCodes ''
    cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::notifications::code::tests
  ''}
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib wayland::background_effect::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::pam::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::lock::fingerprint::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::launcher::clipboard::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::launcher::calculator::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::launcher::wallpaper_tests
  FONTCONFIG_FILE=${pkgs.makeFontsConf {
    fontDirectories = [pkgs.rubik];
    impureFontDirectories = [];
    includes = [];
  }} cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::launcher::typography_tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::popups::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example liquid::region::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::power_menu::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::utility::
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::calendar::
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::launcher::results::tests
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example converter::job::
  cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane-example --bin amane-example overlay::control_center::art::tests
  ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib dbus::signal::tests
  ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- ${pkgs.runtimeShell} -c '
    export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
    exec cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib services::bluetooth::tests
  '
  ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- cargo test --offline --release --target ${pkgs.stdenv.hostPlatform.rust.rustcTarget} -p amane --lib tray::tests
  runHook postCheck
''
