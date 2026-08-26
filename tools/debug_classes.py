import pathlib
import struct
import sys

sys.path.insert(0, ".")
from macho import MachO, POINTER_MASK

data = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\BRIANVN").read_bytes()
m = MachO(data)
clist = m.section("__DATA_CONST", "__objc_classlist")
print("classlist size:", len(clist))
for i in range(0, len(clist), 8):
    cls_ptr = struct.unpack_from("<Q", clist, i)[0] & POINTER_MASK
    isa = m.read_ptr(cls_ptr)
    data_ptr = m.read_ptr(cls_ptr + 32)
    ro_ptr = m.read_ptr(data_ptr + 16) if data_ptr else 0
    print("cls 0x%x isa 0x%x data 0x%x ro 0x%x" % (cls_ptr, isa, data_ptr, ro_ptr))
    for cand in (ro_ptr, data_ptr):
        if not cand:
            continue
        name_ptr = m.read_ptr(cand + 16)
        bm = m.read_ptr(cand + 24)
        print("   cand 0x%x name_ptr 0x%x -> %r base_methods 0x%x" % (cand, name_ptr, m.cstring(name_ptr), bm))

raw = m.section("__TEXT", "__objc_methlist")
print()
print("__objc_methlist size:", len(raw))
print("first bytes:", raw[:64].hex())