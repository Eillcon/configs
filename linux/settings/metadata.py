"""Metadata for typed settings controls; validation remains in canonical resolvers."""
from appearance.generate import STYLE, COLORS, RANGES, PANEL_RANGES

STYLE_ORDER = (
    "backgroundOpacity", "windowOpacity", "inactiveWindowOpacity", "blurEnabled",
    "blurSize", "blurPasses", "refractionEnabled", "radius", "windowRadius", "borderWidth", "padding",
    "gapInner", "gapOuter", "fontFamily", "fontMono", "terminalFontSize",
    "animationMs", "shadowEnabled", "cursorSize", "cursorTheme", "iconTheme",
    "promptGradient", "promptGradientStep",
)
COLOR_ORDER = ("accent", "accentHover", "accentText", "background", "surface",
               "surfaceHover", "border", "text", "textMuted", "red", "green", "yellow", "blue")
PANEL_ORDER = ("opacity", "height", "spacing", "sideMargin", "islandWidth",
               "notchRadius", "clockFontPixels", "dateFontPixels", "workspaceAppearance", "workspaceDot",
               "sideTopInset", "workspaceActiveWidth", "workspaceSpacing", "workspacePadding",
               "trayPadding", "clockFormat", "dateFormat")
DESCRIPTIONS = {
    "promptGradient": "Target colour for the Starship segments, starting from the active accent.",
    "promptGradientStep": "Percentage points mixed towards the target per visible segment.",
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
    "cursorSize": "Cursor size previews on the compositor and GTK; clients using private cursor caches may need reopening.",
    "cursorTheme": "Installed cursor theme. Hyprland reloads both Hyprcursor and XCursor themes; GTK uses its own cursor settings.",
    "iconTheme": "Installed icon theme for themed application icons. Shell changes do not require a restart.",
    "opacity": "Opacity of the base panel and island surfaces; 1 is opaque.",
    "height": "Reserved height of the resting panel.",
    "spacing": "Gap between the grouped panel capsules.",
    "sideMargin": "Side capsule edge margin.",
    "islandWidth": "Width of the resting island.",
    "notchRadius": "Radius of the outward island join.",
    "clockFontPixels": "Clock text size in pixels.",
    "dateFontPixels": "Date text size in pixels.",
    "workspaceAppearance": "Workspace indicators for the selected theme or shared preset. Choose dots, numbers or custom labels.",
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
LABELS = {"promptGradient":"Prompt gradient", "promptGradientStep":"Prompt gradient increment", "workspaceAppearance":"Workspace indicators", "fontFamily":"Interface font", "fontMono":"Monospace font", "terminalFontSize":"Text size", "backgroundOpacity":"Surface opacity", "radius":"Corner radius", "blurEnabled":"Blur", "shadowEnabled":"Window shadows", "animationMs":"Animation duration", "cursorTheme":"Cursor theme", "iconTheme":"Icon theme", "gapInner":"Window spacing", "gapOuter":"Screen edge spacing", "preset":"Appearance preset"}
PICKERS = {"fontFamily", "fontMono", "cursorTheme", "iconTheme"}
ADVANCED = {"blurSize", "blurPasses", "borderWidth", "sideTopInset", "workspaceActiveWidth",
            "workspacePadding", "trayPadding", "accentText", "accentHover", "surfaceHover"}


# Component overrides only expose tokens with a real consumer. Global tokens
# still apply to all implementing components; existing legacy overrides remain resettable.
CHROME = {"backgroundOpacity","radius","borderWidth","padding","fontFamily","fontMono","terminalFontSize","animationMs"}
SCOPE_FIELDS = {
    "style": {
        "hyprland": {"windowOpacity","inactiveWindowOpacity","blurEnabled","blurSize","blurPasses","refractionEnabled","windowRadius","borderWidth","gapInner","gapOuter","shadowEnabled","cursorSize","cursorTheme"},
        "panel": CHROME | {"blurEnabled","iconTheme"},
        "island": CHROME | {"blurEnabled","iconTheme"},
        "settings": CHROME - {"fontMono"},
        "hover": {"radius"},
        "tooltip": CHROME - {"fontMono","animationMs"},
        "capture": CHROME,
        "calculator": CHROME - {"fontMono"},
        "foot": {"fontMono","terminalFontSize","padding","backgroundOpacity","blurEnabled"},
        "starship": {"promptGradient","promptGradientStep"},
    },
    "colors": {
        "hyprland": {"accent","border"},
        "panel": {"background","border","accent","text","textMuted","red"},
        "island": set(COLORS), "settings":set(COLORS), "capture":set(COLORS), "calculator":set(COLORS),
        "hover": {"surfaceHover"},
        "tooltip": {"background","border","text"},
        "foot": {"background","text","accent","accentText","red","green","yellow","blue"},
        "starship": {"accent","text","background","red"},
        "yazi": {"background","text","textMuted","accent","red","green","yellow","blue"},
        "zed": {"background","surface","surfaceHover","border","text","textMuted","accent","red","green","yellow","blue"},
    },
}
LIVE_HINTS = {
    "promptGradient":"Open Foot terminals recolour immediately, including the visible prompt.",
    "promptGradientStep":"Open Foot terminals recolour immediately, including the visible prompt.",
    "fontMono":"Existing Foot sessions keep their font; new sessions use this value.",
    "terminalFontSize":"Existing Foot sessions keep their font size; shell text updates live.",
    "cursorTheme":"Live preview requires installed cursor themes at both ends; GTK theme preview requires XCursor at both ends.",
    "cursorSize":"Compositor and GTK cursor size update live; clients that cache cursors may need reopening.",
    "refractionEnabled":"Requires the compatible Hyprglass plugin to be loaded.",
    "iconTheme":"Launcher and notification icons update live; other native applications may not.",
}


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
    result["scopes"] = sorted(name for name, keys in SCOPE_FIELDS.get(group, {}).items() if key in keys)
    if key in LIVE_HINTS: result["liveHint"]=LIVE_HINTS[key]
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
    if key == "promptGradient":
        result.update(kind="choice", control="select", choices=["foreground","background","light","dark"])
        result.pop("pattern", None)
    if key == "workspaceAppearance":
        result.update(kind="choice", control="select", choices=["dots","numbers","labels"])
        result.pop("pattern", None)
    if bounds:
        result.update(minimum=bounds[0], maximum=bounds[1], step=1,
                      unit="ms" if key == "animationMs" else "pt" if key == "terminalFontSize" else
                      "%" if key == "promptGradientStep" else "" if key == "blurPasses" else "px")
    elif kind is float:
        # Resolver accepts 0 < value <= 1; exact input need not be on slider increments.
        result.update(minimum=0, maximum=1, exclusiveMinimum=True, step=0.01, unit="%", displayScale=100)
    return result


def appearance_metadata():
    return {group: [field(key, group) for key in keys] for group, keys in
            (("style", STYLE_ORDER), ("colors", COLOR_ORDER), ("panel", PANEL_ORDER), ("preset", ("preset",)), ("wallpaper", ("wallpaper",)))}
