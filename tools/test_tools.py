"""Unit tests for the recovery toolchain (TDD seam on Windows).

Run: python -m unittest test_tools -v
"""
import pathlib
import struct
import sys
import unittest
import zlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

from cgbi2png import decode_cgbi, is_cgbi
from diff_strings import diff
from recover_strings import dict_to_strings, escape_strings_value, parse_text_strings
from symbols import demangle


def make_cgbi_png(width=4, height=4):
    """Build a synthetic CgBI PNG: BGRA premultiplied, raw DEFLATE IDAT."""
    rows = b""
    for y in range(height):
        for x in range(width):
            r, g, b, a = (x * 60, y * 60, 128, 200)
            r = round(r * a / 255)
            g = round(g * a / 255)
            b = round(b * a / 255)
            rows += bytes((b, g, r, a))
    def chunk(ctype, payload):
        return struct.pack(">I", len(payload)) + ctype + payload + struct.pack(
            ">I", zlib.crc32(ctype + payload) & 0xFFFFFFFF
        )
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"CgBI", b"\x00")
        + chunk(b"IDAT", zlib.compress(rows, 9)[2:-4])
        + chunk(b"IEND", b"")
    )


class TestCgBI(unittest.TestCase):
    def test_detect(self):
        png = make_cgbi_png()
        self.assertTrue(is_cgbi(png))
        self.assertFalse(is_cgbi(b"\x89PNG\r\n\x1a\n" + b"\x00" * 40))

    def test_decode_preserves_pixels(self):
        png = make_cgbi_png()
        out = decode_cgbi(png)
        self.assertTrue(out.startswith(b"\x89PNG\r\n\x1a\n"))
        self.assertNotIn(b"CgBI", out)
        self.assertTrue(is_cgbi(png))
        # decodes to a readable image via PIL
        import io
        from PIL import Image
        im = Image.open(io.BytesIO(out))
        self.assertEqual(im.size, (4, 4))
        self.assertEqual(im.mode, "RGBA")
        px = im.getpixel((0, 0))
        self.assertEqual(px[3], 200)  # alpha preserved
        self.assertAlmostEqual(px[2], 128, delta=2)  # blue approx


class TestStrings(unittest.TestCase):
    def test_escape_roundtrip(self):
        value = 'He said "hi"\\\n\tbye'
        escaped = escape_strings_value(value)
        # raw quotes are escaped; the value survives a parse roundtrip
        parsed = parse_text_strings(b'/* c */\n"k" = "%s";\n' % escaped.encode("utf-8"))
        self.assertEqual(parsed["k"], value)

    def test_dict_to_strings_and_back(self):
        d = {"a.b": "x\ny", "c": "z"}
        text = dict_to_strings(d)
        self.assertTrue(text.startswith(b"\xff\xfe"))  # UTF-16LE BOM
        back = parse_text_strings(text)
        self.assertEqual(back, d)

    def test_parse_ignores_comments_and_empty(self):
        data = '// note\n"k1" = "v1";\n\n"k2" = "v2";\n'.encode("utf-8")
        parsed = parse_text_strings(data)
        self.assertEqual(parsed, {"k1": "v1", "k2": "v2"})


class TestDiff(unittest.TestCase):
    def test_added_removed_changed(self):
        ipa = {"a": "1", "b": "2", "c": "old"}
        upstream = {"b": "2", "c": "new", "d": "4"}
        r = diff(ipa, upstream)
        self.assertEqual(r["added"], ["a"])
        self.assertEqual(r["removed"], ["d"])
        self.assertEqual(r["changed"], {"c": {"ipa": "old", "upstream": "new"}})


class TestDemangle(unittest.TestCase):
    def test_objc_style_names(self):
        # _TtC<len><module><Class><len><func>...F
        self.assertEqual(demangle("$s7BRIANVN14LicenseManagerC8checkKeyySSF"),
                         "BRIANVN.LicenseManager.checkKey")

    def test_plain(self):
        # protocol names still demangle to module.Type
        self.assertEqual(demangle("$s7SwiftUI4ViewP"), "SwiftUI.View")


if __name__ == "__main__":
    unittest.main()