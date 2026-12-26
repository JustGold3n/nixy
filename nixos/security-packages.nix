{
  inputs,
  lib,
  pkgs,
  pkgs-unstable,
  ...
}: let
  replacementSource = builtins.readFile "${inputs.nixpkgs}/pkgs/build-support/replace-direct-dependencies.nix";
  rewriteLine = ''echo "s|$oldBasename|$newBasename|g" >> rewrite.sed'';
  replacementHelper = assert lib.hasInfix rewriteLine replacementSource;
    builtins.toFile "replace-direct-dependencies.nix"
    (builtins.replaceStrings [rewriteLine] [
        ''
          ${rewriteLine}
              printf 's|%.32s|%.32s|g\n' "$oldBasename" "$newBasename" >> rewrite.sed
        ''
      ]
      replacementSource);
  # Use the fixed source with the stable toolchain and libraries for ABI compatibility.
  sqliteSource = "${inputs.nixpkgs-unstable}/pkgs/development/libraries/sqlite";
  sqliteFixed = pkgs.callPackage sqliteSource {
    inherit (pkgs-unstable) lib;
  };
  # 3.54.1 also fixes the 32-bit overflow in 3.54.0.
  sqlite32Fixed =
    (pkgs.pkgsi686Linux.callPackage sqliteSource {
      inherit (pkgs-unstable) lib;
    }).overrideAttrs {
      version = "3.54.1";
      src = pkgs.fetchurl {
        url = "https://sqlite.org/2026/sqlite-src-3540100.zip";
        hash = "sha256-OH5/bK1Hl7F4SMB9RT3GYGkXuzVqbP5aOrr9OMJAxxs=";
      };
      docsrc = pkgs.fetchurl {
        url = "https://sqlite.org/2026/sqlite-doc-3540100.zip";
        hash = "sha256-6fY0rCikx7SPXDieSwjAOWVOwUh1EgkrMwzPz9wIFuA=";
      };
    };
  sqliteFixes = [
    {
      oldDependency = pkgs.sqlite;
      newDependency = sqliteFixed;
      outputs = ["bin" "dev" "out"];
    }
    # NVF's Node.js formatters use its own pinned package set.
    {
      oldDependency = inputs.nvf.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.sqlite;
      newDependency = sqliteFixed;
      outputs = ["bin" "dev" "out"];
    }
    {
      oldDependency = pkgs.pkgsi686Linux.sqlite;
      newDependency = sqlite32Fixed;
      outputs = ["out"];
    }
  ];
  fixes =
    builtins.filter (fix: lib.versionOlder fix.oldDependency.version fix.newDependency.version) sqliteFixes
    # Preserve NSS module checksums when updating its SQLite link.
    ++ lib.optional (lib.versionOlder pkgs.sqlite.version sqliteFixed.version) {
      oldDependency = pkgs.nss;
      newDependency = pkgs.nss.override {sqlite = sqliteFixed;};
      outputs = ["out"];
    };
in {
  # Temporary security hotfix: avoid rebuilding SQLite's thousands of consumers.
  # Remove once the pinned packages include these fixes. Keep the .recover advisory.
  # Replace only outputs present in nixtop's runtime closure.
  system.replaceDependencies.replacements =
    lib.concatMap
    ({
      oldDependency,
      newDependency,
      outputs,
    }:
      map (output: {
        oldDependency = oldDependency.${output};
        newDependency = newDependency.${output};
      })
      outputs)
    fixes;

  # Imported only by nixtop. Reuse the pinned package set for applications whose
  # stable versions predate security fixes, without updating the other hosts.
  nixpkgs.overlays = [
    (_final: prev: {
      # Bare store hashes in package metadata must not retain old closures.
      replaceDirectDependencies = prev.callPackage replacementHelper {};

      # CVE-2026-53432 and CVE-2026-53433: fixed in fzf 0.73.1.
      inherit (pkgs-unstable) fzf;

      # These applications otherwise retain Ruby 3.4.11. Ruby 3.4.12 fixes
      # the regexp memory-corruption issues reported by GitLab in October.
      inherit (pkgs-unstable) haiti metasploit whatweb;

      # Preserve the 1.x ABI for older consumers while fixing WAV tag writes.
      taglib_1 = prev.taglib_1.overrideAttrs (old: {
        patches = (old.patches or []) ++ [./packages/taglib/cve-2023-47466.patch];
      });

      # CVE-2026-119741: bound checksum work from a malicious receiver.
      rsync = prev.rsync.overrideAttrs (old: rec {
        version = "3.5.2";
        src = prev.fetchurl {
          url = "https://download.samba.org/pub/rsync/src/rsync-${version}.tar.gz";
          hash = "sha256-oQ1ZGCUlHgcPdMmN89qtGV3vTtgbSi3hYWkCauoz9sg=";
        };
        # Rsync 3.5 enables IDN support by default; the older package's
        # dependency list does not include its headers and library.
        buildInputs = (old.buildInputs or []) ++ [prev.libidn2];
      });
    })
  ];
}
