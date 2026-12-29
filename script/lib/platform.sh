#!/usr/bin/env sh
#
# Shared platform detection for Bash scripts and Zsh startup.
#
# Keep this file POSIX-shell syntax: it is sourced by both /bin/bash scripts
# and Zsh. Hardware detection uses sysctl, not uname -m, so Rosetta cannot
# make Apple Silicon look like an Intel Mac.
#
# Exports:
#   DOTFILES_PLATFORM          macos, linux, or another lower-case uname value
#   DOTFILES_ARCH              arm64, x86_64, or uname -m on other platforms
#   DOTFILES_PACKAGE_MANAGER   homebrew, macports, or none
#   DOTFILES_PKG_PREFIX        /opt/homebrew, /opt/local, or an optional override

_dotfiles_uname_s="$(uname -s 2>/dev/null || printf 'unknown')"

case "$_dotfiles_uname_s" in
  Darwin)
    DOTFILES_PLATFORM=macos
    if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || printf '0')" = "1" ]; then
      DOTFILES_ARCH=arm64
      DOTFILES_PACKAGE_MANAGER=homebrew
      _dotfiles_default_prefix=/opt/homebrew
    else
      DOTFILES_ARCH=x86_64
      DOTFILES_PACKAGE_MANAGER=macports
      _dotfiles_default_prefix=/opt/local
    fi
    if [ -z "${DOTFILES_PKG_PREFIX:-}" ]; then
      DOTFILES_PKG_PREFIX="$_dotfiles_default_prefix"
    fi
    ;;
  *)
    DOTFILES_PLATFORM="$(printf '%s' "$_dotfiles_uname_s" | tr '[:upper:]' '[:lower:]')"
    DOTFILES_ARCH="$(uname -m 2>/dev/null || printf 'unknown')"
    DOTFILES_PACKAGE_MANAGER=none
    DOTFILES_PKG_PREFIX="${DOTFILES_PKG_PREFIX:-}"
    ;;
esac

export DOTFILES_PLATFORM DOTFILES_ARCH DOTFILES_PACKAGE_MANAGER DOTFILES_PKG_PREFIX
unset _dotfiles_uname_s _dotfiles_default_prefix
