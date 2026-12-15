# Terminal-independent command transcript. The outer shell owns the private log.
# Set CL_DISABLE=1 before starting a terminal to opt out.
if [[ -o interactive && -z ${ZSH_EXECUTION_STRING:-} && -t 0 && -t 1 &&
      ${CL_DISABLE:-0} != 1 && -z ${CL_SESSION:-} ]] &&
      (( $+commands[script] && $+commands[python3] )) &&
      [[ -x "$HOME/.local/bin/cl-copy" ]]; then
    _cl_umask=$(umask)
    _cl_dir=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/cl.XXXXXXXX") || _cl_dir=""
    if [[ -n $_cl_dir ]]; then
        (
            export CL_SESSION="$_cl_dir"
            umask 077
            trap 'rm -rf -- "$CL_SESSION"' EXIT
            : > "$CL_SESSION/commands"
            : > "$CL_SESSION/output"
            # Do not log raw keyboard input (including non-echoed passwords).
            # Restore the caller's umask for the actual interactive shell.
            export CL_ORIGINAL_UMASK="$_cl_umask"
            script -q -e -f -c 'exec zsh -i' "$CL_SESSION/output"
        )
        exit $?
    fi
    unset _cl_dir _cl_umask
fi

cl() {
    if [[ -z ${CL_SESSION:-} || ${CL_OWNER_PID:-} != $$ ]]; then
        print -u2 'cl: open a fresh recorded Zsh terminal (or remove CL_DISABLE=1).'
        return 1
    fi
    "$HOME/.local/bin/cl-copy" "$@"
}

if [[ -n ${CL_SESSION:-} && -z ${CL_OWNER_PID:-} && -d $CL_SESSION ]]; then
    export CL_OWNER_PID=$$
    if [[ -n ${CL_ORIGINAL_UMASK:-} ]]; then
        umask "$CL_ORIGINAL_UMASK"
        unset CL_ORIGINAL_UMASK
    fi
    typeset -gi _cl_index=0 _cl_active=0
    typeset -g _cl_token="${CL_SESSION:t}"
    _cl_preexec() {
        # Clearing the terminal starts a new transcript, not a new Zsh history.
        if [[ $1 =~ '^[[:space:]]*(c|clear)[[:space:]]*
        if [[ $1 =~ '^[[:space:]]*cl([[:space:]]|$)' ]]; then
            return 0
        fi
        print -rn -- "$1"$'\0' >> "$CL_SESSION/commands" || return 0
        (( ++_cl_index ))
        _cl_active=1
        printf '\033]9999;CL:%s:S:%d\a' "$_cl_token" "$_cl_index"
    }
    _cl_precmd() {
        if (( _cl_active )); then
            printf '\033]9999;CL:%s:E:%d\a' "$_cl_token" "$_cl_index"
            _cl_active=0
        fi
        return 0
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec _cl_preexec
    add-zsh-hook precmd _cl_precmd
fi
 ]]; then
            : > "$CL_SESSION/commands"
            : > "$CL_SESSION/output"
            _cl_index=0
            _cl_active=0
            return 0
        fi
        # cl requests do not consume a history slot.
        if [[ $1 =~ '^[[:space:]]*cl([[:space:]]|$)' ]]; then
            return 0
        fi
        print -rn -- "$1"$'\0' >> "$CL_SESSION/commands" || return 0
        (( ++_cl_index ))
        _cl_active=1
        printf '\033]9999;CL:%s:S:%d\a' "$_cl_token" "$_cl_index"
    }
    _cl_precmd() {
        if (( _cl_active )); then
            printf '\033]9999;CL:%s:E:%d\a' "$_cl_token" "$_cl_index"
            _cl_active=0
        fi
        return 0
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec _cl_preexec
    add-zsh-hook precmd _cl_precmd
fi
