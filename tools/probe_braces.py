import pathlib
import sys

sys.stdout.reconfigure(encoding="utf-8")
for rel in [r"helpers\DisplayIdentityAttribution.swift", r"helpers\DisplayIdentity.m", r"kexploit\kexploit_opa334.m"]:
    p = pathlib.Path(r"..\upstream\ThreeOneOSFive", rel)
    txt = p.read_text(encoding="utf-8", errors="replace")
    print("==", rel)
    shown = 0
    for i, line in enumerate(txt.splitlines(), 1):
        if "{" in line or "}" in line:
            if '"' in line and ("@\"" in line or "}{" in line or "{}" in line):
                print("  line %d: %r" % (i, line.strip()[:110]))
                shown += 1
    print("  candidate lines:", shown)