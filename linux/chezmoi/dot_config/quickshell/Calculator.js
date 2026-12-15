.pragma library

function calculate(expression) {
    if (!expression.length || expression.length > 120) return null;
    let pos = 0;

    function space() {
        while (pos < expression.length && /\s/.test(expression[pos])) pos++;
    }

    function take(operator) {
        space();
        if (expression[pos] !== operator) return false;
        pos++;
        return true;
    }

    function factor() {
        if (take("+")) return factor();
        if (take("-")) return -factor();
        if (take("(")) {
            const value = sum();
            if (!take(")")) throw new Error("Missing parenthesis");
            return value;
        }
        const match = /^(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?/i.exec(expression.slice(pos));
        if (!match) throw new Error("Expected a number");
        pos += match[0].length;
        return finite(Number(match[0]));
    }

    function finite(value) {
        if (!Number.isFinite(value)) throw new Error("Non-finite result");
        return value;
    }

    function product() {
        let value = factor();
        while (true) {
            if (take("*")) value = finite(value * factor());
            else if (take("/")) value = finite(value / factor());
            else if (take("%")) value = finite(value % factor());
            else return value;
        }
    }

    function sum() {
        let value = product();
        while (true) {
            if (take("+")) value = finite(value + product());
            else if (take("-")) value = finite(value - product());
            else return value;
        }
    }

    try {
        const value = sum();
        space();
        return pos === expression.length ? String(Number(value.toPrecision(12))) : null;
    } catch (error) {
        return null;
    }
}
