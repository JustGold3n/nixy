{
  lib,
  pkgs,
  osConfig,
  scripts,
  ...
}: let
  inherit
    (import ./commands.nix {inherit lib pkgs osConfig scripts;})
    niri
    fingerprintRestart
    lock
    wake
    idleCommand
    ;
in {
  services.swayidle = {
    enable = true;
    systemdTargets = ["niri.service"];
    events = {
      before-sleep = lib.getExe lock;
      after-resume = lib.getExe wake;
    };
    timeouts = [
      {
        timeout = 300;
        command = idleCommand (lib.getExe lock);
        resumeCommand = fingerprintRestart;
      }
      {
        # Lock first, then switch the panel off after one more idle minute.
        timeout = 360;
        command = idleCommand "${niri}/bin/niri msg action power-off-monitors";
        resumeCommand = lib.getExe wake;
      }
      {
        timeout = 1800;
        command = idleCommand "${pkgs.systemd}/bin/systemctl suspend";
      }
    ];
  };
  systemd.user.services.swayidle.Unit.After = ["suzuha.service"];
}
