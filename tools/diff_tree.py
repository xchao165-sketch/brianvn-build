"""Report every change in source/ relative to upstream/ (pristine clone)."""
import difflib
import pathlib
import sys

sys.stdout.reconfigure(encoding="utf-8")
UP = pathlib.Path(r"..\upstream")
SRC = pathlib.Path(r"..\source")

added, removed, changed = [], [], []
for p in sorted(SRC.rglob("*")):
    if not p.is_file():
        continue
    rel = p.relative_to(SRC)
    up = UP / rel
    if not up.exists():
        added.append(str(rel))
        continue
    if p.read_bytes() != up.read_bytes():
        changed.append(str(rel))
for p in sorted(UP.rglob("*")):
    if not p.is_file():
        continue
    rel = p.relative_to(UP)
    if not (SRC / rel).exists():
        removed.append(str(rel))

print("ADDED (%d):" % len(added))
for f in added:
    print("  +", f)
print("CHANGED (%d):" % len(changed))
for f in changed:
    print("  ~", f)
print("REMOVED (%d):" % len(removed))
for f in removed:
    print("  -", f)

print()
print("=== diffs ===")
for f in changed:
    a = (UP / f).read_text(encoding="utf-8", errors="replace").splitlines()
    b = (SRC / f).read_text(encoding="utf-8", errors="replace").splitlines()
    print("----", f)
    for line in difflib.unified_diff(a, b, "upstream", "source", lineterm="", n=1):
        if line.startswith(("+", "-")) and not line.startswith(("+++", "---")):
            print("   ", line)