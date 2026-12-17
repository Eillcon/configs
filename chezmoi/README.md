# Chezmoi deployment

This is the Chezmoi source root. Canonical configurations remain in linux/, apps/ and hardware/ at the repository root. Add managed target templates here as configurations become functional; do not maintain duplicate editable configuration copies. Templates must respect defaults.toml and the chosen hardware profile. Generated theme outputs and mutable runtime state must not overwrite canonical source files. System-wide files require explicit privileged installation, not a root Chezmoi run.

No deployment targets are enabled yet. Do not deploy empty placeholders.
