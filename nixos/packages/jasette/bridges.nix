{
  lib,
  buildGoModule,
  callPackage,
  symlinkJoin,
  zlib,
  src,
  sourceInfo ? builtins.fromJSON (builtins.readFile ./source.json),
}: let
  names = ["wa" "signal" "telegram" "meta" "ig" "discord"];
  packages = lib.genAttrs names (name:
    buildGoModule {
      pname = "jasette-${name}";
      inherit (sourceInfo) version;
      inherit src;
      modRoot = "pont-${name}";
      vendorHash = sourceInfo.bridgeVendorHashes.${name} or lib.fakeHash;
      env.CGO_ENABLED =
        if name == "signal"
        then "1"
        else "0";
      buildInputs = lib.optionals (name == "signal") [
        (callPackage ./signal-ffi.nix {})
        zlib
      ];
      patches = [./editing-bridges.patch] ++ lib.optional (name == "ig") ./instagram-refresh.patch;
      postPatch =
        ''
          cp ${./editing-common.go} pont-${name}/editing_common.go
          cp ${./editing-common-test.go} pont-${name}/editing_common_test.go
          cp ${./editing + "/${name}.go"} pont-${name}/editing.go
        ''
        + lib.optionalString (name == "discord") ''
          cp ${./editing/discord-test.go} pont-discord/editing_test.go
        ''
        + lib.optionalString (name == "ig") ''
          cp ${./editing/ig-test.go} pont-ig/editing_test.go
        '';
      subPackages = ["."];
      ldflags = ["-s" "-w"];
      postInstall = ''
        mv $out/bin/pont-${name} $out/bin/jasette-${name}
      '';
      meta = {
        description = "Jasette ${name} bridge with message editing";
        license = lib.licenses.agpl3Plus;
        mainProgram = "jasette-${name}";
        platforms = lib.platforms.linux;
      };
    });
in
  symlinkJoin {
    name = "jasette-bridges-${sourceInfo.version}";
    paths = builtins.attrValues packages;
    passthru = {inherit packages;};
  }
