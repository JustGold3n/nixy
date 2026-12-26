{
  lib,
  pkgs,
  osConfig,
  scripts,
}: let
  niri = osConfig.programs.niri.package;
  amane = "${scripts.suzuha}/bin/amane";
  fingerprintRestart = "${amane} ipc call fingerprint-restart";
  tools = pkgs.writeShellApplication {
    name = "niri-tools";
    runtimeInputs = [niri pkgs.foot pkgs.fzf];
    text = ''
      exec ${pkgs.callPackage ../../../nixos/packages/nixy-tools {}}/bin/niri-tools "$@"
    '';
  };
  scratch = pkgs.writeShellApplication {
    name = "niri-scratch-toggle";
    runtimeInputs = [niri pkgs.jq];
    text = ''
      if niri msg --json workspaces | jq -e 'any(.[]; .is_focused and .name == "scratch")' >/dev/null; then
        niri msg action focus-workspace-previous
      else
        niri msg action focus-workspace scratch
      fi
    '';
  };
  lock = pkgs.writeShellApplication {
    name = "suzuha-lock";
    runtimeInputs = [pkgs.systemd pkgs.coreutils];
    text = ''
      ${amane} ipc call lock
      # IPC starts an animation asynchronously. Wait for Niri's acknowledgement
      # before swayidle releases its delay inhibitor and lets the laptop sleep.
      for _ in $(seq 1 80); do
        if [[ "$(loginctl show-session "$XDG_SESSION_ID" -p LockedHint --value)" == yes ]]; then
          exit 0
        fi
        sleep 0.05
      done
      echo "Suzuha did not lock the session within four seconds" >&2
      exit 1
    '';
  };
  wake = pkgs.writeShellApplication {
    name = "suzuha-wake";
    runtimeInputs = [niri];
    text = ''
      niri msg action power-on-monitors || true
      exec ${fingerprintRestart}
    '';
  };
  keepawake = pkgs.callPackage ../../../nixos/packages/keepawake {};
  # Gate timeout actions only; before-sleep locking must always remain active.
  idleCommand = command:
    lib.getExe (pkgs.writeShellApplication {
      name = "swayidle-unless-keepawake";
      text = ''
        if [[ ! -e "''${XDG_RUNTIME_DIR:?}/keepawake.enabled" ]]; then
          exec ${command}
        fi
      '';
    });
in {
  inherit niri amane fingerprintRestart tools scratch lock wake keepawake idleCommand;
}
