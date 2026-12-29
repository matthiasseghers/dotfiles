# List all Launch Agents and Daemons
alias launchitems="launchctl list | grep -v com.apple"

# Open current directory in Finder
alias o='open .'

# Remove all .DS_Store files recursively
alias cleanup='find . -name "*.DS_Store" -delete && echo "Cleaned .DS_Store files"'

# Toggle hidden files in Finder
alias showfiles='defaults write com.apple.finder AppleShowAllFiles YES && killall Finder'
alias hidefiles='defaults write com.apple.finder AppleShowAllFiles NO && killall Finder'

# Update all packages using the selected package manager.
brewup() {
  case "${DOTFILES_PACKAGE_MANAGER:-none}" in
    macports)
      bash "$ZSH/macports/update.sh"
      ;;
    homebrew)
      brew update && brew upgrade && brew cleanup
      ;;
    *)
      echo "No supported package manager is configured."
      return 1
      ;;
  esac
}

# Toggle SSH (remote login)
alias sshon="sudo systemsetup -setremotelogin on"
alias sshoff="sudo systemsetup -setremotelogin off"
alias sshstatus="sudo systemsetup -getremotelogin"

# System Settings shortcuts
alias sys-security='open "x-apple.systempreferences:com.apple.preference.security"'
alias sys-displays='open "x-apple.systempreferences:com.apple.Displays-Settings.extension"'
