{
  pkgs,
  pkgs-unstable,
  inputs,
}: let
  tools = pkgs.callPackage ./packages/nixy-tools {};
  strata = pkgs-unstable.callPackage ./packages/strata {inherit inputs;};
  nixy = import ../home/tui/nixy/package.nix {
    inherit pkgs;
    configDirectory = "$HOME/.config/nixos";
  };
  securedPkgs = pkgs.extend (builtins.head
    (import ./security-packages.nix {
      inherit pkgs pkgs-unstable inputs;
      inherit (pkgs) lib;
    })
    .nixpkgs.overlays);
in {
  herdr-codex-startup = pkgs.runCommand "herdr-codex-startup-tests" {nativeBuildInputs = [pkgs.python3];} ''
    python3 -B ${../home/tui/shell/herdr-start-test.py} ${../home/tui/shell/herdr-start.py}
    touch $out
  '';
  dell-touchpad-firmware =
    pkgs.runCommand "dell-touchpad-firmware-tests" {
      nativeBuildInputs = [pkgs.python3 pkgs.bash pkgs.coreutils pkgs.gnugrep];
    } ''
      python3 -B ${./dell-touchpad-firmware-test.py} ${./dell-touchpad-firmware.sh}
      touch $out
    '';
  jasette-updates = pkgs.runCommand "jasette-update-tests" {nativeBuildInputs = [pkgs.python3];} ''
    cp ${../home/gui/jasette/update.py} update.py
    cp ${../home/gui/jasette/update-test.py} update-test.py
    python3 -B update-test.py
    touch $out
  '';
  dependency-replacement = let
    original = pkgs.runCommand "sqlite-1.0" {} ''mkdir $out; touch $out/original'';
    fixed = pkgs.runCommand "sqlite-2.0" {} ''mkdir $out; touch $out/fixed'';
    storeHash = path: builtins.substring 0 32 (baseNameOf (toString path));
    consumer = pkgs.runCommand "replacement-consumer" {} ''
      mkdir $out
      printf '%s\n' '${original}' > $out/dependency
      printf '%s\n' '${storeHash original}' > $out/dependency-hash
      printf '%.32s\n' "$(basename "$out")" > $out/self-hash
    '';
    replaced = securedPkgs.replaceDependencies {
      drv = consumer;
      replacements = [
        {
          oldDependency = original;
          newDependency = fixed;
        }
      ];
    };
  in
    pkgs.runCommand "dependency-replacement" {} ''
      test "$(cat ${replaced}/dependency)" = '${fixed}'
      test "$(cat ${replaced}/dependency-hash)" = '${storeHash fixed}'
      test "$(cat ${replaced}/self-hash)" = '${storeHash replaced}'
      touch $out
    '';
  taglib-wav =
    pkgs.runCommand "taglib-wav" {
      nativeBuildInputs = [pkgs.stdenv.cc pkgs.pkg-config];
      buildInputs = [securedPkgs.taglib_1 pkgs.zlib];
    } ''
      c++ ${./packages/taglib/wav-test.cpp} $(pkg-config --cflags --libs taglib) -o wav-test
      ./wav-test
      touch $out
    '';
  vulnix-whitelist = let
    python = pkgs.python3.withPackages (_: pkgs.vulnix.propagatedBuildInputs);
  in
    pkgs.runCommand "vulnix-whitelist" {nativeBuildInputs = [python];} ''
      PYTHONPATH=${pkgs.vulnix}/${pkgs.python3.sitePackages} \
        python3 ${./vulnix-whitelist-test.py} ${./vulnix-whitelist.toml}
      touch $out
    '';
  browser-startpage-search = pkgs.runCommand "browser-startpage-search" {nativeBuildInputs = [pkgs.nodejs];} ''
    node ${../home/lib/browser-startpage/search.test.js} ${../home/lib/browser-startpage/search.js}
    touch $out
  '';
  zen-enhancer-settings = pkgs.runCommand "zen-enhancer-settings" {nativeBuildInputs = [pkgs.nodejs];} ''
    node ${../home/gui/zen-browser/enhancer-autoconfig.test.js} ${../home/gui/zen-browser/enhancer-autoconfig.js}
    touch $out
  '';
  zen-reel-popup = pkgs.runCommand "zen-reel-popup" {nativeBuildInputs = [pkgs.nodejs];} ''
    node ${../home/gui/zen-browser/reel-popup.test.js} ${../home/gui/zen-browser/reel-popup.js}
    touch $out
  '';
  zen-foxyproxy-settings = pkgs.runCommand "zen-foxyproxy-settings" {nativeBuildInputs = [pkgs.nodejs];} ''
    node ${../home/gui/zen-browser/foxyproxy-autoconfig.test.js} ${../home/gui/zen-browser/foxyproxy-autoconfig.js}
    touch $out
  '';
  zen-essential-containers = pkgs.runCommand "zen-essential-containers" {nativeBuildInputs = [pkgs.jq];} ''
    jq -n '{
      tabs: ([
        ["chat-old", "https://chatgpt.com/c/old", true],
        ["chat-home", "https://chatgpt.com/?temporary-chat=true", true],
        ["github-old", "https://github.com/NixOS/nixpkgs", true],
        ["github-home", "https://github.com/", false],
        ["youtube", "https://www.youtube.com/watch?v=test", true],
        ["reddit", "https://www.reddit.com/r/nixos/", true],
        ["lookalike", "https://github.com.example.org/", false],
        ["query", "https://example.org/?url=https://chatgpt.com/", false]
      ] | map({zenSyncId: .[0], entries: [{url: .[1]}], index: 1, zenEssential: .[2], userContextId: 0}))
        + [{zenSyncId: "job", zenEssential: false, zenWorkspace: "job-space", userContextId: 0, entries: [{url: "https://example.org/job"}]}],
      spaces: [{uuid: "personal-space", name: "Space", containerTabId: 0}, {uuid: "job-space", name: "VSH", containerTabId: 0}],
      selected: 1
    }' > before.json
    jq -f ${../home/gui/zen-browser/essential-containers.jq} before.json > after.json
    jq -e --slurpfile before before.json '
      [.tabs[] | select(.zenEssential) | .zenSyncId] == ["github-home", "chat-home", "youtube", "reddit"] and
      all(.tabs[] | select(.zenEssential); .pinned and .userContextId == 1 and .zenWorkspace == null and .groupId == null) and
      all(.tabs[] | select(.zenSyncId == "chat-old" or .zenSyncId == "github-old"); .pinned == false and .zenEssential == false and .zenWorkspace == "personal-space") and
      .spaces[0].containerTabId == 1 and
      .spaces[1].name == "Job" and .spaces[1].containerTabId == 2 and
      (.tabs | sort_by(.zenSyncId) | map({entries, index})) == ($before[0].tabs | sort_by(.zenSyncId) | map({entries, index})) and
      .tabs[.selected - 1].zenSyncId == $before[0].tabs[$before[0].selected - 1].zenSyncId and
      .tabs[6:8] == $before[0].tabs[6:8] and
      .tabs[8].userContextId == 2 and .tabs[8].zenWorkspace == "job-space"
    ' after.json
    jq -f ${../home/gui/zen-browser/essential-containers.jq} after.json > twice.json
    cmp after.json twice.json
    jq -n '{tabs: [], spaces: []}' | jq -f ${../home/gui/zen-browser/essential-containers.jq} > new.json
    jq -e '
      [.tabs[].entries[0].title] == ["GitHub", "ChatGPT", "YouTube", "Reddit"] and
      all(.tabs[]; .zenEssential and .pinned and .userContextId == 1) and
      .spaces == []
    ' new.json
    jq -f ${../home/gui/zen-browser/essential-containers.jq} new.json > new-twice.json
    cmp new.json new-twice.json
    touch $out
  '';
  thunderbird-calendar = pkgs.callPackage ./packages/thunderbird-calendar {};
  strata-portal = strata.fileChooserPortal;
  strata-file-manager = strata.fileManagerService;
  rust-tools = tools;
  nixy-arguments = pkgs.runCommand "nixy-arguments" {nativeBuildInputs = [pkgs.git];} ''
    ${tools}/bin/test-nixy ${nixy}/bin/nixy
    touch $out
  '';
  termfilechooser =
    pkgs.runCommand "termfilechooser-regressions" {
      nativeBuildInputs = [pkgs.dbus pkgs.glib];
    } ''
      dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- ${tools}/bin/test-termfilechooser \
        --backend ${pkgs.callPackage ./packages/termfilechooser {}}/libexec/xdg-desktop-portal-termfilechooser
      touch $out
    '';
  loaf-chooser = pkgs.runCommand "loaf-chooser-regressions" {} ''
    ${tools}/bin/test-loaf-chooser ${import ./packages/loaf {inherit inputs pkgs;}}/bin/loaf
    touch $out
  '';
}
