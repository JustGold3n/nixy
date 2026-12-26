# Embedded by package.nix; Bash and ShellCheck run at build time.
set -Eeuo pipefail
config_directory=${NIXY_CONFIG_DIR:-$config_directory}
target_host=${NIXY_HOST:-$target_host}
if [[ "$config_directory" == \$HOME/* ]]; then
  config_directory="$HOME/${config_directory#\$HOME/}"
fi
accent='' bold='' reset=''
menu_color=bw
if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  accent=$'\e[36m' bold=$'\e[1m' reset=$'\e[0m'
  menu_color='border:cyan,label:cyan,prompt:cyan,pointer:cyan,hl:yellow,hl+:yellow'
fi
title() { printf '\n%s%s%s%s\n' "$bold" "$accent" "$*" "$reset"; }
field() { printf '  %-16s %s\n' "$1" "$2"; }
die() { printf 'nixy: %s\n' "$*" >&2; exit 2; }
need() { command -v "$1" >/dev/null || die "'$1' is not available on this system."; }
repo() { [[ -f "$config_directory/flake.nix" ]] || die "No flake.nix in $config_directory. Use --config DIR."; cd -- "$config_directory"; }
no_args() { [[ $# == 0 ]] || die "Unexpected arguments: $*. See nixy help."; }
failed() {
  local code=$?
  printf '\nnixy: %s failed (exit %s).\n' "${action:-command}" "$code" >&2
  exit "$code"
}
trap failed ERR

help_text() {
  cat <<'HELP'
nixy — your NixOS workstation, from one place

Usage: nixy [--host NAME] [--config DIR] COMMAND [ARGS...]
       nixy                         Open the searchable menu

System
  status                           System, repository, battery and desktop overview
  doctor                           Check failed services, Nix daemon and repository
  build [rebuild flags]             Build the selected host without activation
  test [rebuild flags]              Activate temporarily; keep the boot default
  rebuild [rebuild flags]           Build, activate and make the boot default
  boot [rebuild flags]              Build for the next boot; leave this session alone
  check [nix flags]                 Check the flake without updating its lock
  update [INPUT...]                 Update all inputs, or only the named inputs
  generations                      List system generations (alias: listgen)
  rollback [--yes]                  Activate the previous system generation

Configuration
  edit [FILE...]                    Open configuration in $VISUAL / $EDITOR / nvim
  diff                             Show staged and unstaged configuration changes

Desktop & laptop (this machine)
  desktop [settings|restart|launcher|clipboard]
  logs [desktop|system|battery|security] [journalctl flags]
  battery [status|panel|care|full]   Inspect charging or use the existing battery controls
  power [balanced|power-saver|performance]
  keepawake [status|on|off|toggle]   Inspect or control idle locking and suspend

Maintenance
  gc                               Collect unused store paths; keep all generations
  prune [AGE] [--yes]               Delete generations older than AGE (default: 30d), then GC
  boot-menu                        Refresh boot entries (alias: cb)

Options go before COMMAND. NIXY_HOST and NIXY_CONFIG_DIR override defaults.
Rebuild flags are passed literally. No command stages files or commits changes.
HELP
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --host) [[ $# -ge 2 ]] || die '--host needs a name'; target_host=$2; shift 2 ;;
    --config) [[ $# -ge 2 ]] || die '--config needs a directory'; config_directory=$2; shift 2 ;;
    --help|-h) help_text; exit 0 ;;
    --) shift; break ;;
    -*) die "Unknown option: $1" ;;
    *) break ;;
  esac
done
[[ "$target_host" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || die 'Invalid host name.'
export NIXY_HOST="$target_host" NIXY_CONFIG_DIR="$config_directory"

# One allowlist supplies menu, previews and dispatch. Previews only print text.
catalog() {
  cat <<'MENU'
status|Overview|System status|See the current generation, Git state, desktop, battery and disk space.
doctor|Overview|Health check|Check the Nix daemon and failed system/user services. Exit nonzero if a check fails.
build|System|Build only|Build the selected host. Nothing is activated and the lock file stays unchanged.
test|System|Test configuration|Build and activate now without changing the boot default.
rebuild|System|Rebuild & activate|Build and activate the selected host, including Home Manager, and make it the boot default.
boot|System|Prepare next boot|Build and select the next boot generation without changing the running session.
check|System|Check flake|Evaluate the flake and run its declared checks without updating inputs.
update|Config|Update inputs|Update flake.lock. This does not rebuild. Use nixy update INPUT to update just one input.
diff|Config|Review changes|Show staged and unstaged changes to tracked configuration files.
edit|Config|Edit configuration|Open flake.nix in your configured editor. Use nixy edit FILE for another file.
desktop settings|Desktop|Suzuha settings|Open your desktop's settings window.
desktop restart|Desktop|Restart Suzuha|Restart the bar and launcher. Niri and your applications keep running.
logs desktop|Desktop|Desktop logs|Show recent Suzuha journal entries. Add -f on the command line to follow them.
battery panel|Laptop|Battery care|Open Suzuha's battery page with your Dell charging controls.
power|Laptop|Power profile|Choose balanced, power-saver or performance. Uses power-profiles-daemon.
keepawake toggle|Laptop|Toggle Keep Awake|Toggle automatic locking, screen-off and idle suspend using your existing Keep Awake helper.
logs security|Health|Security scan log|Read the existing daily vulnix scan's journal. No new scan is started.
generations|Maintenance|List generations|List system generations available for rollback.
gc|Maintenance|Collect unused paths|Reclaim unreachable Nix store paths while preserving rollback generations.
prune|Maintenance|Prune old generations|After confirmation, delete system/user generations older than 30 days and collect garbage. Newer generations stay available.
boot-menu|Maintenance|Refresh boot menu|Regenerate boot entries from retained generations. This does not delete any generations.
rollback|Recovery|Roll back system|After confirmation, activate the previous system generation and make it the boot default.
MENU
}
preview() {
  local id group label description
  while IFS='|' read -r id group label description; do
    if [[ "$id" == "$1" ]]; then
      printf '%s · %s\nnixy %s\n' "$group" "$label" "$id"
      case "$id" in
        build|test|rebuild|boot) printf 'Build target: %s (local flake output)\n' "$target_host" ;;
        check|update|diff|edit) printf 'Repository: %s\n' "$config_directory" ;;
        *) printf 'Runs on this machine\n' ;;
      esac
      printf '\n%s\n' "$description"
      return
    fi
  done < <(catalog)
  die 'Unknown menu action.'
}
battery_status() {
  local battery capacity state start end found=false
  for battery in /sys/class/power_supply/*; do
    [[ -r "$battery/type" && $(< "$battery/type") == Battery ]] || continue
    found=true
    capacity='?' state='unknown' start='?' end='?'
    [[ ! -r "$battery/capacity" ]] || capacity=$(< "$battery/capacity")
    [[ ! -r "$battery/status" ]] || state=$(< "$battery/status")
    [[ ! -r "$battery/charge_control_start_threshold" ]] || start=$(< "$battery/charge_control_start_threshold")
    [[ ! -r "$battery/charge_control_end_threshold" ]] || end=$(< "$battery/charge_control_end_threshold")
    field "${battery##*/}" "$capacity% · $state · charge range $start–$end%"
  done
  if [[ "$found" == false ]]; then field Battery 'No battery detected'; fi
}
status() {
  local running
  running=$(readlink /run/current-system 2>/dev/null || printf 'unavailable')
  running=${running##*/}
  running=${running#*-nixos-system-}
  title "NIXY / $target_host"
  field Machine "$(hostname) · $(uname -r)"
  field Configuration "$config_directory"
  field Generation "$(readlink /nix/var/nix/profiles/system 2>/dev/null || printf 'unavailable')"
  field 'Running system' "$running"
  if git -C "$config_directory" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    local branch changes
    branch=$(git -C "$config_directory" symbolic-ref --short -q HEAD || printf 'detached HEAD')
    changes=$(git -C "$config_directory" status --porcelain | wc -l)
    field Repository "$branch · $changes changed paths"
  fi
  title 'Desktop & power'
  field Suzuha "$(systemctl --user is-active suzuha.service 2>/dev/null || true)"
  if command -v powerprofilesctl >/dev/null; then
    field 'Power profile' "$(powerprofilesctl get 2>/dev/null || printf 'unavailable')"
  fi
  if [[ -n ${XDG_RUNTIME_DIR:-} && -e "$XDG_RUNTIME_DIR/keepawake.enabled" ]]; then
    field 'Keep Awake' 'on · idle locking and suspend paused'
  else
    field 'Keep Awake' off
  fi
  battery_status
  title 'Storage'
  df -h --output=target,size,used,avail,pcent / /nix
}
doctor() {
  status
  local problems=0 units scope
  title 'Health checks'
  if systemctl is-active --quiet nix-daemon.service; then
    field 'Nix daemon' active
  else
    field 'Nix daemon' 'not active'; problems=1
  fi
  for scope in system user; do
    if units=$(systemctl "--$scope" --failed --no-legend --plain --no-pager); then
      if [[ -n "$units" ]]; then
        printf '\n%s failed units:\n%s\n' "$scope" "$units"; problems=1
      else
        field "$scope services" 'no failed units'
      fi
    else
      field "$scope services" 'could not query service manager'; problems=1
    fi
  done
  if [[ ! -f "$config_directory/flake.nix" ]]; then
    field Repository 'flake.nix is missing'; problems=1
  elif git -C "$config_directory" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    local untracked
    untracked=$(git -C "$config_directory" ls-files --others --exclude-standard -- '*.nix')
    if [[ -n "$untracked" ]]; then
      printf '\nUntracked Nix modules (invisible to Git-backed flakes):\n%s\n' "$untracked"
      printf 'Review them and add intended modules explicitly.\n'
      problems=1
    fi
  fi
  return "$problems"
}
confirm() {
  local answer
  if [[ ${assume_yes:-false} == true ]]; then return; fi
  [[ -t 0 ]] || die 'Confirmation requires a terminal; pass --yes to proceed noninteractively.'
  printf '%s [y/N] ' "$1"
  read -r answer || return 1
  [[ "$answer" == y || "$answer" == Y || "$answer" == yes ]]
}
menu() {
  [[ -t 0 && -t 1 ]] || { help_text; return; }
  local selection preview_command row id category label description branch header answer code query=''
  local -a entries=() command_args=()
  while IFS='|' read -r id category label description; do
    printf -v row '%s\t%-12s %-23s %s' "$id" "$category" "$label" "$id"
    entries+=("$row")
  done < <(catalog)
  while true; do
    branch=$(git -C "$config_directory" symbolic-ref --short -q HEAD 2>/dev/null || printf 'no branch')
    printf -v header 'Build target: %s · Branch: %s\n%s' "$target_host" "$branch" "$config_directory"
    printf -v preview_command '%q preview {1}' "$0"
    selection=$(printf '%s\n' "${entries[@]}" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' fzf \
      --height=90% --layout=reverse --border=rounded --border-label=' NIXY ' \
      --prompt='Find an action › ' --pointer='▌' --no-hscroll \
      --delimiter=$'\t' --with-nth=2 --header-first --header="$header" \
      --footer='Enter run · Tab details · Ctrl+U clear · Esc close' \
      --color="$menu_color" --query="$query" --print-query \
      --preview="$preview_command" --preview-window='right,45%,wrap-word,border-left,<50(down,8,wrap-word,border-top)' \
      --bind='tab:toggle-preview,esc:abort,change:change-prompt(Find an action › ),zero:change-prompt(No matches › )') || {
        code=$?
        if [[ "$code" == 1 || "$code" == 130 ]]; then return 0; fi
        return "$code"
      }
    query=${selection%%$'\n'*}
    selection=${selection#*$'\n'}
    for row in "${entries[@]}"; do
      if [[ "$selection" == "$row" ]]; then
        read -r -a command_args <<< "${row%%$'\t'*}"
        if "$0" "${command_args[@]}"; then
          printf '\nDone. '
        else
          printf '\nAction exited with status %s. ' "$?"
        fi
        printf 'Press Enter to return to Nixy, or Ctrl+C to close. '
        IFS= read -r answer || return 0
        continue 2
      fi
    done
    die 'Invalid menu selection.'
  done
}
action=${1:-menu}
if [[ $# -gt 0 ]]; then shift; fi
case "$action" in
  help) no_args "$@"; help_text ;;
  menu) no_args "$@"; menu ;;
  preview) [[ $# == 1 ]] || die 'preview requires one action'; preview "$1" ;;
  status) no_args "$@"; status ;;
  doctor) no_args "$@"; doctor ;;
  build|test|rebuild|switch|boot)
    repo
    verb=$action
    [[ "$verb" != rebuild ]] || verb=switch
    title "$verb · $target_host"
    if [[ "$verb" == build ]]; then
      env NIX_REMOTE=daemon nixos-rebuild build --flake ".#$target_host" --no-update-lock-file "$@"
    else
      sudo env NIX_REMOTE=daemon nixos-rebuild "$verb" --flake ".#$target_host" --no-update-lock-file "$@"
    fi
    ;;
  check) repo; nix flake check --no-update-lock-file "$@" ;;
  update)
    repo
    if github_token=$("$gh_binary" auth token --hostname github.com 2>/dev/null) && [[ -n "$github_token" ]]; then
      NIX_CONFIG="${NIX_CONFIG-}"$'\n'"extra-access-tokens = github.com=$github_token" nix flake update "$@"
    else
      nix flake update "$@"
    fi
    ;;
  edit)
    repo
    # Support editor flags without evaluating shell syntax from EDITOR.
    read -r -a editor <<< "${VISUAL:-${EDITOR:-nvim}}"
    [[ $# -gt 0 ]] || set -- flake.nix
    "${editor[@]}" "$@"
    ;;
  diff) no_args "$@"; repo; git diff HEAD -- ;;
  generations|listgen) no_args "$@"; nix-env -p /nix/var/nix/profiles/system --list-generations ;;
  gc) no_args "$@"; title 'Collect unused paths · keeping generations'; sudo nix-collect-garbage ;;
  prune)
    age=30d assume_yes=false age_set=false
    for arg in "$@"; do
      if [[ "$arg" == --yes ]]; then assume_yes=true
      elif [[ "$arg" =~ ^[1-9][0-9]*d$ && "$age_set" == false ]]; then age=$arg; age_set=true
      else die 'Usage: nixy prune [AGE, e.g. 30d] [--yes]'; fi
    done
    confirm "Delete system and user generations older than $age and collect garbage?" || exit 0
    sudo nix-collect-garbage --delete-older-than "$age"
    nix-collect-garbage --delete-older-than "$age"
    printf '\nRun nixy boot-menu to refresh the boot entries.\n'
    ;;
  boot-menu|cb) no_args "$@"; sudo /run/current-system/bin/switch-to-configuration boot ;;
  rollback)
    assume_yes=false
    if [[ $# == 1 && $1 == --yes ]]; then assume_yes=true; shift; fi
    no_args "$@"
    confirm 'Activate the previous system generation and make it the boot default?' || exit 0
    sudo env NIX_REMOTE=daemon nixos-rebuild switch --rollback
    ;;
  desktop)
    subcommand=${1:-settings}; if [[ $# -gt 0 ]]; then shift; fi; no_args "$@"
    case "$subcommand" in
      settings) need amane; amane ipc call settings ;;
      restart) systemctl --user restart suzuha.service ;;
      launcher|clipboard) need amane; amane ipc call "$subcommand" show ;;
      *) die 'Usage: nixy desktop [settings|restart|launcher|clipboard]' ;;
    esac
    ;;
  logs)
    source=${1:-desktop}; if [[ $# -gt 0 ]]; then shift; fi
    case "$source" in
      desktop) journalctl --user -b -u suzuha.service -n 80 --no-pager "$@" ;;
      system) journalctl -b -p warning -n 80 --no-pager "$@" ;;
      battery) journalctl --user -b -u battery-care.service -n 80 --no-pager "$@" ;;
      security) journalctl -u vulnix-scan.service -n 80 --no-pager "$@" ;;
      *) die 'Usage: nixy logs [desktop|system|battery|security] [journalctl flags]' ;;
    esac
    ;;
  battery)
    mode=${1:-status}; if [[ $# -gt 0 ]]; then shift; fi; no_args "$@"
    case "$mode" in
      status) battery_status ;;
      panel) need amane; amane ipc call utility show battery ;;
      care|full) need battery-charge; battery-charge "$mode" ;;
      *) die 'Usage: nixy battery [status|panel|care|full]' ;;
    esac
    ;;
  power)
    need powerprofilesctl
    if [[ $# == 0 ]]; then
      powerprofilesctl get
      if [[ ! -t 0 || ! -t 1 ]]; then exit 0; fi
      profile=$(printf '%s\n' balanced power-saver performance | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' fzf \
        --height=10 --layout=reverse --border=rounded --color="$menu_color" --prompt='Power profile › ') || {
          code=$?
          if [[ "$code" == 1 || "$code" == 130 ]]; then exit 0; fi
          exit "$code"
        }
    else
      profile=$1; shift; no_args "$@"
    fi
    case "$profile" in
      balanced|power-saver|performance) powerprofilesctl set "$profile" ;;
      *) die 'Choose balanced, power-saver or performance.' ;;
    esac
    ;;
  keepawake)
    mode=${1:-status}; if [[ $# -gt 0 ]]; then shift; fi; no_args "$@"
    case "$mode" in
      status|on|off|toggle) need keepawake; keepawake "$mode" ;;
      *) die 'Usage: nixy keepawake [status|on|off|toggle]' ;;
    esac
    ;;
  *) die "Unknown command: $action. Run nixy help." ;;
esac
