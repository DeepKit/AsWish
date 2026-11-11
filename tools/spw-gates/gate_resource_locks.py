"""H1.resource-locks: controlled_entry_only
Checks every locked resource in the manifest actually exists, and that
DeepBase units referenced from AsWish sources resolve inside the canonical
DeepBase tree (no stale/broken cross-tree references)."""
import os
import re
import sys
from pathlib import Path
from gate_lib import MANIFEST, ROOT, read, source_files, fail, ok

# DeepBase working trees accumulate .tmp / ci-logs with Windows MAX_PATH
# junk. pathlib.Path.rglob walks those directories before any post-filter
# can skip dotted parts, then os.scandir raises FileNotFoundError and the
# whole gate crashes with empty stdout (no claim). Skip them at walk time.
_SKIP_DIR_NAMES = {".git", ".tmp", ".hg", "__pycache__", "ci-logs"}

_COMMENT_BLOCK = re.compile(r"\{[^}]*\}|\(\*.*?\*\)", re.DOTALL)
_COMMENT_LINE = re.compile(r"//[^\n]*")
_STRING_LITERAL = re.compile(r"'(?:[^']|'')*'")


def strip_literals_and_comments(text: str) -> str:
    """Unit names must come from code, not from prose.

    A negative assertion such as Assert.IsFalse(Content.Contains('DeepBase.EHAI'))
    is a test that the dependency is ABSENT; treating its string literal as a
    unit reference makes this gate report a violation that does not exist.

    Must be applied per file: a single apostrophe left unbalanced by comment
    stripping (e.g. 'http://x' inside a literal) shifts quote pairing across a
    concatenated blob and re-exposes the very literals we just removed.
    """
    text = _COMMENT_BLOCK.sub(" ", text)
    text = _COMMENT_LINE.sub(" ", text)
    return _STRING_LITERAL.sub(" ", text)


def iter_unit_files(root: Path, unit: str):
    """Find unit.pas under root without descending into junk / unreadable dirs."""
    target = unit + ".pas"
    stack = [root]
    while stack:
        current = stack.pop()
        try:
            with os.scandir(current) as entries:
                for ent in entries:
                    name = ent.name
                    try:
                        is_dir = ent.is_dir(follow_symlinks=False)
                        is_file = ent.is_file(follow_symlinks=False)
                    except OSError:
                        continue
                    if is_dir:
                        if name.startswith(".") or name in _SKIP_DIR_NAMES:
                            continue
                        stack.append(Path(ent.path))
                    elif is_file and name == target:
                        yield Path(ent.path)
        except OSError:
            continue


findings = []
for lock in MANIFEST.get("resource_locks", []):
    cp = Path(lock["canonical_path"])
    if not cp.is_dir():
        findings.append(f"resource lock missing on disk: {lock['id']} -> {cp}")

core = Path(MANIFEST["resource_locks"][0]["canonical_path"]) if MANIFEST.get("resource_locks") else None
if core:
    units: set[str] = set()
    for f in source_files():
        units |= {u.split(".pas")[0]
                  for u in re.findall(r"\b(DeepBase\.[A-Za-z0-9_.]+)",
                                      strip_literals_and_comments(read(f)))}
    for u in sorted(units):
        hits = list(iter_unit_files(core, u))
        if not hits:
            findings.append(f"DeepBase unit referenced but not found in locked tree: {u}")

if findings:
    fail("H1.resource-locks", findings)
ok("H1.resource-locks", claims=["controlled_entry_only"])
