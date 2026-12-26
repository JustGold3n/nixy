set -euo pipefail

updater=$1
version=$2
state=$3
sysfs=${4:-/sys}

if [[ ! -r "$sysfs/class/dmi/id/product_name" ]] ||
  [[ $(<"$sysfs/class/dmi/id/product_name") != 'XPS 9320' ]]; then
  echo 'Skipping touchpad firmware: this is not a Dell XPS 9320.'
  exit 0
fi

receipt="$state/installed-version"
if [[ -f "$receipt" ]]; then
  installed=$(<"$receipt")
  if [[ ! "$installed" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo 'Invalid touchpad firmware receipt; refusing to flash.' >&2
    exit 1
  fi
  if [[ $(printf '%s\n' "$installed" "$version" | sort -V | tail -n 1) == "$installed" ]]; then
    echo "Touchpad firmware $installed already applied; skipping $version."
    exit 0
  fi
fi

if [[ ! -r "$sysfs/class/power_supply/AC/online" ]] ||
  [[ $(<"$sysfs/class/power_supply/AC/online") != 1 ]]; then
  echo 'Skipping touchpad firmware: AC power is disconnected.'
  exit 0
fi

devices=$("$updater" /l)
printf '%s\n' "$devices"
count=$(grep -Ec '^Device #[0-9]+ type:' <<< "$devices" || true)
if [[ "$count" != 1 ]] ||
  ! grep -Eq '^Device #[0-9]+ type: HID, path: /dev/hidraw[0-9]+$' <<< "$devices"; then
  echo 'Expected exactly one compatible Aito HID device; refusing to flash.' >&2
  exit 1
fi

# Check again after discovery, immediately before the write.
if [[ $(<"$sysfs/class/power_supply/AC/online") != 1 ]]; then
  echo 'AC power disconnected during discovery; deferring touchpad firmware.'
  exit 0
fi

log=$(mktemp)
trap 'rm -f "$log"' EXIT
status=0
"$updater" /y > "$log" 2>&1 || status=$?
cat "$log"
if (( status != 0 )) || ! grep -Fq 'Firmware update succeeded' "$log" ||
  grep -Fq 'Firmware update failed' "$log"; then
  echo 'Touchpad update was not confirmed successful; no receipt written.' >&2
  exit 1
fi

printf '%s\n' "$version" > "$receipt.new"
mv -T "$receipt.new" "$receipt"
echo "Touchpad firmware $version applied. Reboot when convenient."
