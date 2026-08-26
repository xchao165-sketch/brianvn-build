import pathlib
import struct
import sys

sys.path.insert(0, ".")
from macho import MachO

data = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\BRIANVN").read_bytes()
m = MachO(data)

print("=== __objc_methlist raw parse (scan candidate lists) ===")
raw = m.section("__TEXT", "__objc_methlist")
base_addr = m.sections[("__TEXT", "__objc_methlist")]["addr"]
off = 0
while off + 12 <= len(raw):
    entsize_flags, count = struct.unpack_from("<II", raw, off)
    relative = bool(entsize_flags & 0x80000000)
    entsize = entsize_flags & 0xFFFF
    if entsize not in (12, 16, 24) or count > 64 or (off + 8 + count * entsize) > len(raw):
        off += 4
        continue
    print("list @ +%d rel=%s entsize=%d count=%d" % (off, relative, entsize, count))
    for j in range(count):
        entry_off = off + 8 + j * entsize
        if relative:
            name_off = struct.unpack_from("<i", raw, entry_off)[0]
            types_off = struct.unpack_from("<i", raw, entry_off + 4)[0]
            name_addr = base_addr + entry_off + name_off
            types_addr = base_addr + entry_off + 4 + types_off
        else:
            name_ptr = struct.unpack_from("<Q", raw, entry_off)[0] & 0xFFFFFFFF
            types_ptr = struct.unpack_from("<Q", raw, entry_off + 8)[0] & 0xFFFFFFFF
            name_addr = name_ptr
            types_addr = types_ptr
        sel = m.cstring(name_addr) if name_addr else "?"
        enc = m.cstring(types_addr) if types_addr else ""
        print("   %2d %s | %s" % (j, sel, enc[:70]))
    off += 8 + count * entsize

print()
print("=== __objc_selrefs decoded ===")
raw = m.section("__DATA", "__objc_selrefs")
base_addr = m.sections[("__DATA", "__objc_selrefs")]["addr"]
seen = set()
for i in range(0, len(raw) - 7, 8):
    ptr = struct.unpack_from("<Q", raw, i)[0] & 0xFFFFFFFF
    s = m.cstring(ptr)
    if s and s not in seen and not s.startswith("<"):
        seen.add(s)
        print("  ", s)