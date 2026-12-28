"""Bounded symbolic calculator. No eval or unrestricted SymPy parsing."""
import ast
import json
import resource
import signal
import sys

resource.setrlimit(resource.RLIMIT_CPU, (3, 4))
resource.setrlimit(resource.RLIMIT_AS, (768 * 1024**2, 768 * 1024**2))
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

def calculate(expression):
    if len(expression) > 512: raise ValueError("Expression too long")
    tree = ast.parse(expression.replace("^", "**"), mode="eval")
    if sum(1 for _ in ast.walk(tree)) > 150: raise ValueError("Expression too complex")
    value = evaluate(tree.body)
    exact = str(value)
    decimal = str(value.evalf(12)) if isinstance(value, s.Expr) and value.is_number else ""
    return {"exact": exact, "decimal": decimal, "latex": s.latex(value)}

if __name__ == "__main__":
    try:
        print(json.dumps(calculate(sys.argv[1])))
    except Exception as exc:
        print(json.dumps({"error": str(exc)}))
