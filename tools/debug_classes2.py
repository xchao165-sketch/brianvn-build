import pathlib
import struct
import sys

sys.path.insert(0, ".")
from macho import MachO

data = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\BRIANVN").read_bytes()
m = MachO(data)
M32 = 0xFFFFFFFF


def p(addr):
    return addr & M32


def parse_list(addr):
    foff = m.vmaddr_to_fileoff(p(addr))
    if foff < 0:
        return []
    entsize_flags, count = struct.unpack_from("<II", m.data, foff)
    relative = bool(entsize_flags & 0x80000000)
    entsize = entsize_flags & 0xFFFF
    out = []
    for j in range(count):
        entry = p(addr) + 8 + j * entsize
        ef = m.vmaddr_to_fileoff(entry)
        if ef < 0 or ef + 4 > len(m.data):
            break
        if relative:
            name_off = struct.unpack_from("<i", m.data, ef)[0]
            types_off = struct.unpack_from("<i", m.data, ef + 4)[0]
            name_addr = entry + name_off
            types_addr = entry + 4 + types_off
        else:
            name_addr = m.read_ptr(entry)
            types_addr = m.read_ptr(entry + 8)
        sel = m.cstring(name_addr)
        enc = m.cstring(types_addr)
        out.append((sel, enc))
    return out


clist = m.section("__DATA_CONST", "__objc_classlist")
for i in range(0, len(clist), 8):
    cls_ptr = p(struct.unpack_from("<Q", clist, i)[0])
    data_ptr = p(m.read_ptr(cls_ptr + 32))
    ro_ptr = p(m.read_ptr(data_ptr + 8))
    name = ""
    ro = 0
    for cand in (ro_ptr, data_ptr, p(m.read_ptr(data_ptr + 16))):
        name_ptr = p(m.read_ptr(cand + 16))
        nm = m.cstring(name_ptr)
        if nm and not nm.isdigit():
            ro = cand
            name = nm
            break
    print("cls 0x%x data 0x%x ro 0x%x name=%r" % (cls_ptr, data_ptr, ro_ptr, name))
    if ro:
        bm = p(m.read_ptr(ro + 24))
        print("   baseMethods 0x%x ->" % bm)
        for sel, enc in parse_list(bm):
            print("      %s | %s" % (sel, enc[:80]))