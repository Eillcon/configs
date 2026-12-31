// Settings-only recovery geometry; never mutate the theme or other surfaces.
function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value))
}

function component(appearance) {
    return appearance.components.settings || appearance.components.island ||
        {style: appearance.style, colors: appearance.colors, variant: "default"}
}

function safeProfile(active, original, screenWidth, screenHeight) {
    const current = component(active)
    const source = component(original || active)
    const compact = screenHeight < 680 || screenWidth < 850
    // Ordinary values preview in the real settings controls; extreme values retain
    // the committed recovery geometry rather than making controls unreachable.
    function safe(key, low, high) {
        const v=current.style[key]
        return Number.isFinite(v) && v>=low && v<=high ? v : clamp(source.style[key],low,high)
    }
    const style = Object.assign({}, current.style, {
        // Editing geometry must not move or destroy its own recovery controls.
        padding: safe("padding", 3, compact ? 7 : 12),
        terminalFontSize: safe("terminalFontSize", 9, compact ? 10 : 14),
        radius: safe("radius", 0, 12),
        borderWidth: safe("borderWidth", 0, 2),
        animationMs: safe("animationMs", 0, 250),
        fontFamily: current.style.fontFamily || source.style.fontFamily,
        backgroundOpacity: current.style.backgroundOpacity
    })
    return {style: style, colors: current.colors, variant: current.variant, recoveryChrome: true}
}

function validValue(spec, value) {
    if (value === null) return true // explicit inheritance/reset; resolver validates resulting profile
    if (spec.kind === "boolean") return typeof value === "boolean"
    if (spec.kind === "color") return /^#[0-9a-fA-F]{6}$/.test(String(value))
    if (spec.kind === "choice") return typeof value === "string" && value.length > 0 && (!spec.choices || spec.choices.includes(value))
    if (spec.kind === "integer" || spec.kind === "decimal") {
        if (typeof value !== "number" && (typeof value !== "string" || !/^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$/.test(value.trim()))) return false
        const n = Number(value)
        return Number.isFinite(n) && (spec.kind !== "integer" || Number.isInteger(n)) &&
            (spec.exclusiveMinimum ? n > spec.minimum : n >= spec.minimum) && n <= spec.maximum
    }
    return typeof value === "string" && (spec.pattern ? new RegExp(spec.pattern).test(value) : value.trim().length > 0)
}

function numericValue(spec, value, fallback) {
    return validValue(spec, value) && value !== null ? Number(value) : validValue(spec, fallback) && fallback !== null ? Number(fallback) : spec.minimum
}

// Build deletion edits from the actual source, not its resolved values.
// Keep profile identity/inheritance and any independent preset drafts intact.
function resetThemeChanges(source, changes) {
    const next = {}
    for (const [id, edit] of Object.entries(changes))
        if (edit.target === "preset" || edit.group === "preset") next[id] = edit
    function reset(group, key, component) {
        next["theme/" + component + "/" + group + "/" + key] =
            {target:"theme", group:group, key:key, component:component, value:null, kind:""}
    }
    for (const group of ["style", "colors", "panel"])
        for (const key of Object.keys(source[group] ?? {})) reset(group, key, "")
    if (source.wallpaper !== undefined) reset("wallpaper", "wallpaper", "")
    for (const [component, profile] of Object.entries(source.components ?? {})) {
        for (const group of ["style", "colors"])
            for (const key of Object.keys(profile[group] ?? {})) reset(group, key, component)
        if (profile.variant !== undefined) reset("variant", "variant", component)
    }
    return next
}
