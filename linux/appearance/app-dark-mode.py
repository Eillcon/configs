"""Apply the desktop's application dark defaults without replacing user INI files."""
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile


def set_ini(home, relative, section, settings):
    path = home / relative
    for part in (path, *path.parents):
        if part == home:
            break
        if part.is_symlink():
            raise ValueError(f"Refusing symlink: {part}")
    if path.exists() and (not path.is_file() or path.stat().st_nlink != 1):
        raise ValueError(f"Not a regular single-link file: {path}")
    original = path.read_text(encoding="utf-8") if path.exists() else ""
    lines = original.splitlines(keepends=True)
    start = next((i for i, line in enumerate(lines)
                  if line.strip() == f"[{section}]"), None)
    if start is None:
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        lines.append(f"[{section}]\n")
        start = len(lines) - 1
    end = next((i for i in range(start + 1, len(lines))
                if re.match(r"\s*\[", lines[i])), len(lines))
    pending = dict(settings)
    for i in range(start + 1, end):
        key, separator, value = lines[i].partition("=")
        key = key.strip()
        if separator and key in settings:
            if value.strip() != settings[key]:
                lines[i] = f"{key}={settings[key]}\n"
            pending.pop(key, None)
    if pending:
        if not lines[end - 1].endswith("\n"):
            lines[end - 1] += "\n"
        lines[end:end] = [f"{key}={value}\n" for key, value in pending.items()]
    result = "".join(lines)
    if result == original:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent,
                                     delete=False) as temporary:
        try:
            temporary.write(result)
            temporary.close()
            os.chmod(temporary.name, mode)
            os.replace(temporary.name, path)
        finally:
            Path(temporary.name).unlink(missing_ok=True)


def apply(home):
    set_ini(home, ".config/gtk-3.0/settings.ini", "Settings", {
        "gtk-theme-name": "Adwaita-dark",
        "gtk-application-prefer-dark-theme": "1",
    })
    set_ini(home, ".config/gtk-4.0/settings.ini", "Settings", {
        "gtk-application-prefer-dark-theme": "1",
    })
    set_ini(home, ".config/qt6ct/qt6ct.conf", "Appearance", {
        "style": "Fusion",
        "custom_palette": "true",
        "color_scheme_path": "/usr/share/qt6ct/colors/darker.conf",
    })
    schema = "org.gnome.desktop.interface"
    for key, value in (("color-scheme", "prefer-dark"), ("gtk-theme", "Adwaita-dark")):
        current = subprocess.run(["gsettings", "get", schema, key],
                                 check=True, capture_output=True, text=True, timeout=10)
        if current.stdout.strip() != repr(value):
            subprocess.run(["gsettings", "set", schema, key, value],
                           check=True, timeout=10)


if __name__ == "__main__":
    if os.geteuid() == 0:
        raise SystemExit("Run application appearance setup as the desktop user, not root.")
    apply(Path.home())
