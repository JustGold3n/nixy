# Secure Boot on nixtop

Nixtop uses Lanzaboote to sign systemd-boot and the NixOS boot images. Firmware
enforcement must be enabled separately after installing and verifying those files.
Signing keys stay outside the repository and Nix store, in `/var/lib/sbctl`,
persisted under `/persist` with root-only directory access.

Follow the [Lanzaboote preparation guide](https://nix-community.github.io/lanzaboote/getting-started/prepare-your-system.html)
and [firmware enrollment guide](https://nix-community.github.io/lanzaboote/getting-started/enable-secure-boot.html).
Run the commands below locally on nixtop from the repository root.

## Prepare and validate

These commands build the configuration without installing boot files:

```bash
nix fmt -- hosts/laptop/configuration.nix nixos/lanzaboot.nix
nix flake check --no-update-lock-file
nixos-rebuild build --flake .#nixtop --no-update-lock-file
```

## Approved installation

Ask for permission before each step that creates keys or changes the live system.

1. Create keys only if no existing keys are present. Before the new configuration
   is installed, obtain `sbctl` from this flake's pinned Nixpkgs:

   ```bash
   sbctl_path="$(nix build --no-link --print-out-paths --no-update-lock-file --impure --expr \
     '(builtins.getFlake (toString ./.)).inputs.nixpkgs.legacyPackages.x86_64-linux.sbctl')"
   sudo "$sbctl_path/bin/sbctl" create-keys
   ```

   Before activating the new persistence mount, copy the new key directory to
   its backing location. Stop and inspect if `/persist/var/lib/sbctl` already
   exists; do not merge or replace existing keys.

   ```bash
   sudo mkdir -p /persist/var/lib
   sudo cp -aT --no-clobber /var/lib/sbctl /persist/var/lib/sbctl
   sudo chmod 0700 /persist/var/lib/sbctl
   ```

   Impermanence creates directories and bind mounts them; it does not migrate
   existing directory contents. This copy prevents the new mount from hiding
   the keys created in `/var/lib/sbctl`.

   Keep an encrypted backup of the keys outside this repository. Do not overwrite
   existing keys or copy private keys into a Nix expression.

2. Activate temporarily, then install the signed boot files:

   ```bash
   sudo nixos-rebuild test --flake .#nixtop --no-update-lock-file
   sudo nixos-rebuild boot --flake .#nixtop --no-update-lock-file
   sudo sbctl verify
   ```

   Check that `/boot/EFI/BOOT/BOOTX64.EFI`, the systemd-boot executable, and
   `/boot/EFI/Linux/nixos-generation-*.efi` are signed. Separate kernel files in
   `/boot/EFI/nixos` may remain unsigned; Lanzaboote authenticates those itself.
   Stop if the bootloader or generation images fail signature verification.

## Approved firmware enrollment and reboot

Keep the LUKS passphrase and recovery media available. Ask for permission before
rebooting or changing firmware keys. Enter the Dell UEFI settings and put Secure
Boot into Setup Mode by removing the Platform Key (PK), preserving the forbidden
signature database (dbx). Do not clear all Secure Boot databases. Keep enforcement
disabled until the signed boot files are ready, and return to NixOS.

Confirm `sudo sbctl status` reports Setup Mode enabled. After separate approval:

```bash
sudo sbctl enroll-keys --microsoft --firmware-builtin
```

The enrollment retains Microsoft and firmware-provided certificates for hardware
and firmware compatibility. Stop if `sbctl` reports a safety check failure.

With approval, reboot and enable Secure Boot enforcement in the firmware settings.
After booting NixOS, confirm:

```bash
bootctl status
sudo sbctl status
sudo sbctl verify
```

Secure Boot should report enabled. A successful build alone does not establish
that firmware enforcement is active.

## Recovery

If the signed configuration fails to boot, disable Secure Boot enforcement in the
firmware settings, then select an earlier NixOS generation or use recovery media.
Preserve the signing keys and dbx. Repair and verify boot files before enabling
enforcement again. Disabling signing in Nix does not disable firmware enforcement.
