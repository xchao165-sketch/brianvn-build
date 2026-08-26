import pathlib
import sys

sys.path.insert(0, ".")
from macho import MachO

m = MachO(pathlib.Path(r"..\ipa\Payload\BRIANVN.app\BRIANVN").read_bytes())
for (seg, sect), s in sorted(m.sections.items()):
    print("%-20s %-30s addr=0x%x size=%d off=%d" % (seg, sect, s["addr"], s["size"], s["offset"]))