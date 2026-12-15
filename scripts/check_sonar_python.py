"""Report the Sonar Python findings python:S5778 and python:S3358 locally (scripts/lint.sh).

Usage: check_sonar_python.py <file.py>...

python:S5778: an assertRaises/assertRaisesRegex(p) block of a TestCase method or a pytest.raises
block with more than one call that may raise; also a direct self.assertRaises(E, lambda: ...)
whose lambda body has more than one such call. Not counted, as in SonarPython
SingleInvocationUtils: calls inside nested lambdas and defs, the builtins and types in SAFE_CALLS,
set/frozenset/object without arguments, a call of an imported name used as an argument of another
call, an argument-less constructor (capitalised name) as receiver (Foo().bar()), and callable
resolvers (getattr, functools.partial, operator.attrgetter/methodcaller) as callee.
python:S3358: a conditional expression inside another one, unless any ancestor is a comprehension
or generator expression (SonarPython NestedConditionalExpressionCheck).

Sonar resolves types; this script approximates them by names and the imports of the file. A class
counts as TestCase when a base, directly or through classes of the same file, is named TestCase
or ends in TestCase. Files that do not parse are skipped (Ruff reports the syntax error).
Output: one line <path>:<line>: <message> (<rule>) per finding. Exit 1 with findings, otherwise 0;
exit 2 for a path outside the working and temp directories (Sonar S8707).
"""

import ast
import os
import sys
import tempfile
from collections.abc import Iterable, Iterator

S5778 = "python:S5778"
S3358 = "python:S3358"
RAISE_METHODS = frozenset({"assertRaises", "assertRaisesRegex", "assertRaisesRegexp"})
SAFE_BUILTINS = (
    *("str", "bytes", "bytearray", "repr", "ascii", "format", "bool", "int", "float", "complex", "memoryview"),
    *("list", "tuple", "dict", "print", "len", "abs", "round", "id", "hash", "hex", "oct", "bin", "ord", "chr"),
    *("range", "enumerate", "zip", "reversed", "sorted", "slice", "callable"),
)
SAFE_CALLS = frozenset(
    {f"builtins.{name}" for name in SAFE_BUILTINS}
    | {
        f"pathlib.{name}"
        for name in ("Path", "PurePath", "PosixPath", "WindowsPath", "PurePosixPath", "PureWindowsPath")
    }
    | {f"uuid.{name}" for name in ("UUID", "uuid1", "uuid3", "uuid4", "uuid5", "uuid6", "uuid7", "uuid8")}
    | {"copy.copy", "copy.deepcopy"}
)
SAFE_PREFIXES = ("numpy.", "scipy.")
SAFE_WITHOUT_ARGUMENTS = frozenset({"builtins.set", "builtins.frozenset", "builtins.object"})
CALLABLE_RESOLVERS = frozenset(
    {"builtins.getattr", "operator.attrgetter", "operator.methodcaller", "functools.partial"}
)
COMPREHENSIONS = (ast.ListComp, ast.SetComp, ast.DictComp, ast.GeneratorExp)
DEFERRED = (ast.Lambda, ast.FunctionDef, ast.AsyncFunctionDef)


def import_bindings(node: ast.Import | ast.ImportFrom) -> Iterator[tuple[str, str]]:
    """(local name, fully qualified name) of one import statement."""
    if isinstance(node, ast.ImportFrom):
        prefix = f"{node.module}." if node.module else ""
        for alias in node.names:
            yield alias.asname or alias.name, prefix + alias.name
        return
    for alias in node.names:
        root = alias.name.split(".")[0]
        yield (alias.asname, alias.name) if alias.asname else (root, root)


def imported_names(tree: ast.AST) -> dict[str, str]:
    """Local name -> fully qualified name for every import of the file, in any scope."""
    imports = (node for node in ast.walk(tree) if isinstance(node, (ast.Import, ast.ImportFrom)))
    return {name: qualified for node in imports for name, qualified in import_bindings(node)}


def parents_of(tree: ast.AST) -> dict[ast.AST, ast.AST]:
    return {child: node for node in ast.walk(tree) for child in ast.iter_child_nodes(node)}


def testcase_classes(tree: ast.AST, imports: dict[str, str]) -> set[str]:
    """Classes of the file that derive from a TestCase, also through other classes of the file."""
    classes = {node.name: node for node in ast.walk(tree) if isinstance(node, ast.ClassDef)}
    found: set[str] = set()
    changed = True
    while changed:
        changed = False
        for name, node in classes.items():
            if name not in found and any(is_testcase_base(base, found, imports) for base in node.bases):
                found.add(name)
                changed = True
    return found


def is_testcase_base(base: ast.expr, found: set[str], imports: dict[str, str]) -> bool:
    """A base named ...TestCase, also through an import alias, or a TestCase class of the file."""
    name = base.attr if isinstance(base, ast.Attribute) else getattr(base, "id", "")
    return name.endswith("TestCase") or imports.get(name, "").endswith("TestCase") or name in found


