{
  lib,
  rustPlatform,
  pkg-config,
  alsa-lib,
  fontconfig,
  libxkbcommon,
  wayland,
  libxcb,
  libGL,
  vulkan-loader,
  src,
  sourceInfo ? builtins.fromJSON (builtins.readFile ./source.json),
}:
rustPlatform.buildRustPackage {
  pname = "jasette-desktop";
  inherit (sourceInfo) version;
  inherit src;
  inherit (sourceInfo) cargoHash;
  nativeBuildInputs = [pkg-config];
  buildInputs = [alsa-lib fontconfig libxkbcommon wayland libxcb];
  patches = [./wallpaper.patch ./media.patch ./composer.patch ./editing.patch ./downloads.patch ./dates.patch ./delivery-status.patch ./english.patch ./message-refresh.patch];
  postPatch = ''
    cp ${./wallpaper.rs} src/wallpaper.rs
    cp ${./media.rs} src/media.rs
    cp ${./editing.rs} src/editing.rs
    cp ${./bridge-errors.rs} src/bridge_errors.rs
    cp ${./downloads.rs} src/downloads.rs
    cp ${./downloads-ui.rs} src/downloads_ui.rs
    # Filled controls need a darker accent than links and focus indicators.
    sed -i 's/\.bg(th()\.accent)/.bg(crate::accent_fond())/g' src/*.rs
    # Upstream redirects Cargo to .cache/target; Nix's install hook uses target.
    substituteInPlace .cargo/config.toml \
      --replace-fail 'target-dir = ".cache/target"' 'target-dir = "target"'
    # Let the compositor round the visible frame, without a second inset frame.
    substituteInPlace src/main.rs \
      --replace-fail 'window_decorations: Some(gpui::WindowDecorations::Client)' \
                     'window_decorations: Some(gpui::WindowDecorations::Server)'
    # Keep desktop alerts quiet while Jasette is focused, including other chats.
    substituteInPlace src/main.rs \
      --replace-fail 'if !self.reglages.notifications || self.privee(&m.conv) {' \
                     'if self.active || !self.reglages.notifications || self.privee(&m.conv) {'
    # Keep restricted services' native reactions, such as GroupMe's single like.
    substituteInPlace src/main.rs \
      --replace-fail 'const REACTIONS_RAPIDES: [&str; 6] = ["❤️",' \
                     'const REACTIONS_RAPIDES: [&str; 6] = ["💛",' \
      --replace-fail 'REACTIONS_RAPIDES.iter().enumerate().filter(|(_, e)| permises.is_none_or(|p| p.contains(e)))' \
                     'permises.unwrap_or(&REACTIONS_RAPIDES).iter().enumerate()'
  '';
  preBuild = ''
    rustc --edition 2024 --test src/wallpaper.rs -o wallpaper-tests
    ./wallpaper-tests
    rustc --edition 2024 --test src/media.rs -o media-tests
    ./media-tests
    rustc --edition 2024 --test src/editing.rs -o editing-tests
    ./editing-tests
    rustc --edition 2024 --test src/bridge_errors.rs -o bridge-errors-tests
    ./bridge-errors-tests
    rustc --edition 2024 --test src/downloads.rs -o downloads-tests
    ./downloads-tests
  '';
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [wayland libxkbcommon libGL vulkan-loader]} $out/bin/jasette
  '';
  # Test the palette above; verify the window and glass in the compositor.
  doCheck = false;
  meta = {
    description = "Jasette desktop with wallpaper-colored dark glass and rounded windows";
    homepage = "https://github.com/jguernon/jasette";
    license = lib.licenses.agpl3Plus;
    mainProgram = "jasette";
    platforms = lib.platforms.linux;
  };
}
