# Personal interactive shell; no plugin framework required.
typeset -U path PATH
export desktop_mise=1 desktop_yazi=1 desktop_starship=1
[[ -r "$HOME/.config/zsh/roles.zsh" ]] && source "$HOME/.config/zsh/roles.zsh"
path=("$HOME/.local/bin" $path)
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_ALL_DUPS SHARE_HISTORY AUTO_CD INTERACTIVE_COMMENTS
bindkey -e
autoload -Uz compinit
compinit
[[ -n ${desktop_editor:-} ]] && export EDITOR="$desktop_editor" VISUAL="$desktop_editor"
[[ -n ${desktop_terminal:-} ]] && export TERMINAL="$desktop_terminal"
[[ -r "$HOME/.config/zsh/aliases.zsh" ]] && source "$HOME/.config/zsh/aliases.zsh"
if (( ${desktop_mise:-0} && $+commands[mise] )); then
    eval "$(mise activate zsh)"
fi
if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh)"
fi
if (( $+commands[fzf] )); then
    source <(fzf --zsh)
fi
if (( ${desktop_yazi:-0} && $+commands[yazi] )); then
    function y() {
        local tmp cwd rc
        tmp=$(mktemp) || return
        {
            yazi "$@" --cwd-file="$tmp"
            rc=$?
            cwd=$(<"$tmp")
            [[ -n "$cwd" && "$cwd" != "$PWD" ]] && builtin cd -- "$cwd"
        } always {
            rm -f -- "$tmp"
        }
        return ${rc:-1}
    }
fi
if (( ${desktop_starship:-0} && $+commands[starship] )); then
    export COLUMNS
    eval "$(starship init zsh)"
fi
[[ -r "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"

[[ -r "$HOME/.config/zsh/copy-last.zsh" ]] && source "$HOME/.config/zsh/copy-last.zsh"
