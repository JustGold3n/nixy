{pkgs, ...}: let
  # Dell labels this firmware version A04 on Linux and A05 on Windows.
  # https://www.dell.com/support/home/en-us/drivers/driversdetails?driverid=036dj
  firmware = pkgs.stdenvNoCC.mkDerivation {
    pname = "dell-touchpad-firmware";
    version = "2023.12.13.946";
    src = pkgs.fetchurl {
      urls = [
        "https://downloads.dell.com/FOLDER11077717M/1/FW2023-12-13_LINUX.zip"
        "https://dl.dell.com/FOLDER11077717M/1/FW2023-12-13_LINUX.zip"
      ];
      hash = "sha256-BJHdRDX2iAvLKPW2V9Aig7kI9cUKYvdp1oTdBfdPVak=";
    };
    sourceRoot = ".";
    nativeBuildInputs = [pkgs.unzip pkgs.autoPatchelfHook];
    buildInputs = [pkgs.stdenv.cc.cc.lib pkgs.systemd];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 Update-ath8124_tributo-82023-12-13-946-RDP2-E1.AppImage \
        "$out/bin/dell-touchpad-firmware"
      runHook postInstall
    '';
    meta = {
      description = "Dell XPS 9320 Aito touchpad firmware updater";
      license = pkgs.lib.licenses.unfree;
      platforms = ["x86_64-linux"];
    };
  };
  update = pkgs.writeShellApplication {
    name = "update-dell-touchpad-firmware";
    runtimeInputs = [pkgs.coreutils pkgs.gnugrep];
    text = builtins.readFile ./dell-touchpad-firmware.sh;
  };
  stateDirectory = "/var/lib/dell-touchpad-firmware";
in {
  systemd.services.dell-touchpad-firmware = {
    description = "Apply the configured Dell XPS 9320 touchpad firmware once";
    # A configuration switch must let an in-progress firmware write finish.
    restartIfChanged = false;
    after = ["fwupd-update.service"];
    unitConfig = {
      ConditionACPower = true;
      ConditionPathExistsGlob = "/sys/bus/hid/devices/*:04F3:31D1.*";
    };
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "dell-touchpad-firmware";
      StateDirectoryMode = "0700";
      UMask = "0077";
      TimeoutStartSec = "10min";
      # Firmware writes must finish before sleep or an orderly shutdown.
      ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=sleep:shutdown --mode=block --why=\"Updating Dell touchpad firmware\" ${update}/bin/update-dell-touchpad-firmware ${firmware}/bin/dell-touchpad-firmware ${firmware.version} ${stateDirectory}";
    };
  };

  systemd.timers.dell-touchpad-firmware = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "10min";
      OnCalendar = "04:30";
      RandomizedDelaySec = "5min";
      Persistent = true;
    };
  };

  # Preserve the receipt across root resets to avoid flashing on every boot.
  environment.persistence."/persist".directories = [stateDirectory];
}
