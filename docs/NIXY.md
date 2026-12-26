# Nixy workstation utility

Run `nixy` to open the searchable menu. Type an action, category or command, press Enter
to run it, Tab to hide/show its description, or Escape to leave. After an action,
press Enter to return to the menu with your search preserved; output stays visible
until then. Ctrl+U clears the search. The header shows the build target, Git branch,
and configuration directory. The preview describes the effect and execution scope
before you run anything, appearing below the list in narrower terminals.
Set `NO_COLOR=1` for monochrome menus and output. `nixy help` lists the command-line interface.

The standalone package defaults to `nixtop` and `~/.config/nixos`. Home Manager
sets the target from the host configuration and adds a Nixy desktop launcher entry. Override these with
`nixy --host NAME --config DIR COMMAND`, or `NIXY_HOST` and `NIXY_CONFIG_DIR`.
These select a local flake output, not a remote deployment destination.

## Everyday commands

| Command | Effect |
| --- | --- |
| `nixy status` | Current generation, configuration changes, desktop, power and disk space |
| `nixy doctor` | Failed system/user services, Nix daemon and untracked Nix files; nonzero on problems |
| `nixy build` | Build nixtop without activation |
| `nixy test` | Build and activate temporarily, preserving the boot default |
| `nixy rebuild` | Build, activate and select the new boot default |
| `nixy boot` | Build for the next boot without changing this session |
| `nixy check` | Run flake checks without changing the lock file |
| `nixy update nixpkgs` | Update only the named input; omit the name to update all |
| `nixy diff` | Review staged and unstaged tracked changes together |
| `nixy edit` | Edit flake.nix; accepts other file paths |
| `nixy generations` | List system generations |
| `nixy rollback` | Confirm, then activate the previous system generation |

Build commands use the Nix daemon and pass additional rebuild arguments literally.
They do not update the lock file, stage files, or commit changes. New modules must
be added explicitly with `git add`. The editor comes from `VISUAL`, then `EDITOR`,
then `nvim`; simple space-separated editor flags are supported without evaluating
shell syntax. Quote file arguments normally on the command line.

## Nixtop desktop and laptop

- `nixy desktop settings` opens Suzuha settings; `desktop restart` restarts the
  shell while Niri and applications remain running. `launcher` and `clipboard`
  open the corresponding search panels.
- `nixy battery` reports charge and thresholds. `battery panel` opens Suzuha's
  battery page. `battery care` and `battery full` use the existing Dell firmware
  helper and its authentication dialog; Nixy does not handle firmware passwords.
- `nixy power` offers a profile picker in a terminal and prints the current
  profile in scripts. `nixy power power-saver` selects a profile directly.
- `nixy keepawake` reports status. `keepawake toggle`, `on`, and `off` control
  the existing idle-lock/suspend override.
- `nixy logs desktop`, `system`, `battery`, or `security` show recent journal
  entries. Add `-f` to follow. Security logs come from the existing vulnix timer.

Desktop, battery, power, logs and maintenance commands operate on the local
machine even when a different build target is selected.

The security scan exits with code 2 when it finds unreviewed CVEs; systemd may
label that code `INVALIDARGUMENT`. Read the preceding findings in
`nixy logs security -n 2000` to distinguish them from scanner errors. Verified
matches to unrelated projects are listed by package and CVE, with source links,
in `nixos/vulnix-whitelist.toml`. New advisories still fail the scan.

Nixtop uses the pinned unstable SQLite source with the stable toolchain and
NixOS's temporary runtime replacement mechanism to address the core SQLite
issues without rebuilding all consumers, including NVF's formatters and Steam's
32-bit compatibility environment. The replacement helper also rewrites bare
store hashes so original closures cannot remain reachable through metadata.
NSS is rebuilt against fixed SQLite to preserve module checksums. Remove the
replacement when both package sets include SQLite 3.54 or later and 32-bit SQLite is at least
3.54.1 (which also fixes a 32-bit overflow in 3.54.0).
A TagLib 1.x backport fixes CVE-2023-47466.
SQLite's CVE-2026-119586 remains visible:
it concerns piping `.recover` output from an untrusted database into another
SQLite CLI. Use the receiving CLI's `--safe` option for that workflow, as
explained in [SQLite's CVE notes](https://sqlite.org/cves.html#CVE-2026-119586).

## Cleanup

`nixy gc` collects unreachable store paths without deleting generations.
`nixy prune` separately asks before deleting system and user generations older
than 30 days. Choose a different retention period with `nixy prune 14d`.
Use `--yes` for deliberate noninteractive pruning or rollback. Deleted
generations are no longer available for rollback.

`nixy boot-menu` refreshes boot entries after pruning; it does not delete
generations itself. The old `cb` and `listgen` aliases remain available.
NixOS's configured automatic garbage-collection schedule is independent of
these manual commands.

## Implementation and validation

`home/tui/nixy/package.nix` packages `nixy.sh` with its menu dependencies and
checks it with Bash and ShellCheck. Home Manager installs `nixy.fish` completions.
`test-nixy.rs` runs command-routing and failure tests with fake system commands;
it never rebuilds, deletes generations, or changes the desktop.

```console
nix build .#nixy .#checks.x86_64-linux.nixy-arguments
nix run .#nixy -- status
```
