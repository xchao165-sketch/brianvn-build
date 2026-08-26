"""Recover Localizable.strings from the extracted IPA.

The IPA ships compiled binary-plist .strings files. This script decodes them
into classic Xcode text .strings (UTF-16LE with BOM) plus a normalized JSON
dict per language, so they can be diffed against the upstream source and
rebuilt into the reconstructed project.
"""
import json
import pathlib
import plistlib
import sys


def decode_binary_plist(data: bytes) -> dict:
    if data[:8] == b"bplist00":
        return plistlib.loads(data)
    raise ValueError("not a binary plist")


def escape_strings_value(value: str) -> str:
    out = []
    for ch in value:
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        elif ch == "\r":
            out.append("\\r")
        elif ord(ch) < 0x20:
            out.append("\\U%04x" % ord(ch))
        else:
            out.append(ch)
    return "".join(out)


def dict_to_strings(d: dict) -> bytes:
    lines = []
    for key in sorted(d):
        lines.append('"%s" = "%s";' % (escape_strings_value(key), escape_strings_value(d[key])))
    text = "\n".join(lines) + "\n"
    return "\ufeff".encode("utf-16le") + text.encode("utf-16le")


def unescape_strings_value(value: str) -> str:
    out = []
    i = 0
    while i < len(value):
        ch = value[i]
        if ch == "\\" and i + 1 < len(value):
            nxt = value[i + 1]
            if nxt == "n":
                out.append("\n")
            elif nxt == "t":
                out.append("\t")
            elif nxt == "r":
                out.append("\r")
            elif nxt == '"':
                out.append('"')
            elif nxt == "\\":
                out.append("\\")
            else:
                out.append(nxt)
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def parse_text_strings(data: bytes) -> dict:
    if data.startswith(b"\xff\xfe") or data.startswith(b"\xfe\xff"):
        text = data.decode("utf-16")
    elif data.startswith(b"\xef\xbb\xbf"):
        text = data.decode("utf-8-sig")
    else:
        text = data.decode("utf-8", errors="replace")
    result = {}
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("//"):
            continue
        if "=" not in line or not line.endswith(";"):
            continue
        key, _, value = line.partition("=")
        key = key.strip().strip('"')
        value = value.strip().rstrip(";").strip()
        if value.startswith('"') and value.endswith('"'):
            value = value[1:-1]
        result[key] = unescape_strings_value(value)
    return result


def recover(ipa_root: pathlib.Path, out_root: pathlib.Path) -> dict:
    langs = {}
    for lproj in sorted((ipa_root / "Payload" / "BRIANVN.app").glob("*.lproj")):
        lang = lproj.name[:-len(".lproj")]
        strings_file = lproj / "Localizable.strings"
        if not strings_file.exists():
            continue
        data = strings_file.read_bytes()
        d = decode_binary_plist(data)
        langs[lang] = d
        out_root.mkdir(parents=True, exist_ok=True)
        (out_root / ("%s.strings" % lang)).write_bytes(dict_to_strings(d))
        (out_root / ("%s.json" % lang)).write_text(
            json.dumps(d, ensure_ascii=False, indent=2, sort_keys=True), encoding="utf-8"
        )
    return langs


if __name__ == "__main__":
    ipa_root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "ipa")
    out_root = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "artifacts/strings")
    langs = recover(ipa_root, out_root)
    for lang, d in sorted(langs.items()):
        print("%s: %d keys -> %s" % (lang, len(d), out_root / ("%s.strings" % lang)))