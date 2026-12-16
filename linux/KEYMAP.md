# Approved desktop keymap — 16 December 2026

Super handles desktop/workspaces; Alt handles individual windows. Arrow keys are the current directional input; the two modifier groups remain editable. No window or layout cycling.

## Windows

| Shortcut | Action |
|---|---|
| Alt + arrows | Focus |
| Alt + Shift + arrows | Move |
| Alt + Ctrl + arrows | Resize (native Mango resize behaviour) |
| Alt + Q / Super + Q | Close |
| Alt + F | Toggle floating |
| Alt + Shift + F | Toggle fullscreen |
| Alt + M | Maximise |
| Alt + N | Minimise |
| Alt + Shift + N | Restore minimised |
| Alt + Tab | Visual window overview |
| Alt + left/right mouse drag | Move/resize |

## Workspaces

| Shortcut | Action |
|---|---|
| Super + 1–9 | Switch |
| Alt + 1–9 | Move and follow |
| Alt + Shift + 1–9 | Move without following |
| Super + Left/Right | Previous/next |
| Super + Tab | Workspace overview |
| Super + Shift + Tab | Numbered layout selector |

The selector displays eight documented Mango layouts. Press a number or click; reorder or hide layouts in the selector and save to the authoritative desktop.json. Layouts are applied to the current workspace using Mango's existing setlayout action. The preview is schematic, not a screenshot. No global number bindings for layouts.

## Applications and system

| Shortcut | Action |
|---|---|
| Super tap | Universal launcher |
| Super + Enter | Foot |
| Super + E | Yazi in Foot (optional app) |
| Super + B | Brave (optional app) |
| Super + V | Clipboard history |
| Super + S | Region screenshot (grim/slurp) |
| Super + Shift + S | Manual recording controls (no automatic start) |
| Super + L | Lock |
| Super + Space | Quick settings |
| Super + N | Notifications |
| Super + T | Theme selector |
| Super + / | Searchable shortcut reference |
| Super + P | Power menu |

No dedicated performance overlay binding. Other functions remain accessible through launcher/panel. Alt+Space remains a fallback when the VM host intercepts Super tap. Existing hardware volume keys and trackpad gestures are retained.

## Recovery

Super+Ctrl+R reloads Mango; Super+Ctrl+Shift+Q exits the normal session. The independent rescue config retains its own Alt+Enter terminal and Super+M exit. Ctrl+Alt+F3 is the OS TTY route. Do not test lock or exit without a recovery login.

Source: chezmoi/dot_config/mango/config.conf; inspect and edit via the existing shortcut editor or repository. Live Super-tap suppression after chords, both workspace move behaviours, overlay focus, resize semantics, optional app availability and screenshot/recording backends need VM validation. Gaming-specific suppression is not implemented by this keymap. Feature pruning is a separate source cleanup.

Recovery revision: the original rollout coincided with empty Git objects and working files; its test script also contained a duplicated block. The test runner was rebuilt from the validated rollback version. Verify the Git object database and clean working tree before updating. Native Mango overview remains unchanged; no compositor patch.
