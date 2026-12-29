"""Metadata for typed settings controls; validation remains in canonical resolvers."""
from appearance.generate import STYLE, COLORS, RANGES, PANEL_RANGES

STYLE_ORDER = (
    "backgroundOpacity", "windowOpacity", "inactiveWindowOpacity", "blurEnabled",
    "blurSize", "blurPasses", "refractionEnabled", "radius", "windowRadius", "borderWidth", "padding",
    "gapInner", "gapOuter", "fontFamily", "fontMono", "terminalFontSize",
    "animationMs", "shadowEnabled", "cursorSize", "cursorTheme", "iconTheme",
)
COLOR_ORDER = ("accent", "accentHover", "accentText", "background", "surface",
               "surfaceHover", "border", "text", "textMuted", "red", "green", "yellow", "blue")
PANEL_ORDER = ("opacity", "height", "spacing", "sideMargin", "islandWidth",
               "notchRadius", "clockFontPixels", "dateFontPixels", "workspaceAppearance", "workspaceDot",
               "sideTopInset", "workspaceActiveWidth", "workspaceSpacing", "workspacePadding",
               "trayPadding", "clockFormat", "dateFormat")
DESCRIPTIONS = {
    "backgroundOpacity": "Opacity of themed surfaces. 1 is opaque.",
    "windowOpacity": "Opacity of focused compositor windows; previews in Hyprland.",
    "inactiveWindowOpacity": "Opacity of unfocused compositor windows.",
    "blurEnabled": "Enable supported compositor blur; previews in Hyprland.",
    "blurSize": "Radius of the compositor blur kernel.",
    "refractionEnabled": "Optional Hyprglass refraction previews only if the compatible plugin is already loaded.",
    "blurPasses": "Number of compositor blur passes.",
    "radius": "Corner radius of themed shell elements.",
    "windowRadius": "Corner radius of compositor windows, independent of shell rounding.",
    "borderWidth": "Width of the theme border.",
    "padding": "Spacing inside surfaces and controls. Settings preview safe values and retain recovery geometry for extremes.",
    "gapInner": "Space between tiled windows.",
    "gapOuter": "Space between windows and the display edge.",
    "fontFamily": "Interface font previews throughout the shell, including ordinary settings controls.",
    "fontMono": "Monospace font previews in shell controls and new terminal sessions; existing Foot font is unchanged.",
    "terminalFontSize": "Shared shell text size previews live; terminal font changes affect new sessions.",
    "animationMs": "Shared animation duration. Zero disables applicable animations.",
    "shadowEnabled": "Enable supported window shadows.",
    "cursorSize": "Cursor size updates compositor launch environment; existing native clients may need restart.",
    "cursorTheme": "Installed XCursor theme. New clients use the updated environment; existing native clients may need restart.",
    "iconTheme": "Installed icon theme. Used when the shell next starts; theme switches never restart it just for icons.",
    "opacity": "Opacity of the base panel and island surfaces; 1 is opaque.",
    "height": "Reserved height of the resting panel.",
    "spacing": "Gap between the grouped panel capsules.",
    "sideMargin": "Side capsule edge margin.",
    "islandWidth": "Width of the resting island.",
    "notchRadius": "Radius of the outward island join.",
    "clockFontPixels": "Clock text size in pixels.",
    "dateFontPixels": "Date text size in pixels.",
    "workspaceAppearance": "Workspace indicators for the active theme only. Choose dots, numbers or custom labels.",
    "workspaceDot": "Diameter of an inactive workspace indicator.",
    "sideTopInset": "Inset of side capsules; must be smaller than panel height.",
    "workspaceActiveWidth": "Width of the active workspace indicator; must fit the workspace dot.",
    "workspaceSpacing": "Space between workspace indicators.",
    "workspacePadding": "Padding within the workspace capsule.",
    "trayPadding": "Padding within the system tray.",
    "clockFormat": "Qt date/time format for the clock.",
    "dateFormat": "Qt date/time format for the date.",
    "preset": "Choose the source preset which the current theme inherits.",
    "wallpaper": "Choose an independent wallpaper asset saved in this theme.",
}
LABELS = {"workspaceAppearance":"Workspace indicators", "fontFamily":"Interface font", "fontMono":"Monospace font", "terminalFontSize":"Text size", "backgroundOpacity":"Surface opacity", "radius":"Corner radius", "blurEnabled":"Blur", "shadowEnabled":"Window shadows", "animationMs":"Animation duration", "cursorTheme":"Cursor theme", "iconTheme":"Icon theme", "gapInner":"Window spacing", "gapOuter":"Screen edge spacing", "preset":"Appearance preset"}
PICKERS = {"fontFamily", "fontMono", "cursorTheme", "iconTheme"}
ADVANCED = {"blurSize", "blurPasses", "borderWidth", "sideTopInset", "workspaceActiveWidth",
            "workspacePadding", "trayPadding", "accentText", "accentHover", "surfaceHover"}


def field(key, group):
    if group == "style":
        kind = STYLE[key]
        bounds = RANGES.get(key)
    elif group == "panel":
        kind = float if key == "opacity" else int if key in PANEL_RANGES else str
        bounds = PANEL_RANGES.get(key)
    elif group == "colors":
        assert key in COLORS
        kind, bounds = str, None
    else:
        kind, bounds = str, None
    result = {"key": key, "kind": {int:"integer", float:"decimal", bool:"boolean", str:"string"}[kind],
              "description": DESCRIPTIONS.get(key, "Semantic theme colour: " + key + "."),
              "advanced": key in ADVANCED}
    result["label"] = LABELS.get(key, __import__("re").sub(r"(?<=[a-z])(?=[A-Z])", " ", key).capitalize())
    if key in PICKERS:
        result["control"] = "select"
        result["previewFont"] = key.startswith("font")
    elif kind is bool:
        result["control"] = "switch"
    elif kind in (int, float):
        result["control"] = "stepper" if key == "blurPasses" else "slider"
    elif group == "colors":
        result["control"] = "color"
    else:
        result["control"] = "select" if group in ("preset", "wallpaper") else "text"
    if group == "style" and kind is str:
        result["pattern"] = r"^[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}$"
    if group == "panel" and kind is str:
        result["pattern"] = r"^[ -~]{1,32}$"
    if group == "colors":
        result["kind"] = "color"
    if group in ("preset", "wallpaper"):
        result["kind"] = "choice"
    if key == "workspaceAppearance":
        result.update(kind="choice", control="select", choices=["dots","numbers","labels"])
        result.pop("pattern", None)
    if bounds:
        result.update(minimum=bounds[0], maximum=bounds[1], step=1,
                      unit="ms" if key == "animationMs" else "pt" if key == "terminalFontSize" else
                      "" if key == "blurPasses" else "px")
    elif kind is float:
        # Resolver accepts 0 < value <= 1; exact input need not be on slider increments.
        result.update(minimum=0, maximum=1, exclusiveMinimum=True, step=0.01, unit="%", displayScale=100)
    return result


def appearance_metadata():
    return {group: [field(key, group) for key in keys] for group, keys in
            (("style", STYLE_ORDER), ("colors", COLOR_ORDER), ("panel", PANEL_ORDER), ("preset", ("preset",)), ("wallpaper", ("wallpaper",)))}
