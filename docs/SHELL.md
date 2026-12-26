# Shell and terminal workflows

On nixtop, Fish uses fd for file searches, zoxide for directory changes, and
Herdr for persistent terminal sessions. Configuration lives in
`home/tui/shell/`; Suzuha supplies the terminal palette and session picker.

## File searches

`find` is a Fish alias for `fd` and takes fd arguments. Scripts and fuzzy pickers
call `fd` directly.

| Task | Command |
| --- | --- |
| Search names below the current directory | `fd pattern` |
| Search a specific directory | `fd pattern ~/Projects` |
| Match an exact filename | `fd --glob package.json` |
| Search files by extension | `fd --type f --extension nix` |
| Search directories | `fd --type d pattern` |
| Include hidden and ignored files | `fd --hidden --no-ignore pattern` |
| Follow symbolic links | `fd --follow pattern` |
| Run a command for each match | `fd --extension nix --exec bat -- {}` |
| Pass all matches to one command | `fd --extension nix --exec-batch wc -l --` |

Ctrl+T selects files, including hidden files. Ctrl+F selects files without hidden
files. Alt+C selects directories with fd. These searches respect ignore files;
Alt+C also excludes `.git` directories.

## Directory changes

Zoxide provides `cd` and its completions directly. `cd ~/Projects` visits an
explicit path; `cd project` jumps to a matching directory from your history.
`cd`, `cd ..`, and `cd -` retain home, parent, and previous-directory navigation.
Use `cdi project` to choose interactively with FZF. `z` and `zi` remain shortcuts
for `cd` and `cdi`; `ocd` invokes Fish's builtin directory change.

Scripts keep deterministic directory changes with the shell's builtin `cd`.
Neovim's `:cd` changes the editor's directory independently of the shell.

## Persistent terminals

Super+Enter, **Terminal** in the launcher, and `foot` open a new Foot window in
Herdr's default session. The window uses an available workspace with just one
idle shell, or creates a workspace with an empty tab. Run `foot -- fish` for a
standalone shell.

Herdr uses its native CLI:

| Task | Command |
| --- | --- |
| Start or reattach to the default session | `herdr` |
| Start or reattach to a named session | `herdr --session project` |
| List running and saved sessions | `herdr session list` |
| Attach to a session | `herdr session attach project` |
| Stop a session and its processes | `herdr session stop project` |
| Remove a stopped session's saved state | `herdr session delete project` |
| Attach over SSH | `herdr --remote user@host` |

Herdr uses Ctrl+Alt for Niri-style shortcuts and Ctrl+Tab to switch tabs.

| Task | Shortcut |
| --- | --- |
| Focus left / down / up / right | Ctrl+Alt+H/J/K/L or Ctrl+Alt+arrow keys |
| Previous / next workspace | Ctrl+Alt+I / Ctrl+Alt+U |
| Select workspace | Ctrl+Alt+1 through Ctrl+Alt+9 |
| Open workspace overview | Ctrl+Alt+O |
| New tab | Ctrl+T |
| Close the current tab | Ctrl+Q |
| New workspace | Ctrl+Shift+N |
| Previous / next tab | Ctrl+Shift+Tab / Ctrl+Tab |
| Zoom the focused pane | Ctrl+Alt+F |
| Resize panes | Ctrl+Alt+R |

In Foot, tap Ctrl+Alt and release both keys to enter Herdr's prefix mode, then
press the indicated key. Ctrl+Alt+Space also enters prefix mode.

| Task | Key |
| --- | --- |
| Detach and leave processes running | `q` |
| New tab | `c` |
| Previous / next tab | `p` / `n` |
| Select tab | `1` through `9` |
| Split vertically / horizontally | `v` / `-` |
| Focus a pane | `h`, `j`, `k`, `l` |
| Swap panes | Shift+H/J/K/L |
| Zoom the current pane | `z` |
| Close a pane | `x` |
| New workspace | Shift+N |
| Choose a workspace | `w` |
| Copy mode | `[` |
| Open scrollback in the editor | `e` |
| Show all shortcuts | `?` |

Mod+Shift+P opens Suzuha's Herdr session picker. You can also type `!` in the
launcher or choose **Herdr sessions** in its command palette. Selecting a saved
session restores it or focuses its existing window. Detaching preserves running
processes, and restarting the machine restores the saved layout.

At desktop login, `herdr-codex.service` starts Herdr if needed and prepares one
Codex agent in `~/.config/nixos`. An existing or restored agent is reused.
The service also installs Codex's session restore hook. Herdr and Codex state
survive the workstation's impermanence cleanup.

Only this Codex workspace starts in the repository. Other new Herdr panes run
Fish in your home directory. Suzuha's live wallpaper palette supplies Herdr's
ANSI colors. The bottom tab bar shows the hostname and time. Home Manager owns
`~/.config/herdr/config.toml`; edit `home/tui/shell/herdr.nix` to customize it.

See the upstream [Herdr CLI reference](https://herdr.dev/tui/docs/cli-reference/)
and [keyboard reference](https://herdr.dev/tui/docs/keyboard/).
