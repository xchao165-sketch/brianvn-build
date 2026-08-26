"""Diff recovered IPA strings against upstream 3105 strings.

Primary source of truth for what the BRIAN VN fork changed: every added,
removed or reworded user-visible string. Output is a JSON report consumed by
the reconstruction step and by research-findings.md.
"""
import json
import pathlib
import sys

from recover_strings import parse_text_strings

ROOT = pathlib.Path(__file__).resolve().parent.parent
IPA_STRINGS = ROOT / "artifacts" / "strings"
UPSTREAM_STRINGS = ROOT / "upstream" / "ThreeOneOSFive"


def load_ipa(lang: str) -> dict:
    return json.loads((IPA_STRINGS / ("%s.json" % lang)).read_text(encoding="utf-8"))


def load_upstream(lang: str) -> dict:
    return parse_text_strings((UPSTREAM_STRINGS / (lang + ".lproj") / "Localizable.strings").read_bytes())


def diff(ipa: dict, upstream: dict) -> dict:
    ipa_keys = set(ipa)
    up_keys = set(upstream)
    added = sorted(ipa_keys - up_keys)
    removed = sorted(up_keys - ipa_keys)
    changed = sorted(k for k in ipa_keys & up_keys if ipa[k] != upstream[k])
    return {"added": added, "removed": removed, "changed": {k: {"ipa": ipa[k], "upstream": upstream[k]} for k in changed}}


def main() -> None:
    report = {}
    for lang in ("en", "vi", "zh-Hans"):
        report[lang] = diff(load_ipa(lang), load_upstream(lang))
        r = report[lang]
        print("== %s ==" % lang)
        print("  added:   %d" % len(r["added"]))
        print("  removed: %d" % len(r["removed"]))
        print("  changed: %d" % len(r["changed"]))
    out = ROOT / "artifacts" / "strings_diff.json"
    out.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("report ->", out)


if __name__ == "__main__":
    main()