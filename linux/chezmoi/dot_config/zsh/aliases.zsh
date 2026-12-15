# Package management
alias s='sudo '
alias p='pacman'
alias sp='sudo pacman'
alias update='sudo pacman -Syu'

# Navigation
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias cfg='cd ~/Projects/configs'

# File listings
alias ls='eza'
alias ll='eza -lh --icons --git'
alias la='eza -lah --icons --git'
alias lt='eza --tree --level=2 --icons'
alias tree='eza --tree'

# System
alias c='clear'
alias ff='fastfetch'
alias hostname='cat /proc/sys/kernel/hostname'
alias ports='ss -tuln'

# Git
alias g='git'
alias gs='git status -sb'
alias ga='git add'
alias gc='git commit'
alias gd='git diff'
alias gp='git push'
alias gl='git log --oneline --graph --all'

# Chezmoi
alias cm='chezmoi'
alias cma='chezmoi apply'
alias cmd='chezmoi diff'
alias cme='chezmoi edit'
alias cms='chezmoi status'
alias cmcd='cd "$(chezmoi source-path)"'

# System information
alias mem='free -h'
alias disk='duf'
alias usage='dust'

# File operations
alias mkdir='mkdir -p'

# Package inspection
alias packages='pacman -Qe'
alias orphans='pacman -Qdt'
