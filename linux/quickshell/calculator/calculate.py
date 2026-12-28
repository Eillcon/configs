"""Bounded symbolic calculator. No eval or unrestricted SymPy parsing."""
import ast
import os
import io
import base64
import re
os.environ['OPENBLAS_NUM_THREADS'] = '1'
import json
import resource
import signal
import sys

resource.setrlimit(resource.RLIMIT_CPU, (3, 4))
resource.setrlimit(resource.RLIMIT_AS, (1536 * 1024**2, 1536 * 1024**2))
signal.alarm(6)
import sympy as s

FUNCTIONS = {name: getattr(s, name) for name in (
    "sin cos tan asin acos atan sinh cosh tanh sqrt exp log Abs factorial "
    "diff integrate limit solve simplify expand factor series Matrix det "
    "transpose re im conjugate floor ceiling gcd lcm"
).split() if hasattr(s, name)}
FUNCTIONS["abs"] = s.Abs
CONSTANTS = {"pi": s.pi, "e": s.E, "E": s.E, "I": s.I, "oo": s.oo}
def evaluate(node):
    if isinstance(node, ast.Constant) and type(node.value) in (int, float):
        return s.Rational(str(node.value))
    if isinstance(node, ast.Name):
        if node.id in CONSTANTS:
            return CONSTANTS[node.id]
        if node.id.isalpha() and len(node.id) <= 16:
            return s.Symbol(node.id)
    if isinstance(node, (ast.List, ast.Tuple)):
        return [evaluate(x) for x in node.elts] if isinstance(node, ast.List) else tuple(evaluate(x) for x in node.elts)
    if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.UAdd, ast.USub)):
        value = evaluate(node.operand)
        return -value if isinstance(node.op, ast.USub) else value
    if isinstance(node, ast.BinOp):
        a, b = evaluate(node.left), evaluate(node.right)
        if isinstance(node.op, ast.Add): return a+b
        if isinstance(node.op, ast.Sub): return a-b
        if isinstance(node.op, ast.Mult): return a*b
        if isinstance(node.op, ast.Div): return a/b
        if isinstance(node.op, ast.Mod): return a%b
        if isinstance(node.op, ast.Pow):
            if b.is_number and abs(b) > 1000: raise ValueError("Exponent too large")
            return a**b
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in FUNCTIONS and not node.keywords:
        return FUNCTIONS[node.func.id](*(evaluate(x) for x in node.args))
    raise ValueError("Unsupported expression")

def plot(expression, xmin=-10, xmax=10):
    import math
    if not math.isfinite(xmin) or not math.isfinite(xmax) or xmin >= xmax:
        raise ValueError("Invalid domain")
    x = s.Symbol("x")
    curves = []
    for part in expression.split(";"):
        tree = ast.parse(part.strip().replace("^", "**"), mode="eval")
        if sum(1 for _ in ast.walk(tree)) > 150:
            raise ValueError("Expression too complex")
        value = evaluate(tree.body)
        if not isinstance(value, s.Expr) or value.free_symbols - {x}:
            raise ValueError("Plot requires a function of x")
        fn = s.lambdify(x, value, modules="math")
        points = []
        for i in range(601):
            t = xmin + (xmax-xmin)*i/600
            try:
                y = float(fn(t))
                points.append([t,y] if math.isfinite(y) and abs(y)<1e10 else None)
            except (ValueError, TypeError, ZeroDivisionError, OverflowError):
                points.append(None)
        curves.append({"label":part.strip(),"points":points})
    return {"curves":curves,"xmin":xmin,"xmax":xmax}

def calculate(expression, color=None):
    if expression.startswith("plot "):
        return plot(expression[5:])
    if len(expression) > 512: raise ValueError("Expression too long")
    if "\\" in expression or "{" in expression:
        from sympy.parsing.latex import parse_latex
        value = parse_latex(expression, backend="lark")
        if not isinstance(value, s.Basic):
            raise ValueError("Ambiguous LaTeX expression")
    else:
        tree = ast.parse(expression.replace("^", "**"), mode="eval")
        if sum(1 for _ in ast.walk(tree)) > 150: raise ValueError("Expression too complex")
        value = evaluate(tree.body)
    exact = str(value)
    decimal = str(value.evalf(12)) if isinstance(value, s.Expr) and value.is_number else ""
    result = {"exact": exact, "decimal": decimal, "latex": s.latex(value)}
    if color and re.fullmatch(r"#[0-9a-fA-F]{6}", color):
        try:
            import matplotlib
            matplotlib.rcParams['savefig.transparent'] = True
            from matplotlib.mathtext import math_to_image
            from matplotlib.font_manager import FontProperties
            buffer = io.BytesIO()
            math_to_image("$" + result["latex"] + "$", buffer,
                          prop=FontProperties(size=18), dpi=144, format="png", color=color)
            result["image"] = "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode("ascii")
        except Exception:
            pass
    return result

if __name__ == "__main__":
    try:
        print(json.dumps(calculate(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)))
    except Exception as exc:
        print(json.dumps({"error": str(exc)}))
