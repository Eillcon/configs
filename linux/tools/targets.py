"""Collect explicitly owned, selected regular files for Chezmoi source staging."""
from pathlib import Path, PurePosixPath
import re

from resolve import read, require, table
from render import render, generate, resolve_appearance, wallpapers

# No generated scripts, removals, directories with exact semantics, or secrets.
PART = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]*")
ATTRIBUTES = ("after_", "before_", "create_", "dot_", "empty_", "encrypted_",
              "exact_", "executable_", "external_", "literal_", "modify_", "once_",
              "onchange_", "private_", "readonly_", "remove_", "run_", "symlink_")
SUFFIXES = (".tmpl", ".literal", ".age", ".asc")


def path_parts(value):
    require(isinstance(value, str) and value and "\\" not in value, "Invalid path")
    parts = value.split("/")
    require(all(p not in ("", ".", "..") for p in parts), f"Unsafe path: {value}")
    return parts


def target_parts(value):
    parts = path_parts(value)
    allowed = (parts == [".zshrc"] or (len(parts) >= 2 and parts[0] == ".config")
               or (len(parts) >= 3 and parts[0] == ".local" and parts[1] in ("bin", "share")))
    require(allowed, f"Target outside supported home config roots: {value}")
    require(all(PART.fullmatch(p) and not p.startswith(ATTRIBUTES) and
                not p.endswith(SUFFIXES) for p in parts[1:]), f"Unsafe Chezmoi name: {value}")
    require(not (parts[0] == ".config" and parts[1:2] == ["chezmoi"]),
            "Cannot manage Chezmoi's own configuration")
    return parts


def source_name(target):
    parts = target_parts(target)
    return Path("dot_" + parts[0][1:], *parts[1:])


def regular_source(folder, value):
    parts = path_parts(value)
    current = folder
    for part in parts:
        require(PART.fullmatch(part), f"Unsafe source name: {value}")
        current = current / part
        require(not current.is_symlink(), f"Symlink source: {current}")
    require(current.is_file(), f"Missing deployment source: {current}")
    require(current.stat().st_nlink == 1, f"Hard-linked deployment source: {current}")
    return current


def collect(root, plan, theme="f40", palette="fixed", wallpaper=None):
    assets = wallpapers(root)
    plan = {**plan, "appearance": resolve_appearance(root, theme, palette, wallpaper, assets)}
    result = {}
    deferred = []
    modules = []
    for owner in plan["selected"]:
        folders = [base / owner for base in (root / "apps", root / "linux/components")
                   if (base / owner / "module.toml").is_file()]
        require(len(folders) == 1, f"Ambiguous module owner: {owner}")
        modules.append((owner, folders[0]))
    modules.append((plan["system"]["compositor"], root / "linux" / plan["system"]["compositor"]))
    modules.append(("appearance", root / "linux/appearance"))
    modules.append(("quickshell", root / "linux/quickshell"))
    for owner, folder in modules:
        require(not folder.is_symlink() and not folder.parent.is_symlink(), "Symlink module directory")
        manifest = folder / "deploy.toml"
        require(not manifest.is_symlink(), f"Symlink deployment manifest: {manifest}")
        if not manifest.exists():
            deferred.append(owner)
            continue
        data = table(read(manifest), {"files", "render", "generated"}, owner, {"files"})
        files = data["files"]
        renders = data.get("render", {})
        require(isinstance(files, dict), f"{owner}: files must be a table")
        require(isinstance(renders, dict) and set(renders) <= set(files), f"{owner}: invalid renderer mapping")
        for source, target in files.items():
            target_parts(target)
            require(target not in result, f"Duplicate deployment target: {target}")
            p = regular_source(folder, source)
            content = p.read_bytes()
            require(content.strip(), f"Empty deployment source: {p}")
            if source in renders:
                content = render(root, owner, source, target, renders[source], content, plan)
            result[target] = (owner, content)
        generated = data.get("generated", {})
        require(isinstance(generated, dict), f"{owner}: generated must be a table")
        for target, kind in generated.items():
            target_parts(target)
            require(target not in result, f"Duplicate deployment target: {target}")
            content = generate(root, owner, target, kind, plan)
            require(content.strip(), f"Empty generated target: {target}")
            result[target] = (owner, content)
    for name, content in assets.items():
        target = f".local/share/wallpapers/{name}.webp"
        target_parts(target)
        require(target not in result, f"Duplicate deployment target: {target}")
        result[target] = ("appearance", content)
    paths = sorted(result)
    for target in paths:
        require(not any(target.startswith(other + "/") for other in paths if other != target),
                f"File/directory target collision: {target}")
    return result, deferred


def stage(source, targets):
    """Build an ephemeral Chezmoi source: files only, never scripts or removals."""
    for target, (_, content) in targets.items():
        path = source / source_name(target)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
