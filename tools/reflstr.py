"""Extract and demangle __swift5_reflstr + __swift5_fieldmd strings."""
import json
import pathlib
import sys

sys.path.insert(0, ".")
from macho import MachO
from symbols import demangle

data = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\BRIANVN").read_bytes()
m = MachO(data)

entries = {}
for sect in ("__swift5_reflstr", "__swift5_fieldmd", "__swift5_capture"):
    try:
        raw = m.section("__TEXT", sect)
    except KeyError:
        continue
    strs = [s.decode("latin-1") for s in raw.split(b"\x00") if s.strip(b"\x00")]
    entries[sect] = strs
    print("== %s: %d entries ==" % (sect, len(strs)))
    vn = [s for s in strs if "BRIANVN" in s]
    for s in vn:
        print("   ", s, "=>", demangle(s))

out = pathlib.Path(r"..\artifacts\swift_refl.json")
out.write_text(json.dumps(entries, indent=2), encoding="utf-8")
print("->", out)