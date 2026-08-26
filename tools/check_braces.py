import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
root = pathlib.Path(r"..\source\ThreeOneOSFive")
bad = 0
for p in sorted(root.rglob("*.swift")) + sorted(root.rglob("*.m")) + sorted(root.rglob("*.c")):
    txt = p.read_text(encoding="utf-8", errors="replace")
    stripped = re.sub(r'"(?:[^"\\]|\\.)*"', '""', txt, flags=re.S)
    stripped = re.sub(r"'(?:[^'\\]|\\.)*'", "''", stripped, flags=re.S)
    so, sc = stripped.count("{"), stripped.count("}")
    if so != sc:
        bad += 1
        print("!!", p.relative_to(root), "braces:", so, sc)
print("brace scan done, issues:", bad)