"""Metadata for typed settings controls; validation remains in canonical resolvers."""
from appearance.generate import STYLE, COLORS, RANGES, PANEL_RANGES

STYLE_ORDER = (
    "backgroundOpacity", "windowOpacity", "inactiveWindowOpacity", "blurEnabled",
    "blurSize", "blurPasses", "radius", "windowRadius", "borderWidth", "padding",
    "gapInner", "gapOuter", "fontFamily", "fontMono", "terminalFontSize",
    "animationMs", "shadowEnabled", "cursorSize", "cursorTheme", "iconTheme",
)
COLOR_ORDER = ("accent", "accentHover", "accentText", "background", "surface",
               "surfaceHover", "border", "text", "textMuted", "red", "green", "yellow", "blue")
PANEL_ORDER = ("opacity", "height", "spacing", "sideMargin", "islandWidth",
               "notchRadius", "clockFontPixels", "dateFontPixels", "workspaceDot",
               "sideTopInset", "workspaceActiveWidth", "workspaceSpacing", "workspacePadding",
               "trayPadding", "clockFormat", "dateFormat")
DESCRIPTIONS = {
    "backgroundOpacity": "Opacity of themed surfaces. 1 is opaque.",
    "windowOpacity": "Opacity of focused compositor windows; applied on desktop refresh.",
    "inactiveWindowOpacity": "Opacity of unfocused compositor windows.",
    "blurEnabled": "Enable supported blur; compositor changes require Apply.",
    "blurSize": "Radius of the compositor blur kernel.",
    "blurPasses": "Number of compositor blur passes.",
    "radius": "Corner radius of themed shell elements.",
    "windowRadius": "Corner radius of compositor windows, independent of shell rounding.",
    "borderWidth": "Width of the theme border.",
    "padding": "Spacing inside surfaces and controls. Settings safety chrome limits its own padding.",
    "gapInner": "Space between tiled windows.",
    "gapOuter": "Space between windows and the display edge.",
    "fontFamily": "Font family used by proportional interface text.",
    "fontMono": "Monospace font family for compatible adapters.",
    "terminalFontSize": "Shared text size used by supported shell and terminal adapters.",
    "animationMs": "Shared animation duration. Zero disables applicable animations.",
    "shadowEnabled": "Enable supported window shadows.",
    "cursorSize": "Cursor size used by compatible adapters.",
    "cursorTheme": "Installed cursor theme name.",
    "iconTheme": "Installed icon theme name.",
    "opacity": "Opacity of the base panel and island surfaces; 1 is opaque.",
    "height": "Reserved height of the resting panel.",
    "spacing": "Gap between the grouped panel capsules.",
    "sideMargin": "Side capsule edge margin.",
    "islandWidth": "Width of the resting island.",
    "notchRadius": "Radius of the outward island join.",
    "clockFontPixels": "Clock text size in pixels.",
    "dateFontPixels": "Date text size in pixels.",
    "workspaceDot": "Diameter of an inactive workspace indicator.",
    "sideTopInset": "Inset of side capsules; must be smaller than panel height.",
    "workspaceActiveWidth": "Width of the active workspace indicator; must fit the workspace dot.",
    "workspaceSpacing": "Space between workspace indicators.",
    "workspacePadding": "Padding within the workspace capsule.",
    "trayPadding": "Padding within the system tray.",
    "clockFormat": "Qt date/time format for the clock.",
    "dateFormat": "Qt date/time format for the date.",
    "preset": "Choose the source preset which the current theme inherits.",
}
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
    if group == "style" and kind is str:
        result["pattern"] = r"^[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}$"
    if group == "panel" and kind is str:
        result["pattern"] = r"^[ -~]{1,32}$"
    if group == "colors":
        result["kind"] = "color"
    if group == "preset":
        result["kind"] = "choice"
    if bounds:
        result.update(minimum=bounds[0], maximum=bounds[1], step=1,
                      unit="ms" if key == "animationMs" else "pt" if key == "terminalFontSize" else
                      "" if key == "blurPasses" else "px")
    elif kind is float:
        # Resolver accepts 0 < value <= 1; exact input need not be on slider increments.
        result.update(minimum=0, maximum=1, exclusiveMinimum=True, step=0.01, unit="")
    return result


def appearance_metadata():
    return {group: [field(key, group) for key in keys] for group, keys in
            (("style", STYLE_ORDER), ("colors", COLOR_ORDER), ("panel", PANEL_ORDER), ("preset", ("preset",)))}
