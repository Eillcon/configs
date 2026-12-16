# Native Chezmoi deployment

The earlier Python deployment implementation was unnecessary and incorrectly assumed Foot's generated theme location. Noctalia v5.8.0 upstream source assets/templates/foot/apply.sh uses include=~/.config/foot/themes/noctalia. Mango uses source=~/.config/mango/noctalia.conf. Both are now in the static inputs. The generated files are never overwritten by our configuration application; create-only placeholders cover the first launch. Bash builds the selected source state and uses Chezmoi for TOML parsing, diff and apply; existing files are backed up before explicitly approved application. Existing ~/.local/state/personal-desktop/managed.json is obsolete and ignored, not deleted. No Python code or direct Python package remains; independently selected upstream apps may still depend on it. The optional controller plugin requiring Python remains deferred.

Sources:
- https://github.com/noctalia-dev/noctalia/blob/v5.8.0/assets/templates/foot/apply.sh
- https://github.com/noctalia-dev/noctalia/blob/v5.8.0/assets/templates/mango/apply.sh
- https://www.chezmoi.io/reference/target-types/
- https://www.chezmoi.io/reference/templates/functions/fromToml/
- https://www.chezmoi.io/reference/commands/apply/
