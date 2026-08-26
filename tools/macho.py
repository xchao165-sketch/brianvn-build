"""Parse the recovered Mach-O binary for ObjC-visible metadata.

Swift release builds strip Swift function symbols; what survives in readable
form is the Objective-C runtime metadata (@objc classes keep their method
selectors and type encodings) plus string constants. This tool extracts:
  - all __objc_classname strings
  - all __objc_methname selector strings
  - per-class method lists by walking __objc_classlist -> class_ro_t
  - all __TEXT.__cstring constants
Output: artifacts/macho_inventory.json
"""
import json
import pathlib
import struct

ROOT = pathlib.Path(__file__).resolve().parent.parent
BINARY = ROOT / "ipa" / "Payload" / "BRIANVN.app" / "BRIANVN"

LC_SEGMENT_64 = 0x19
SECT = struct.Struct("<16s16sQQIIIIII")
POINTER_MASK = 0x0000FFFFFFFFFFFF


class MachO:
    def __init__(self, data: bytes):
        self.data = data
        assert data[:4] == b"\xcf\xfa\xed\xfe", "not a 64-bit little-endian Mach-O"
        _, _, _, _, ncmds, _, _ = struct.unpack_from("<7I", data, 0)
        self.segments = []
        self.sections = {}
        off = 32
        for _ in range(ncmds):
            cmd, cmdsize = struct.unpack_from("<2I", data, off)
            if cmd == LC_SEGMENT_64:
                segname = data[off + 8:off + 24].split(b"\x00")[0].decode()
                vmaddr, vmsize, fileoff, filesize = struct.unpack_from("<QQQQ", data, off + 24)
                self.segments.append((segname, vmaddr, vmsize, fileoff, filesize))
                nsects = struct.unpack_from("<I", data, off + 64)[0]
                p = off + 72
                for _ in range(nsects):
                    s = SECT.unpack_from(data, p)
                    sectname = s[0].split(b"\x00")[0].decode()
                    seg = s[1].split(b"\x00")[0].decode()
                    addr, size, offset = s[2], s[3], s[4]
                    self.sections[(seg, sectname)] = {"addr": addr, "size": size, "offset": offset}
                    p += 80
            off += cmdsize

    def section(self, seg: str, sect: str) -> bytes:
        s = self.sections[(seg, sect)]
        return self.data[s["offset"]:s["offset"] + s["size"]]

    def vmaddr_to_fileoff(self, addr: int) -> int:
        addr &= POINTER_MASK
        for _, vmaddr, vmsize, fileoff, _ in self.segments:
            if vmaddr <= addr < vmaddr + vmsize:
                return fileoff + (addr - vmaddr)
        return -1

    def read_ptr(self, addr: int) -> int:
        foff = self.vmaddr_to_fileoff(addr)
        if foff < 0 or foff + 8 > len(self.data):
            return 0
        return struct.unpack_from("<Q", self.data, foff)[0]

    def cstring(self, addr: int) -> str:
        foff = self.vmaddr_to_fileoff(addr)
        if foff < 0 or foff >= len(self.data):
            return "<?>"
        end = self.data.find(b"\x00", foff)
        if end < 0:
            return "<?>"
        return self.data[foff:end].decode("utf-8", errors="replace")


def parse_method_list(m: "MachO", base: int):
    """Return [(selector, encoding)] for an objc method_list_t."""
    foff = m.vmaddr_to_fileoff(base)
    if foff < 0:
        return []
    entsize_flags, count = struct.unpack_from("<II", m.data, foff)
    relative = bool(entsize_flags & 0x80000000)
    entsize = entsize_flags & 0xFFFF
    if entsize < 12 or count > 4096:
        return []
    out = []
    for j in range(count):
        entry = base + 8 + j * entsize
        if relative:
            name_off = struct.unpack_from("<i", m.data, m.vmaddr_to_fileoff(entry))[0]
            types_off = struct.unpack_from("<i", m.data, m.vmaddr_to_fileoff(entry + 4))[0]
            name_addr = entry + name_off
            types_addr = entry + 4 + types_off
        else:
            name_addr = m.read_ptr(entry)
            types_addr = m.read_ptr(entry + 8)
        sel = m.cstring(name_addr) if name_addr else ""
        types = m.cstring(types_addr) if types_addr else ""
        if sel:
            out.append({"selector": sel, "encoding": types})
    return out


def main() -> None:
    m = MachO(BINARY.read_bytes())

    classnames = []
    raw = m.section("__TEXT", "__objc_classname")
    for s in raw.split(b"\x00"):
        s = s.strip(b"\x00")
        if s:
            classnames.append(s.decode("latin-1"))

    methnames = []
    raw = m.section("__TEXT", "__objc_methname")
    for s in raw.split(b"\x00"):
        s = s.strip(b"\x00")
        if s:
            methnames.append(s.decode("latin-1"))

    constants = []
    raw = m.section("__TEXT", "__cstring")
    for s in raw.split(b"\x00"):
        s = s.strip(b"\x00")
        if s:
            try:
                constants.append(s.decode("utf-8"))
            except UnicodeDecodeError:
                constants.append(s.decode("latin-1"))

    classes = {}
    for name in classnames:
        classes[name] = {"methods": [], "unknown": False}

    clist = m.section("__DATA_CONST", "__objc_classlist")
    for i in range(0, len(clist), 8):
        cls_ptr = struct.unpack_from("<Q", clist, i)[0] & POINTER_MASK
        data_ptr = m.read_ptr(cls_ptr + 32)  # class_t.data
        if not data_ptr:
            continue
        ro_ptr = m.read_ptr(data_ptr + 16)  # class_rw_t.ro
        found = None
        for cand in (ro_ptr, data_ptr):
            if not cand:
                continue
            name_ptr = m.read_ptr(cand + 16)  # class_ro_t.name
            if not name_ptr:
                continue
            nm = m.cstring(name_ptr)
            if nm and not nm.isdigit():
                found = (cand, nm)
                break
        if not found:
            continue
        ro, nm = found
        if nm not in classes:
            classes[nm] = {"methods": [], "unknown": False}
        base_methods = m.read_ptr(ro + 24)
        if base_methods:
            classes[nm]["methods"] = parse_method_list(m, base_methods)

    inventory = {
        "class_names": classnames,
        "method_selectors": sorted(set(methnames)),
        "constants": sorted(set(constants)),
        "classes": {k: v for k, v in sorted(classes.items())},
    }
    out = ROOT / "artifacts" / "macho_inventory.json"
    out.write_text(json.dumps(inventory, ensure_ascii=False, indent=2), encoding="utf-8")
    print("classes:", len(classnames))
    print("selectors:", len(inventory["method_selectors"]))
    print("constants:", len(inventory["constants"]))
    print("->", out)


if __name__ == "__main__":
    main()