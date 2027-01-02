# Privilege escalation
alias s='sudo '

# Package management
alias p='pacman'            # Package manager
alias pi='pacman -Syu'       # Install with a full upgrade; avoid partial upgrades
alias pu='pacman -Rns'       # Uninstall package
alias pp='pacman -Q'         # List installed packages
alias pf='pacman -Ss'        # Find package
alias pd='pacman -Si'        # Package details
# Update the OS through CachyOS, then check/offer a targeted Quickshell repair.
us() {
    sudo pacman -Syu "$@" || return $?
    python3 "$HOME/configs/linux/tools/quickshell_compat.py" --repair
}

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

# Personal configuration workflow (run from any directory).
cpull() {
    (cd "$HOME/configs" && ./linux/install.sh --pull "$@") || return $?
    if (( $+functions[_cl_precmd] )); then _cl_precmd; fi
    exec zsh -i
}

csync() {
    (cd "$HOME/configs" && ./linux/sync.sh --home --apply "$@") || return $?
    if (( $+functions[_cl_precmd] )); then _cl_precmd; fi
    exec zsh -i
}

cdiff() (
    cd "$HOME/configs" || return
    ./linux/sync.sh --home --dry-run "$@"
)

cpush() (
    cd "$HOME/configs" || return
    local message="$*"
    if [[ -z "${message//[[:space:]]/}" ]]; then
        read "message?Commit message: " || return 1
    fi
    if [[ -z "${message//[[:space:]]/}" ]]; then
        print -u2 'A non-empty commit message is required.'
        return 2
    fi
    git status --short || return
    git --no-pager diff HEAD || return
    local answer
    read "answer?Stage all changes (including untracked files) and review? [y/N] " || return 1
    [[ "$answer" == [yY] ]] || return 1
    git add -A || return
    git --no-pager diff --cached || return
    read "answer?Commit and push these staged changes? [y/N] " || return 1
    [[ "$answer" == [yY] ]] || return 1
    git commit -m "$message" && git push
)
