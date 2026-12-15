# Create a directory and enter it
mkcd() {
    mkdir -p -- "$1" && cd -- "$1"
}

# Update package inventory
pkg-save() {
    local dir
    dir="$(chezmoi source-path)/../packages"

    mkdir -p "$dir"

    pacman -Qqen > "$dir/native.txt"
    pacman -Qqem > "$dir/aur.txt"
    pacman -Q > "$dir/installed.txt"
}

# Identify the current machine
machine() {
    printf 'Host: '
    cat /proc/sys/kernel/hostname

    printf 'Kernel: '
    uname -r

    printf 'Session: %s\n' "${XDG_SESSION_TYPE:-unknown}"
}
