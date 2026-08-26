"""Patch the reconstructed project's pbxproj.

1. Branding: bundle identifier -> com.apple.mobile.brian.vn, product name ->
   BRIANVN, display name -> BRIAN VN (matches the recovered IPA exactly).
2. Register the 7 fork-source files in the Xcode project (file refs, build
   files, helpers/views groups, Sources phase).

Idempotent: safe to re-run.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PBX = ROOT / "source" / "ThreeOneOSFive.xcodeproj" / "project.pbxproj"

BRANDING = {
    'PRODUCT_BUNDLE_IDENTIFIER = "com.apple.mobile.MobileHouseArrest";':
        'PRODUCT_BUNDLE_IDENTIFIER = "com.apple.mobile.brian.vn";',
    "PRODUCT_BUNDLE_IDENTIFIER = com.apple.mobile.MobileHouseArrest;":
        "PRODUCT_BUNDLE_IDENTIFIER = com.apple.mobile.brian.vn;",
    "PRODUCT_NAME = 3105;": "PRODUCT_NAME = BRIANVN;",
    'INFOPLIST_KEY_CFBundleDisplayName = 3105;':
        'INFOPLIST_KEY_CFBundleDisplayName = "BRIAN VN";',
}

# (file_id, build_id, filename, group_id) — group_id is the PBXGroup to register in.
# Build-file IDs are distinct from file-reference IDs (upstream convention).
NEW_FILES = [
    ("3105L001", "3105L101", "LicenseManager.swift", "3105A405"),        # helpers
    ("3105L002", "3105L102", "GamePatchModels.swift", "3105A405"),       # helpers
    ("3105L003", "3105L103", "FFMPatchController.swift", "3105A405"),    # helpers
    ("3105L004", "3105L104", "FFTHPatchController.swift", "3105A405"),   # helpers
    ("3105L005", "3105L105", "LicenseGateView.swift", "3105A404"),       # views
    ("3105L006", "3105L106", "GamePatchView.swift", "3105A404"),         # views
    ("3105L007", "3105L107", "GameSelectionView.swift", "3105A404"),     # views
    ("3105L008", "3105L108", "TrialGate.swift", "3105A405"),             # helpers
    ("3105L009", "3105L109", "TrialGateView.swift", "3105A404"),         # views
    ("3105L00A", "3105L10A", "LSAppWorkspaceHelper.m", "3105A405"),      # helpers
    ("3105L00B", None, "LSAppWorkspaceHelper.h", "3105A405"),            # helpers (header, ref only)
    ("3105L00C", "3105L10C", "DashboardView.swift", "3105A404"),         # views (new Brian layout)
    ("3105L00D", "3105L10D", "RemoteFeatureController.swift", "3105A405"), # helpers
    ("3105L00E", "3105L10E", "UpdateRequiredView.swift", "3105A404"),    # views
]

GROUP_ANCHORS = {
    "3105A404": "\t\t\t\t3105F108 /* OnboardingView.swift */,",
    "3105A405": "\t\t\t\t3105A027 /* MG.swift */,",
}

SOURCES_ANCHOR = "\t\t\t\t3105I201,"


def patch() -> None:
    txt = PBX.read_text(encoding="utf-8")

    if "3105L001 /* LicenseManager.swift */" in txt and "3105L00E /* UpdateRequiredView.swift */" in txt:
        print("already patched, skipping")
        return

    for old, new in BRANDING.items():
        if old in txt:
            txt = txt.replace(old, new)
            print("branded:", old.split("=")[0].strip())

    file_refs, build_files = [], []
    for fid, bid, fname, _ in NEW_FILES:
        if bid:
            fb = "\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s; };\n" % (bid, fname, fid)
            build_files.append(fb)
        fr = "\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = %s; sourceTree = \"<group>\"; };\n" % (fid, fname, fname)
        if fname.endswith(".m"):
            fr = "\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.c.objc; path = %s; sourceTree = \"<group>\"; };\n" % (fid, fname, fname)
        if fname.endswith(".h"):
            fr = "\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.c.h; path = %s; sourceTree = \"<group>\"; };\n" % (fid, fname, fname)
        file_refs.append(fr)

    marker = "/* End PBXBuildFile section */"
    assert txt.count(marker) == 1
    txt = txt.replace(marker, "".join(build_files) + marker)
    print("added build files:", len(build_files))

    marker = "/* End PBXFileReference section */"
    assert txt.count(marker) == 1
    txt = txt.replace(marker, "".join(file_refs) + marker)
    print("added file refs:", len(file_refs))

    for fid, bid, fname, gid in NEW_FILES:
        anchor = GROUP_ANCHORS[gid]
        assert txt.count(anchor) == 1, anchor
        txt = txt.replace(anchor, anchor + "\n\t\t\t\t%s /* %s */," % (fid, fname))
    print("added group children")

    assert txt.count(SOURCES_ANCHOR) == 1
    src_lines = "".join("\t\t\t\t%s,\n" % bid for _, bid, _, _ in NEW_FILES if bid)
    txt = txt.replace(SOURCES_ANCHOR, src_lines + SOURCES_ANCHOR)
    print("added to Sources phase")

    PBX.write_text(txt, encoding="utf-8")
    print("ok ->", PBX)


if __name__ == "__main__":
    patch()