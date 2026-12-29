#!/usr/bin/env bash
#
# Install the shared and selected-group MacPorts packages.
# MacPorts itself is deliberately installed manually via its official .pkg.

set -e
root="$(cd "$(dirname "$0")/.." && pwd -P)"
export DOTFILES_ROOT="$root"

# shellcheck source=script/lib/platform.sh
# shellcheck disable=SC1091
source "$root/script/lib/platform.sh"

[ "$DOTFILES_PACKAGE_MANAGER" = "macports" ] || exit 0

if ! command -v port >/dev/null 2>&1; then
  echo "› MacPorts is not installed. Install Xcode Command Line Tools and MacPorts:"
  echo "  https://www.macports.org/install.php"
  echo "  Then open a new terminal and run dot again."
  exit 0
fi

# shellcheck source=script/lib/groups.sh
# shellcheck disable=SC1091
source "$root/script/lib/groups.sh"

failed=0

install_ports_file() {
  local file line port
  file="$1"
  if [ ! -f "$file" ]; then
    echo "› Ports file not found: $file" >&2
    return 1
  fi

  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    [ -n "$line" ] || continue
    port="$line"
    echo "› sudo port install $port"
    # Continue through the list so one unavailable port does not hide others.
    sudo port install "$port" || {
      echo "› port install $port failed" >&2
      failed=1
    }
  done < "$file"
}

install_ports_file "$root/Portsfile" || failed=1

while IFS= read -r group; do
  [ -n "$group" ] || continue
  group_file="$root/Portsfile.$group"
  [ -f "$group_file" ] || continue
  install_ports_file "$group_file" || failed=1
done < <(dotfiles_requested_groups)

exit "$failed"
