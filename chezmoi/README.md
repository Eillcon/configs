# Chezmoi deployment

Run `../sync.sh` (or `./sync.sh` from the repository root). The wrapper passes
the resolved profile and application plan as template data, with a separate
local config and state. The templates include the canonical configuration
files from the sibling apps/, linux/ and hardware/ directories.

The current targets are Foot and the selected monitor configuration.
The ignore template skips inactive applications and empty sources. The
directory-wide Hyprland ignore rule currently covers its only target, monitors;
extend this rule when the compositor entry point is implemented. No empty
placeholders or system-wide files are deployed.

Add one template per functional target and use conditional ignore rules as
needed. Generated theme outputs and mutable runtime state must remain outside
canonical sources. System-wide files require explicit privileged installation.
