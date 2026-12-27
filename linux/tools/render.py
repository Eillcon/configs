"""Bounded rendering of selected terminal configuration sources.

Keep appearance values in the shared style source, not duplicated in the
Foot config. Generated output stays in the ephemeral Chezmoi source only.
"""
import json
import shlex
from string import Template

from resolve import require


def render(root, owner, source, target, kind, content, plan):
    text = content.decode("utf-8")
    if kind == "zsh_roles":
        require(owner == plan["roles"]["shell"] and target == ".zshrc",
                "Role environment may only be rendered by the selected shell")
        roles = plan["roles"]
        apps = plan["applications"]
        prefix = ["# Generated from linux/selections.toml; edit the source, not this file.",
                  "desktop_editor=" + shlex.quote(apps[roles["editor"]]["command"]),
                  "desktop_terminal=" + shlex.quote(apps[roles["terminal"]]["command"])]
        for app in ("mise", "yazi", "starship"):
            prefix.append(f"desktop_{app}={int(app in plan['selected'])}")
        return ("\n".join(prefix) + "\n" + text).encode()
    if kind == "foot_base":
        require(owner == "foot" and target == ".config/foot/foot.ini", "Unexpected Foot renderer target")
        style = json.loads((root / "linux/appearance/style.json").read_text())
        font = style["fontMono"]
        size = style["terminalFontSize"]
        padding = style["padding"]
        require(isinstance(font, str) and font and all(c.isalnum() or c in " -_" for c in font),
                "Unsafe terminal font")
        require(type(size) is int and 6 <= size <= 72, "Invalid terminal font size")
        require(type(padding) is int and 0 <= padding <= 100, "Invalid terminal padding")
        return Template(text).substitute(fontMono=font, terminalFontSize=size, padding=padding).encode()
    raise ValueError(f"Unknown renderer: {kind} in {source}")
