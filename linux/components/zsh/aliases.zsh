# Privilege escalation
alias s='sudo '

# Package management
alias p='pacman'            # Package manager
alias pi='pacman -Syu'       # Install with a full upgrade; avoid partial upgrades
alias pu='pacman -Rns'       # Uninstall package
alias pp='pacman -Q'         # List installed packages
alias pf='pacman -Ss'        # Find package
alias pd='pacman -Si'        # Package details
alias us='sudo pacman -Syu' # System update

# Terminal
alias c='clear'              # Clear terminal

# Git
alias gs='git status -sb'
alias ga='git add'
alias gc='git commit'
alias gd='git diff'
alias gp='git push'
alias gl='git --no-pager log --oneline --graph --all'

# Navigation
alias ll='ls -lh'
alias la='ls -lah'
alias ..='cd ..'
