# Configuration map

The `nixtop` flake output uses `hosts/laptop/`. Start with the entry points below
when changing the laptop configuration.

## Entry points

| File | Responsibility |
| --- | --- |
| `flake.nix` | Inputs, package exports, host outputs, and development shells |
| `nixos/checks.nix` | Flake regression checks |
| `hosts/laptop/flake.nix` | NixOS and external module assembly |
| `hosts/laptop/configuration.nix` | System module selection and laptop-specific settings |
| `hosts/laptop/home.nix` | Home Manager module selection, identity, and persistence |
| `hosts/laptop/variables.nix` | Host and user variables |
| `themes/nixy.nix` | Stylix palette, fonts, cursor, and shared theme options |

`home/lib/utils.nix` imports immediate subdirectories that contain `default.nix`.
The laptop uses it for `home/gui/`, `home/tui/`, and `home/system/`. Niri and Suzuha
are imported explicitly. Helper directories such as `home/system/niri/` have no
`default.nix`, so they are not enabled independently by automatic discovery.

## System modules

Keep reusable system configuration under `nixos/`. `utils.nix` remains the
entry point for shared defaults and imports these focused modules:

| File | Responsibility |
| --- | --- |
| `networking.nix` | Host name and NetworkManager |
| `maintenance.nix` | Automatic upgrades and documentation settings |
| `locale.nix` | Time zone, locale, and keyboard configuration |
| `desktop-services.nix` | Desktop services, portals, storage integration, and power services |
| `base-packages.nix` | Common system packages and environment |

Hardware, boot, authentication, security, and laptop power settings remain in
their existing focused modules. Host hardware, USB rules, secrets, and storage
declarations belong under `hosts/laptop/`, not in shared modules.

On nixtop, `hardware-updates.nix` enables automatic driver and firmware updates.
NixOS upgrades run daily at 04:00–04:30, refreshing only `nixpkgs` and
`nixos-hardware`. This updates the kernel, Intel microcode, Linux/SOF firmware,
graphics, touchpad, fingerprint, camera, and audio packages together. Updates
change the local lock file without creating Git commits. The other application
inputs keep their existing pins. System Git explicitly trusts this configuration
directory so the root update service can read the user-owned repository.

LVFS device firmware updates run daily at 04:30–05:00 through `fwupd`, after
refreshing vendor metadata. Both update jobs require AC power and catch up on
missed schedules when the laptop next starts. Neither job reboots automatically;
new kernels and firmware staged for reboot take effect at the next manual
restart. Only devices with vendor updates available through LVFS can receive
these firmware updates. The firmware updater's state persists in `/var/lib/fwupd`.

`nixtop` is a Dell XPS 9320 with Intel graphics. Its host flake imports the
generic Intel CPU/GPU, laptop, and SSD modules from `nixos-hardware`; the host
hardware configuration selects `intel-media-driver`. Do not reuse the HP Omen
profile: it enables AMD graphics, AMD P-state settings, and `hp-wmi`.
`laptop-power.nix` keeps power-profiles-daemon in charge, with TLP disabled by
the upstream laptop module. Home Manager owns `nixtop`'s btop and Go packages,
so `base-packages.nix` retains those system packages only for the other hosts.

Custom packages live in `nixos/packages/<name>/`. Keep package sources, patches,
and tests beside their derivation. Suzuha's `default.nix` assembles the package;
`patches.nix` preserves the ordered source modifications and `checks.nix` defines
its build-time regression checks.

## Home Manager modules

| Location | Responsibility |
| --- | --- |
| `home/gui/` | GUI applications, launchers, startup services, and application persistence |
| `home/tui/` | Terminal applications and shell configuration |
| `home/system/` | Desktop session integration and user services |
| `home/lib/` | Shared helpers and the local browser start page |
| `home/nvf/` | Neovim configuration, also usable as a standalone flake |

Within an application directory, `default.nix` connects the module to Home
Manager. Larger settings collections live in adjacent files with descriptive
names. Files imported as data or functions are not standalone Home Manager
modules; follow the calls in the entry point when adding settings.

### Desktop and default applications

- `home/system/niri.nix` imports desktop integration and idle handling, and
  installs the generated compositor configuration.
- `home/system/niri/config.nix` contains input, display, layout, window rules,
  and key bindings. `extra-bindings.kdl` supplies additional bindings.
- `home/system/niri/commands.nix` builds the shared helper commands;
  `idle.nix` configures locking and suspend; `desktop.nix` configures toolkit
  integration, desktop entries, and session packages.