class Module:
    """One parsed file with the name resolution the rules need."""

    def __init__(self, tree: ast.Module) -> None:
        self.tree = tree
        self.imports = imported_names(tree)
        self.parents = parents_of(tree)
        self.testcases = testcase_classes(tree, self.imports)

    def qualified_name(self, expression: ast.expr) -> str | None:
        """Fully qualified name of a Name/Attribute chain, or None."""
        parts: list[str] = []
        while isinstance(expression, ast.Attribute):
            parts.append(expression.attr)
            expression = expression.value
        if not isinstance(expression, ast.Name):
            return None
        root = self.imports.get(expression.id)
        if root is None:
            root = f"builtins.{expression.id}" if not parts else expression.id
        return ".".join([root, *reversed(parts)])

    def enclosing_class(self, node: ast.AST) -> ast.ClassDef | None:
        parent = self.parents.get(node)
        while parent is not None and not isinstance(parent, ast.ClassDef):
            parent = self.parents.get(parent)
        return parent

    def is_raise_assertion(self, call: ast.AST) -> bool:
        if not isinstance(call, ast.Call):
            return False
        callee = call.func
        if self.qualified_name(callee) == "pytest.raises":
            return True
        if not (isinstance(callee, ast.Attribute) and callee.attr in RAISE_METHODS):
            return False
        if not (isinstance(callee.value, ast.Name) and callee.value.id == "self"):
            return False
        owner = self.enclosing_class(call)
        return owner is not None and owner.name in self.testcases

    def is_safe(self, call: ast.Call) -> bool:
        name = self.qualified_name(call.func)
        known_safe = name is not None and (
            name in SAFE_CALLS
            or name.startswith(SAFE_PREFIXES)
            or (name in SAFE_WITHOUT_ARGUMENTS and not call.args and not call.keywords)
        )
        return known_safe or self.is_imported_argument(call) or self.is_chain_receiver(call) or self.is_resolver(call)

    def is_argument(self, call: ast.Call) -> bool:
        """Positional or keyword argument of another call; *args and **kwargs are not."""
        parent = self.parents.get(call)
        if isinstance(parent, ast.keyword):
            return parent.arg is not None and isinstance(self.parents.get(parent), ast.Call)
        return isinstance(parent, ast.Call) and any(argument is call for argument in parent.args)

    def is_imported_argument(self, call: ast.Call) -> bool:
        if not self.is_argument(call):
            return False
        root: ast.expr = call.func
        while isinstance(root, ast.Attribute):
            root = root.value
        return isinstance(root, ast.Name) and root.id in self.imports

    def is_chain_receiver(self, call: ast.Call) -> bool:
        parent = self.parents.get(call)
        return (
            not call.args
            and not call.keywords
            and isinstance(parent, ast.Attribute)
            and isinstance(call.func, ast.Name)
            and call.func.id[:1].isupper()
        )

    def is_resolver(self, call: ast.Call) -> bool:
        parent = self.parents.get(call)
        if not (isinstance(parent, ast.Call) and parent.func is call):
            return False
        if self.qualified_name(call.func) in CALLABLE_RESOLVERS:
            return True
        return isinstance(call.func, ast.Call) and self.qualified_name(call.func.func) in CALLABLE_RESOLVERS

    def unsafe_calls(self, roots: Iterable[ast.AST]) -> list[ast.Call]:
        """Calls below roots that may raise, without nested lambdas and defs."""
        calls: list[ast.Call] = []
        pending = list(roots)
        while pending:
            node = pending.pop()
            if isinstance(node, DEFERRED):
                continue
            if isinstance(node, ast.Call) and not self.is_safe(node):
                calls.append(node)
            pending.extend(ast.iter_child_nodes(node))
        return calls

    def checked_calls(self, node: ast.AST) -> list[ast.Call]:
        """Counted calls of a raise assertion: the with body, or the body of the first lambda argument."""
        if isinstance(node, (ast.With, ast.AsyncWith)):
            if any(self.is_raise_assertion(item.context_expr) for item in node.items):
                return self.unsafe_calls(node.body)
        elif isinstance(node, ast.Call) and self.is_raise_assertion(node):
            arguments = [*node.args, *(keyword.value for keyword in node.keywords)]
            lambdas = [argument.body for argument in arguments if isinstance(argument, ast.Lambda)]
            return self.unsafe_calls(lambdas[:1])
        return []

    def s5778(self) -> Iterator[tuple[int, str]]:
        for node in ast.walk(self.tree):
            calls = self.checked_calls(node)
            if len(calls) > 1 and isinstance(node, ast.stmt | ast.expr):
                yield node.lineno, f"{len(calls)} calls in assertRaises block ({S5778})"

    def s3358(self) -> Iterator[tuple[int, str]]:
        for node in ast.walk(self.tree):
            if (
                isinstance(node, ast.IfExp)
                and self.has_ancestor(node, (ast.IfExp,))
                and not self.has_ancestor(node, COMPREHENSIONS)
            ):
                yield node.lineno, f"nested conditional expression ({S3358})"

    def has_ancestor(self, node: ast.AST, kinds: tuple[type[ast.AST], ...]) -> bool:
        parent = self.parents.get(node)
        while parent is not None:
            if isinstance(parent, kinds):
                return True
            parent = self.parents.get(parent)
        return False


def findings(source: str | bytes) -> list[tuple[int, str]]:
    """(line, message) of every finding in the source, sorted by line; none if it does not parse.

    Bytes are decoded like the interpreter does, after a coding declaration or as UTF-8."""
    try:
        tree = ast.parse(source)
    except (SyntaxError, ValueError):
        return []
    module = Module(tree)
    return sorted([*module.s5778(), *module.s3358()])


class OutsidePath(Exception):
    """A path argument outside the working and temp directories."""


def allowed_path(path: str) -> str:
    """Resolve path below the working or the temp directory (Sonar S8707)."""
    resolved = os.path.realpath(path)
    for base in {os.path.realpath(os.getcwd()), os.path.realpath(tempfile.gettempdir())}:
        if resolved.startswith(base + os.sep):
            return resolved
    raise OutsidePath(f"{path}: outside the working and temp directories")


def main(argv: list[str]) -> int:
    found = False
    for path in argv:
        try:
            with open(allowed_path(path), "rb") as handle:
                source = handle.read()
        except OutsidePath as error:
            print(error, file=sys.stderr)
            return 2
        except OSError:
            continue
        for line, message in findings(source):
            print(f"{path}:{line}: {message}")
            found = True
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
