# Vulnix scans the Nix store against the NVD CVE feed to find packages with
# known vulnerabilities.
{
  config,
  lib,
  pkgs,
  ...
}: {
  environment.systemPackages = [pkgs.vulnix];

  users.groups.vulnix = {};
  users.users.vulnix = {
    isSystemUser = true;
    group = "vulnix";
  };

  systemd.services.vulnix-scan = {
    description = "Scan the system closure for known vulnerabilities (vulnix)";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path = [config.nix.package];
    environment.XDG_CACHE_HOME = "/var/cache/vulnix";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.vulnix}/bin/vulnix --system --closure --cache-dir /var/cache/vulnix --whitelist ${./vulnix-whitelist.toml}";
      User = "vulnix";
      Group = "vulnix";
      CacheDirectory = "vulnix";
      CacheDirectoryMode = "0700";
      # Exit 2 means either findings OR a scanner error. Keep both visible as
      # failures; accepting it as success could silently hide a broken scanner.
      TimeoutStartSec = "30min";
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      InaccessiblePaths = ["-/persist" "-/run/secrets" "-/run/secrets.d" "-/run/secrets-for-users" "-/run/secrets-for-users.d"];
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictSUIDSGID = true;
      RestrictNamespaces = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      LockPersonality = true;
      CapabilityBoundingSet = "";
      UMask = "0077";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
  };

  systemd.timers.vulnix-scan = {
    description = "Daily vulnix scan";
    wantedBy = ["timers.target"];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };

  environment.persistence."/persist" = lib.mkIf (config.var.impermanenceEnabled or false) {
    directories = [
      {
        directory = "/var/cache/vulnix";
        user = "vulnix";
        group = "vulnix";
        mode = "0700";
      }
    ];
  };
}
