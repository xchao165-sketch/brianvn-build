"""Minimal Apple BOMStore reader for Assets.car.

Assets.car files start with a BOMStore wrapper ("BOMS") containing a table of
contents and file blocks. This parses the BOM container and dumps every entry
(raw bytes) plus decoded images, without CoreUI.
"""
import pathlib
import struct
import sys

from cgbi2png import decode_cgbi, is_cgbi

CAR = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\Assets.car")
OUT = pathlib.Path(r"..\artifacts\car_files")


def parse(data: bytes) -> dict:
    magic, version, nblocks, index_off, index_len, vars_off, vars_len, index_type = struct.unpack_from(
        ">IIIIIIII", data, 0
    )
    assert magic == 0x424F4D53, "not a BOMStore"
    out = {"header": (version, nblocks, index_off, index_len), "files": []}
    # index entries: {address, length, type, reserved, count}
    entries = []
    for i in range(0, index_len, 16):
        address, length, etype, _res, count = struct.unpack_from(">IIBBH", data, index_off + i)
        entries.append((address, length, etype, count))
    # block table (type 2): count + {address, length}*
    block_table = None
    for address, length, etype, count in entries:
        if etype == 2 and count:
            block_table = struct.unpack_from(">I", data, address)[0], address + 4
            break
    if block_table:
        nblocks = struct.unpack_from(">I", data, block_table[1] - 4)[0]
        blocks = []
        for i in range(nblocks):
            addr, blen = struct.unpack_from(">II", data, block_table[1] + i * 8)
            blocks.append((addr, blen))
    else:
        blocks = []
    for address, length, etype, count in entries:
        if etype != 1:
            continue
        # BOMFile: index, type, u1, u2, offset, length, u3, u4, name[256]
        idx, ftype, _u1, _u2, foff, flen, _u3, _u4 = struct.unpack_from(">IIIIIIII", data, address)
        name = data[address + 32:address + 288].split(b"\x00")[0].decode("latin-1")
        faddr = 0
        if 0 <= idx < len(blocks):
            faddr = blocks[idx][0] + foff
        out["files"].append({"name": name, "type": ftype, "address": faddr, "length": flen})
    return out


def main() -> None:
    data = CAR.read_bytes()
    parsed = parse(data)
    print("BOM header:", parsed["header"])
    OUT.mkdir(parents=True, exist_ok=True)
    for f in parsed["files"]:
        raw = data[f["address"]:f["address"] + f["length"]] if f["address"] else b""
        if not raw:
            print("  empty:", f["name"])
            continue
        safe = "".join(c if c.isalnum() or c in "._-" else "_" for c in f["name"])
        if raw[:4] == b"CgBI" or raw[:8] == b"\x89PNG\r\n\x1a\n":
            try:
                raw = decode_cgbi(raw) if is_cgbi(raw) else raw
            except Exception as e:
                print("  decode fail:", f["name"], e)
                continue
        (OUT / safe).write_bytes(raw)
        print("  %10d  %s" % (len(raw), f["name"]))
    print("->", OUT)


if __name__ == "__main__":
    main()