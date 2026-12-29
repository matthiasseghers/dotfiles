#!/usr/bin/env bash
#
# Update MacPorts and installed ports. MacPorts base itself is installed
# manually from the official macOS package installer.

set -e
root="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=script/lib/platform.sh
# shellcheck disable=SC1091
source "$root/script/lib/platform.sh"

[ "$DOTFILES_PACKAGE_MANAGER" = "macports" ] || exit 0

if ! command -v port >/dev/null 2>&1; then
  echo "› MacPorts is not installed; package updates skipped (install it, then run dot)"
  exit 0
fi

echo "› sudo port selfupdate"
sudo port selfupdate

echo "› sudo port upgrade outdated"
sudo port upgrade outdated
