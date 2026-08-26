"""Extract images from Assets.car by magic-byte carving.

No reliable Windows/macOS-free CAR parser exists (see research-findings.md),
so this carves raw image payloads: PNG (standard or Apple CgBI) and JPEG
blobs that Assets.car stores inline. Standard PNGs are written as-is; CgBI
PNGs are re-encoded with cgbi2png.decode_cgbi.
"""
import pathlib
import re
import sys

from cgbi2png import decode_cgbi, is_cgbi

CAR = pathlib.Path(r"..\ipa\Payload\BRIANVN.app\Assets.car")
OUT = pathlib.Path(r"..\artifacts\car_images")

PNG_SIG = b"\x89PNG\r\n\x1a\n"
JPEG_SIG = b"\xff\xd8\xff"
JPEG_END = b"\xff\xd9"


def carve(data: bytes) -> list:
    found = []
    # PNGs: find signature, then walk chunks to IEND for exact bounds
    for m in re.finditer(re.escape(PNG_SIG), data):
        pos = m.start()
        end = pos + 8
        ok = True
        while end + 8 <= len(data):
            length = int.from_bytes(data[end:end + 4], "big")
            ctype = data[end + 4:end + 8]
            end += 12 + length
            if ctype == b"IEND":
                break
            if end > len(data):
                ok = False
                break
        if ok and ctype == b"IEND":
            found.append((pos, end, "png"))
    # JPEGs: signature to next EOI marker
    for m in re.finditer(re.escape(JPEG_SIG), data):
        end = data.find(JPEG_END, m.start() + 3)
        if end > 0:
            found.append((m.start(), end + 2, "jpg"))
    return found


def main() -> None:
    data = CAR.read_bytes()
    blobs = carve(data)
    OUT.mkdir(parents=True, exist_ok=True)
    pngs = jpgs = 0
    for i, (start, end, kind) in enumerate(blobs):
        payload = data[start:end]
        if kind == "png" and is_cgbi(payload):
            try:
                payload = decode_cgbi(payload)
            except Exception as e:
                print("  skip CgBI decode %d: %s" % (i, e))
                continue
        ext = "png" if kind == "png" else "jpg"
        (OUT / ("car_%04d.%s" % (i, ext))).write_bytes(payload)
        if kind == "png":
            pngs += 1
        else:
            jpgs += 1
    print("carved: %d png, %d jpg -> %s" % (pngs, jpgs, OUT))


if __name__ == "__main__":
    main()