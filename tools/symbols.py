"""Swift symbol inventory for the recovered Mach-O binary.

Extracts every Swift symbol from the BRIANVN executable, demangles the
module-level structure heuristically (no Java/Ghidra on this machine), and
emits a JSON inventory of BRIANVN module types and their members. The
inventory is the ground truth used to diff the fork against upstream source.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BINARY = ROOT / "ipa" / "Payload" / "BRIANVN.app" / "BRIANVN"

TYPE_KINDS = {
    "C": "class",
    "V": "struct",
    "S": "enum",
    "O": "enum",
    "P": "protocol",
}
LETTER_WORDS = {
    "a": "add", "b": "address", "c": "autoclosure", "d": "array",
    "f": "dispatch_thunk", "g": "compiler_operand", "h": "contiguous_array",
    "i": "inout", "l": "of", "m": "mutating", "n": "nonmutating",
    "o": "once", "p": "package", "q": "autoclosure", "r": "out",
    "s": "set", "t": "to", "u": "unsafe", "v": "owned", "w": "weak",
    "x": "unowned", "y": "", "z": "isolated",
}


def read_ident(s: str, i: int):
    m = re.match(r"(\d+)(.*)", s[i:], re.S)
    if not m:
        return None, i
    n = int(m.group(1))
    start = i + len(m.group(1))
    return s[start:start + n], start + n


def tokenize(s: str):
    """Tokenize a $s mangled string into (kind, value) pairs."""
    tokens = []
    i = 2
    while i < len(s):
        ch = s[i]
        if ch.isdigit():
            ident, i = read_ident(s, i)
            if ident is None:
                break
            tokens.append(("ident", ident))
        elif ch.isalpha():
            tokens.append(("suffix", ch))
            i += 1
        else:
            i += 1
    return tokens


def demangle(sym: str) -> str:
    if not sym.startswith("$s"):
        return sym
    try:
        tokens = tokenize(sym)
        if not tokens or tokens[0][0] != "ident":
            return sym
        module = tokens[0][1]
        # find a nominal-type token: ident followed by type-kind suffix
        type_name = None
        for idx in range(1, len(tokens) - 1):
            kind, val = tokens[idx]
            nxt = tokens[idx + 1]
            if kind == "ident" and nxt == ("suffix", "C"):
                type_name = val
                break
            if kind == "ident" and nxt[0] == "suffix" and nxt[1] in TYPE_KINDS:
                type_name = val
                break
        # function name: last ident (excluding the module) before a trailing F
        func_name = None
        for kind, val in reversed(tokens[1:]):
            if kind == "ident" and val != type_name:
                func_name = val
                break
        if func_name and type_name:
            return "%s.%s.%s" % (module, type_name, func_name)
        if type_name:
            return "%s.%s" % (module, type_name)
        if func_name:
            return "%s.%s" % (module, func_name)
        return module
    except Exception:
        return sym


def objc_class_name(sym: str) -> str:
    """_TtC<len><module><Class> / _TtGC... -> module.Class"""
    m = re.match(r"_Tt(?:C|GC)(\d+)(.*)", sym)
    if not m:
        return sym
    n = int(m.group(1))
    rest = m.group(2)
    module = rest[:n]
    rest = rest[n:]
    return "%s.%s" % (module, rest)


def main() -> None:
    data = BINARY.read_bytes()
    symbols = set()
    for m in re.finditer(rb"_(?:TtC|TtGC)\d+[A-Za-z0-9_]+", data):
        symbols.add(m.group(0).decode("latin-1"))
    for m in re.finditer(rb"\$s[a-zA-Z0-9_$]+", data):
        symbols.add(m.group(0).decode("latin-1"))

    brianvn = []
    others = []
    for sym in sorted(symbols):
        if sym.startswith(("_TtC", "_TtGC")):
            dem = objc_class_name(sym)
        else:
            dem = demangle(sym)
        if "7BRIANVN" in sym or sym.startswith("_Tt") and "BRIANVN" in sym:
            brianvn.append((sym, dem))
        else:
            others.append((sym, dem))

    types = {}
    for sym, dem in brianvn:
        parts = dem.split(".")
        if len(parts) >= 2 and parts[0] == "BRIANVN":
            t = parts[1]
            if t not in types:
                types[t] = {"members": []}
            if len(parts) > 2:
                types[t]["members"].append(".".join(parts[2:]))
        else:
            key = "misc"
            types.setdefault(key, {"members": []})
            types[key]["members"].append(dem)

    for t in sorted(types):
        types[t]["members"] = sorted(set(types[t]["members"]))

    inventory = {
        "total_symbols": len(symbols),
        "brianvn_symbol_count": len(brianvn),
        "objc_visible_classes": sorted(
            objc_class_name(s) for s in symbols if s.startswith(("_TtC", "_TtGC"))
        ),
        "types": types,
    }
    out = ROOT / "artifacts" / "symbol_inventory.json"
    out.write_text(json.dumps(inventory, ensure_ascii=False, indent=2), encoding="utf-8")
    print("total symbols:", len(symbols))
    print("BRIANVN symbols:", len(brianvn))
    print("->", out)


if __name__ == "__main__":
    main()