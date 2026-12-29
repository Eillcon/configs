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
    const style = Object.assign({}, current.style, {
        // Editing geometry must not move or destroy its own recovery controls.
        padding: clamp(source.style.padding, 3, compact ? 7 : 12),
        terminalFontSize: clamp(source.style.terminalFontSize, 9, compact ? 10 : 14),
        radius: clamp(source.style.radius, 0, 12),
        borderWidth: clamp(source.style.borderWidth, 0, 2),
        animationMs: clamp(source.style.animationMs, 0, 250),
        fontFamily: source.style.fontFamily,
        backgroundOpacity: clamp(current.style.backgroundOpacity, 0.60, 1)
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
