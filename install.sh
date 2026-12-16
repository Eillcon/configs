#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
source tools/common.sh
source tools/packages.sh
source tools/deploy.sh
[[ $# -le 1 ]] || die 'Usage: ./install.sh [--apply|--config-only|--diff]'
mode=${1:---plan}
case $mode in --plan|--apply|--config-only|--diff) ;; *) die 'Unknown option';; esac
if [[ $mode == --apply ]]; then
    arch_only
    if ! command -v chezmoi >/dev/null; then sudo pacman -Syu --needed chezmoi; fi
fi
require_chezmoi
workspace
load_selection
load_packages
build_source
preflight
printf 'Selected modules: %s\n' "${MODULES[*]}"
printf 'Native packages: %s\n' "${!NATIVE[*]}"
printf 'AUR packages: %s\n' "${!AUR[*]}"
case $mode in
    --plan) printf 'Managed destinations:\n'; printf '  %s\n' "${TARGETS[@]}"; printf 'Plan only; no files applied.\n' ;;
    --diff) cm_setup; "${CM[@]}" diff ;;
    --apply) arch_only; install_packages; ensure_plugins yes; deploy ;;
    --config-only) (( EUID != 0 )) || die 'Run as regular user'; ensure_plugins no; deploy ;;
esac
