#!/bin/sh
#
# Homebrew
#
# This installs some of the common dependencies needed (or at least desired)
# using Homebrew.
#
# Homebrew is selected only on Apple Silicon by the shared platform detector.

set -e

root="$(cd "$(dirname "$0")/.." && pwd -P)"

# shellcheck source=script/lib/platform.sh
# shellcheck disable=SC1091
. "$root/script/lib/platform.sh"

if [ "$DOTFILES_PACKAGE_MANAGER" != "homebrew" ]; then
  echo "› Homebrew skipped (selected package manager: $DOTFILES_PACKAGE_MANAGER)"
  exit 0
fi

# Check for Homebrew
if ! command -v brew >/dev/null 2>&1
then
  echo "  Installing Homebrew for you."

  # Load the Apple Silicon Homebrew installation into this process.
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  # Make brew usable in this process (the installer does not touch the PATH)
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
fi

exit 0
