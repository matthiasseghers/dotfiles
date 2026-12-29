# Load zsh plugins installed by the selected package manager. The shared
# packages/path.zsh sets DOTFILES_PKG_PREFIX before this file is loaded; an
# optional ~/.localrc override is preserved.
# HOMEBREW_PREFIX is deliberately not set here - it belongs to `brew shellenv`,
# and overriding it breaks a machine with both installed.
if [ -f "$DOTFILES_PKG_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$DOTFILES_PKG_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi

if [ -f "$DOTFILES_PKG_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$DOTFILES_PKG_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
