"""Decode Apple CgBI PNGs (BGRA, premultiplied) to standard RGBA PNGs.

Xcode compresses iOS app PNGs with the private CgBI chunk; PIL and most
viewers cannot read them. This re-encodes them as standard PNGs.
"""
import struct
import sys
import zlib
from pathlib import Path

import io
from PIL import Image


def is_cgbi(data: bytes) -> bool:
    return b"CgBI" in data[12:64]


def decode_cgbi(data: bytes) -> bytes:
    """Return standard PNG bytes for a CgBI input."""
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
    pos = 8
    idat = b""
    width = height = None
    while pos + 8 <= len(data):
        length, ctype = struct.unpack_from(">I4s", data, pos)
        payload = data[pos + 8:pos + 8 + length]
        if ctype == b"IHDR":
            width, height, depth, color, comp, filt, interlace = struct.unpack(">IIBBBBB", payload)
        elif ctype == b"IDAT":
            idat += payload
        pos += 12 + length
        if ctype == b"IEND":
            break
    if width is None or not idat:
        raise ValueError("incomplete PNG")
    raw = zlib.decompress(idat, -15)  # CgBI stores raw DEFLATE without zlib header
    stride = width * 4
    if len(raw) == stride * height:
        row_skip = 0
    elif len(raw) == (stride + 1) * height:
        row_skip = 1  # CgBI keeps the per-scanline filter byte
    else:
        raise ValueError("unexpected raw size %d (want %d or %d)" % (len(raw), stride * height, (stride + 1) * height))
    out = bytearray()
    for y in range(height):
        row = raw[y * (stride + row_skip) + row_skip:y * (stride + row_skip) + row_skip + stride]
        for x in range(width):
            b, g, r, a = row[x * 4:x * 4 + 4]
            if a > 0 and a < 255:
                r = min(255, round(r * 255 / a))
                g = min(255, round(g * 255 / a))
                b = min(255, round(b * 255 / a))
            out += bytes((r, g, b, a))
    im = Image.frombytes("RGBA", (width, height), bytes(out))
    buf = io.BytesIO()
    im.save(buf, format="PNG")
    return buf.getvalue()


def convert(src: Path, dst: Path) -> None:
    data = src.read_bytes()
    if is_cgbi(data):
        data = decode_cgbi(data)
    dst.write_bytes(data)


if __name__ == "__main__":
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2]) if len(sys.argv) > 2 else src.with_name(src.stem + "_decoded.png")
    convert(src, dst)
    print("->", dst)