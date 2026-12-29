#!/usr/bin/env sh
#
# Load Homebrew into PATH for the current process when it is installed but
# not visible (for example, in a stale terminal or a direct script/install).
# This helper never installs Homebrew.

dotfiles_brew_shellenv() {
  if command -v brew >/dev/null 2>&1; then
    return 0
  fi
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  return 0
}
