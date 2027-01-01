# Terminal-independent command transcript. The outer shell owns the private log.
# Set CL_DISABLE=1 before starting a terminal to opt out.
# A new terminal may inherit a recorded shell environment. Only reuse it on the same PTY.
if [[ -n ${CL_OWNER_PID:-} && ${CL_OWNER_TTY:-} != "$(tty 2>/dev/null)" ]]; then
    unset CL_SESSION CL_OWNER_PID CL_OWNER_TTY CL_ORIGINAL_UMASK CL_ACTIVE_INDEX
fi
if [[ -o interactive && -z ${ZSH_EXECUTION_STRING:-} && -t 0 && -t 1 &&
      ${CL_DISABLE:-0} != 1 && -z ${CL_SESSION:-} ]] &&
      (( $+commands[script] && $+commands[python3] )) &&
      [[ -r "$HOME/.local/bin/cl-copy" ]]; then
    _cl_umask=$(umask)
    _cl_dir=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/cl.XXXXXXXX") || _cl_dir=""
    if [[ -n $_cl_dir ]]; then
        (
            export CL_SESSION="$_cl_dir"
            umask 077
            trap 'rm -rf -- "$CL_SESSION"' EXIT
            : > "$CL_SESSION/commands"
            : > "$CL_SESSION/prompts"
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
    python3 "$HOME/.local/bin/cl-copy" "$@"
}

if [[ -n ${CL_SESSION:-} && -d $CL_SESSION &&
      ( -z ${CL_OWNER_PID:-} || ${CL_OWNER_PID:-} == "$$" ) ]] &&
      (( ! $+functions[_cl_preexec] )); then
    export CL_OWNER_PID=$$
    export CL_OWNER_TTY="$(tty)"
    if [[ -n ${CL_ORIGINAL_UMASK:-} ]]; then
        umask "$CL_ORIGINAL_UMASK"
        unset CL_ORIGINAL_UMASK
    fi
    # exec zsh preserves the owner PID and transcript but loses shell hooks.
    # Resume numbering from the existing NUL-delimited command log.
    typeset -gi _cl_index=0 _cl_active=0
    _cl_index=$(python3 -c 'import sys; print(open(sys.argv[1], "rb").read().count(b"\0"))' "$CL_SESSION/commands") || _cl_index=0
    typeset -g _cl_token="${CL_SESSION:t}"
    # Same-process exec preserves the pending index in the environment.
    # Close it at the new shell's first prompt if a reload did not close it.
    if [[ ${CL_ACTIVE_INDEX:-} == "$_cl_index" && $_cl_index -gt 0 ]]; then
        _cl_active=1
    else
        unset CL_ACTIVE_INDEX
    fi
    _cl_preexec() {
        # Clipboard requests are not useful transcript entries. In particular,
        # a second cl must still copy the last real command, not the first cl.
        local copy_pattern='^[[:space:]]*cl([[:space:]]|$)'
        [[ $1 =~ $copy_pattern ]] && return 0
        # Clear only the copy-last transcript; keep ordinary Zsh history.
        local clear_pattern='^[[:space:]]*(c|clear)[[:space:]]*$'
        if [[ $1 =~ $clear_pattern ]]; then
            : > "$CL_SESSION/commands"
            : > "$CL_SESSION/prompts"
            : > "$CL_SESSION/output"
            _cl_index=0
            _cl_active=0
            unset CL_ACTIVE_INDEX
            return 0
        fi
        print -rn -- "$1"$'\0' >> "$CL_SESSION/commands" || return 0
        # Expand the configured prompt while still in the command's original directory.
        # Store separately so prompt escape codes cannot interfere with transcript markers.
        { print -Pn -- "$PROMPT"; printf '\0'; } >> "$CL_SESSION/prompts"
        (( ++_cl_index ))
        _cl_active=1
        export CL_ACTIVE_INDEX="$_cl_index"
        printf '\033]9999;CL:%s:S:%d\a' "$_cl_token" "$_cl_index"
    }
    _cl_precmd() {
        if (( _cl_active )); then
            printf '\033]9999;CL:%s:E:%d\a' "$_cl_token" "$_cl_index"
            _cl_active=0
            unset CL_ACTIVE_INDEX
        fi
        return 0
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec _cl_preexec
    add-zsh-hook precmd _cl_precmd
fi
