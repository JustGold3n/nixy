# Fingerprint authentication for local PAM prompts. pam_fprintd is added as a
# "sufficient" method before password authentication, so a failed or unavailable
# fingerprint reader still falls back to the user's password.
{pkgs, ...}: {
  services.fprintd.enable = true;

  # Polkit reads Quick Unlock policies from system packages, not Home Manager.
  environment.systemPackages = [pkgs.keepassxc];

  # The Goodix reader can remain open inside fprintd after suspend, making new
  # claims fail with "The device has already been opened!". Reset the daemon
  # after resume so the lock screen's fingerprint retry can reclaim the reader.
  powerManagement.resumeCommands = ''
    ${pkgs.systemd}/bin/systemctl restart fprintd.service
  '';

  # Fingerprints enrolled with fprintd-enroll must survive root filesystem wipes.
  environment.persistence."/persist".directories = [
    "/var/lib/fprint"
  ];
}
