# Shared package-manager path setup.
# ~/.localrc is sourced before topic path files, so DOTFILES_PKG_PREFIX can
# override the hardware-derived default without changing manager selection.
# platform.sh is POSIX syntax and can be sourced by both Bash and Zsh.
if [[ -f "$ZSH/script/lib/platform.sh" ]]; then
  source "$ZSH/script/lib/platform.sh"
fi

if [[ -n "${DOTFILES_PKG_PREFIX:-}" ]]; then
  export PATH="$DOTFILES_PKG_PREFIX/bin:$DOTFILES_PKG_PREFIX/sbin:$PATH"
fi
