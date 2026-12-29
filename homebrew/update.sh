#!/usr/bin/env bash
#
# Update Homebrew and installed formulae.

set -e
root="$(cd "$(dirname "$0")/.." && pwd -P)"
# shellcheck source=script/lib/platform.sh
# shellcheck disable=SC1091
source "$root/script/lib/platform.sh"

[ "$DOTFILES_PACKAGE_MANAGER" = "homebrew" ] || exit 0

# shellcheck source=homebrew/env.sh
# shellcheck disable=SC1091
source "$root/homebrew/env.sh"
dotfiles_brew_shellenv

if ! command -v brew >/dev/null 2>&1; then
  echo "› Homebrew is not available on PATH after installation" >&2
  exit 1
fi

echo "› brew update"
brew update

echo "› brew upgrade"
brew upgrade --no-ask