- `home/system/suzuha.nix` manages the desktop shell service.
- `home/gui/strata/default.nix` installs Strata on nixtop and connects removable
  drive browsing and Trash handling. `nixos/niri.nix` registers its native file
  chooser portal and FileManager1 service for browser "Show in folder" actions.
  Mod+E opens Strata; folder and archive defaults are selected below. The package
  is pinned through the `strata` flake input, includes RAR support, and updates
  through Nix. The legacy Loaf module remains enabled only on other hosts.
- `home/system/mime/applications.nix` selects applications by category;
  `types.nix` lists the corresponding MIME types. `default.nix` builds the
  associations and configures user directories.

### Screenshot text recognition

On nixtop, **Shift+PrintScreen** opens Niri's existing screenshot selector. Select
a rectangle and press Enter to recognize its text and copy it to the clipboard.
Press Escape to cancel. `home/system/screenshot-ocr/` packages the Rust
`screenshot-ocr` tool with its clipboard and OCR dependencies. Regular PrintScreen
shortcuts keep their existing behavior.

It tries the [OpenAI Responses API](https://developers.openai.com/api/docs/guides/images-vision)
first, using `gpt-4.1-mini`. If there is no API key, or the request fails, times
out, or returns incomplete/empty text, it uses local
[Tesseract](https://tesseract-ocr.github.io/tessdoc/Command-Line-Usage) with both
English (`eng`) and Czech (`ces`) data. Czech diacritics are preserved; text is
transcribed without translation. Notifications report completion or failure.
Cancelled selections leave the clipboard unchanged. After confirmation, Niri
copies the image as usual; OCR replaces it with text when recognition succeeds.

The key is read at runtime from `OPENAI_API_KEY`, then from the file named by
`OPENAI_API_KEY_FILE`, or by default from
`~/.config/screenshot-ocr/openai-api-key` (`XDG_CONFIG_HOME` is respected). The file
contains only the API key. For the keyboard shortcut, use the default file path
or link it to a readable sops-managed secret, since Niri does not inherit variables
set later in a terminal. Keep credentials outside this repository and the Nix
store; restrict access to any key file to your user. `SCREENSHOT_OCR_MODEL` can
override the model through the session environment.

Run `screenshot-ocr --local` to select an area without sending it to OpenAI.
With a key configured, the default command sends the selected crop to OpenAI;
its request disables response storage. Temporary crops and request files are
private and deleted when processing finishes. OCR captures are not added to
Pictures. Niri does not report selector cancellation over IPC, so after Escape
the waiting helper exits silently when its five-minute timeout ends.

### Browsers and mail

- `home/gui/zen-browser/default.nix` assembles browser policies, extensions,
  profile behavior, and preferences from adjacent files.
- `home/gui/thunderbird/default.nix` owns application and service integration;
  `tray.nix` builds Birdtray helpers and `preferences.nix` declares policies.
- `home/lib/browser-startpage/default.nix` installs and serves the local page.
  `bookmarks.nix` combines the category lists, `render.nix` renders HTML,
  `styles.nix` supplies themed CSS, and `search.js` handles filtering and navigation.

### Shell and editor

- `home/tui/shell/default.nix` imports shell integrations. `fish.nix` wires up
  `fish/aliases.nix`, `fish/functions.nix`, and `fish/interactive.fish`.
  See [Shell workflows](SHELL.md) for fd searches, zoxide navigation, Herdr
  sessions, and the desktop session picker.
- `home/nvf/modules.nix` is the shared module list for Home Manager and the
  standalone editor package. Add new editor modules there once.
- `home/nvf/keymaps.nix` combines binding lists from `keymaps/` in explicit order.
- `home/nvf/languages.nix` connects syntax and formatting settings to
  `languages/enabled.nix`, `languages/lsp.nix`, and `languages/diagnostics.nix`.

See [Nixy](NIXY.md) for the workstation menu and maintenance commands,
[Neovim](NEOVIM.md) for editor usage and
[Contributing](CONTRIBUTING.md) for formatting and validation commands.

## Changing the structure

Preserve entry points, import order, list order, and host conditions when moving
configuration. `nixos/utils.nix` and `home/system/niri.nix` combine their fragments
with `lib.mkMerge` inside the original module so package and service lists retain
their merge positions. Replacing that composition with module-level `imports`
can reorder the resulting lists.

A new `default.nix` under an automatically imported directory can
enable a module unintentionally. Add new Nix files and referenced assets to Git
before evaluating the flake. Keep other hosts and `server-modules/` separate
from laptop-specific organization.
