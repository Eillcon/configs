// Settings-only recovery geometry; never mutate the theme or other surfaces.
function clamp(value, low, high) {
    return Math.min(high, Math.max(low, value))
}

function component(appearance) {
    return appearance.components.settings || appearance.components.island ||
        {style: appearance.style, colors: appearance.colors, variant: "default"}
}

function contrastRatio(first, second) {
    function lum(c) {
        const hex = String(c)
        const v = [1,3,5].map(i => parseInt(hex.slice(i,i+2),16)/255)
        return v.reduce((n,x,i)=>n+[0.2126,0.7152,0.0722][i]*(x<=0.04045?x/12.92:Math.pow((x+0.055)/1.055,2.4)),0)
    }
    const a=lum(first), b=lum(second)
    return (Math.max(a,b)+0.05)/(Math.min(a,b)+0.05)
}

function recoveryColors(colors) {
    const pairs = [["text","background"],["text","surface"],["text","surfaceHover"],["textMuted","surface"],["textMuted","background"],["accentText","accent"],["accentText","accentHover"],["red","background"]]
    if (pairs.every(p=>contrastRatio(colors[p[0]],colors[p[1]])>=3)) return colors
    return Object.assign({}, colors, {background:"#17191d",surface:"#24272d",surfaceHover:"#343943",border:"#606774",text:"#ffffff",textMuted:"#c4cbd6",accent:"#8cb8ff",accentHover:"#a9caff",accentText:"#10151d",red:"#ff9a9a"})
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
        backgroundOpacity: clamp(current.style.backgroundOpacity, 0.60, 1)
    })
    return {style: style, colors: recoveryColors(current.colors), variant: current.variant, recoveryChrome: true}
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
