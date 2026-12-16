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
if (( $+commands[fastfetch] )); then
    alias ff='fastfetch'
else
    alias ff='uname -srmo'
fi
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
cma() {
    if (( $# == 0 )); then
        print -u2 'Specify copied targets, or use cml for static symlinks.'
        return 2
    fi
    local target
    for target in "$@"; do
        if [[ -L $target || -d $target || $target == -* ]]; then
            print -u2 "Use cml for static links; specify individual copied files: $target"
            return 2
        fi
    done
    chezmoi --mode file apply "$@"
}
alias cml='~/Projects/configs/linux/link-configs.sh'
alias cmd='chezmoi diff'
alias cme='chezmoi edit'
alias cms='chezmoi status'
alias cmcd='cd "$(chezmoi source-path)"'

# System information
alias mem='free -h'
if (( $+commands[duf] )); then
    alias disk='duf'
else
    alias disk='df -h'
fi
if (( $+commands[dust] )); then
    alias usage='dust'
else
    alias usage='du -h -d 1'
fi

# File operations
alias mkdir='mkdir -p'

# Package inspection
alias packages='pacman -Qe'
alias orphans='pacman -Qdt'
