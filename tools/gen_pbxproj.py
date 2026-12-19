#!/usr/bin/env python3
"""
Sinh PHANTOM-Aim.xcodeproj/project.pbxproj từ cây nguồn.

Chạy: python3 tools/gen_pbxproj.py
Không phụ thuộc Xcode/xcodegen — chỉ cần python3.
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_DIR = "PHANTOM"
TARGET_NAME = "PHANTOMAim"
PRODUCT_NAME = "PHANTOM"
BUNDLE_ID = "com.phantom.aim"
DEPLOYMENT_TARGET = "15.0"

SOURCE_EXTS = {".swift": "sourcecode.swift",
               ".m": "sourcecode.c.objc",
               ".c": "sourcecode.c.c"}
HEADER_EXTS = {".h": "sourcecode.c.h",
               ".hpp": "sourcecode.cpp.h"}
RESOURCE_EXTS = {".dat": "file"}
# Info.plist được khai báo riêng trong INFOPLIST_FILE, không đưa vào Resources.
SKIP_NAMES = {"Info.plist"}

_counter = [0]


def new_id():
    _counter[0] += 1
    return "AB%022X" % _counter[0]


def collect():
    """Trả về cây: {name: ('dir', children) | ('file', relpath, ext)}"""
    def walk(abs_dir, rel_dir):
        children = []
        for name in sorted(os.listdir(abs_dir)):
            if name.startswith(".") or name in SKIP_NAMES:
                continue
            abs_path = os.path.join(abs_dir, name)
            rel_path = os.path.join(rel_dir, name) if rel_dir else name
            if os.path.isdir(abs_path):
                children.append((name, "dir", walk(abs_path, rel_path)))
            else:
                ext = os.path.splitext(name)[1]
                if ext in SOURCE_EXTS or ext in HEADER_EXTS or ext in RESOURCE_EXTS:
                    children.append((name, "file", rel_path))
        return children
    return walk(os.path.join(ROOT, APP_DIR), "")


def flatten(nodes, acc):
    for name, kind, payload in nodes:
        if kind == "dir":
            flatten(payload, acc)
        else:
            acc.append((name, payload))
    return acc


def file_type(name):
    ext = os.path.splitext(name)[1]
    return SOURCE_EXTS.get(ext) or HEADER_EXTS.get(ext) or RESOURCE_EXTS.get(ext) or "file"


def is_source(name):
    return os.path.splitext(name)[1] in SOURCE_EXTS


def is_resource(name):
    return os.path.splitext(name)[1] in RESOURCE_EXTS


def build():
    tree = collect()
    all_files = flatten(tree, [])

    file_refs = {}   # relpath -> id
    build_files = [] # (buildfile_id, fileref_id, name, phase)
    for name, rel in all_files:
        fid = new_id()
        file_refs[rel] = fid
        if is_source(name):
            build_files.append((new_id(), fid, name, "sources"))
        elif is_resource(name):
            build_files.append((new_id(), fid, name, "resources"))

    # ---- groups ----
    group_ids = {}

    def emit_group(nodes, rel_dir):
        gid = new_id()
        group_ids[rel_dir] = gid
        entries = []
        for name, kind, payload in nodes:
            child_rel = os.path.join(rel_dir, name) if rel_dir else name
            if kind == "dir":
                child_id = emit_group(payload, child_rel)
                entries.append((child_id, name, True))
            else:
                entries.append((file_refs[child_rel], name, False))
        return gid, entries

    main_children = []
    for name, kind, payload in tree:
        if kind == "dir":
            gid, entries = emit_group(payload, name)
            main_children.append((gid, name, True, entries))
        else:
            main_children.append((file_refs[name], name, False, []))

    main_group_id = new_id()

    # ---- phases / target / project ----
    sources_phase = new_id()
    frameworks_phase = new_id()
    resources_phase = new_id()
    target_id = new_id()
    project_id = new_id()
    product_ref = new_id()
    products_group = new_id()
    target_cfg_list = new_id()
    project_cfg_list = new_id()
    cfg_proj_debug = new_id()
    cfg_proj_release = new_id()
    cfg_tgt_debug = new_id()
    cfg_tgt_release = new_id()

    # ---- emit ----
    out = []
    w = out.append
    w("// !$*UTF8*$!")
    w("{")
    w("\tarchiveVersion = 1;")
    w("\tclasses = {")
    w("\t};")
    w("\tobjectVersion = 56;")
    w("\tobjects = {")
    w("")

    w("/* Begin PBXBuildFile section */")
    for bid, fid, name, phase in build_files:
        suffix = "Sources" if phase == "sources" else "Resources"
        w('\t\t%s /* %s in %s */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };'
          % (bid, name, suffix, fid, name))
    w("/* End PBXBuildFile section */")
    w("")

    w("/* Begin PBXFileReference section */")
    for name, rel in all_files:
        w('\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = %s; path = %s; sourceTree = "<group>"; };'
          % (file_refs[rel], name, file_type(name), name))
    w('\t\t%s /* %s.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = %s.app; sourceTree = BUILT_PRODUCTS_DIR; };'
      % (product_ref, PRODUCT_NAME, PRODUCT_NAME))
    w("/* End PBXFileReference section */")
    w("")

    w("/* Begin PBXFrameworksBuildPhase section */")
    w("\t\t%s /* Frameworks */ = {" % frameworks_phase)
    w("\t\t\tisa = PBXFrameworksBuildPhase;")
    w("\t\t\tbuildActionMask = 2147483647;")
    w("\t\t\tfiles = (")
    w("\t\t\t);")
    w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w("\t\t};")
    w("/* End PBXFrameworksBuildPhase section */")
    w("")

    w("/* Begin PBXGroup section */")
    w("\t\t%s = {" % main_group_id)
    w("\t\t\tisa = PBXGroup;")
    w("\t\t\tchildren = (")
    for cid, name, is_dir, _ in main_children:
        w("\t\t\t\t%s /* %s */," % (cid, name))
    w("\t\t\t\t%s /* Products */," % products_group)
    w("\t\t\t);")
    w("\t\t\tsourceTree = \"<group>\";")
    w("\t\t};")

    def emit_group_body(gid, entries, path_value):
        w("\t\t%s = {" % gid)
        w("\t\t\tisa = PBXGroup;")
        w("\t\t\tchildren = (")
        for cid, name, is_dir in entries:
            w("\t\t\t\t%s /* %s */," % (cid, name))
        w("\t\t\t);")
        if path_value:
            w("\t\t\tpath = \"%s\";" % path_value)
        w("\t\t\tsourceTree = \"<group>\";")
        w("\t\t};")

    def walk_emit(nodes, rel_dir, path_value):
        gid = group_ids[rel_dir]
        entries = []
        for name, kind, payload in nodes:
            child_rel = os.path.join(rel_dir, name) if rel_dir else name
            if kind == "dir":
                entries.append((group_ids[child_rel], name, True))
                walk_emit(payload, child_rel, name)
            else:
                entries.append((file_refs[child_rel], name, False))
        emit_group_body(gid, entries, path_value)

    for name, kind, payload in tree:
        if kind == "dir":
            walk_emit(payload, name, "%s/%s" % (APP_DIR, name))

    w("\t\t%s /* Products */ = {" % products_group)
    w("\t\t\tisa = PBXGroup;")
    w("\t\t\tchildren = (")
    w("\t\t\t\t%s /* %s.app */," % (product_ref, PRODUCT_NAME))
    w("\t\t\t);")
    w("\t\t\tname = Products;")
    w("\t\t\tsourceTree = \"<group>\";")
    w("\t\t};")
    w("/* End PBXGroup section */")
    w("")

    w("/* Begin PBXNativeTarget section */")
    w("\t\t%s /* %s */ = {" % (target_id, TARGET_NAME))
    w("\t\t\tisa = PBXNativeTarget;")
    w("\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXNativeTarget \"%s\" */;"
      % (target_cfg_list, TARGET_NAME))
    w("\t\t\tbuildPhases = (")
    w("\t\t\t\t%s /* Sources */," % sources_phase)
    w("\t\t\t\t%s /* Frameworks */," % frameworks_phase)
    w("\t\t\t\t%s /* Resources */," % resources_phase)
    w("\t\t\t);")
    w("\t\t\tbuildRules = (")
    w("\t\t\t);")
    w("\t\t\tdependencies = (")
    w("\t\t\t);")
    w("\t\t\tname = %s;" % TARGET_NAME)
    w("\t\t\tproductName = %s;" % PRODUCT_NAME)
    w("\t\t\tproductReference = %s /* %s.app */;" % (product_ref, PRODUCT_NAME))
    w("\t\t\tproductType = \"com.apple.product-type.application\";")
    w("\t\t};")
    w("/* End PBXNativeTarget section */")
    w("")

    w("/* Begin PBXProject section */")
    w("\t\t%s /* Project object */ = {" % project_id)
    w("\t\t\tisa = PBXProject;")
    w("\t\t\tattributes = {")
    w("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    w("\t\t\t\tLastUpgradeCheck = 1500;")
    w("\t\t\t\tTargetAttributes = {")
    w("\t\t\t\t\t%s = {" % target_id)
    w("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
    w("\t\t\t\t\t};")
    w("\t\t\t\t};")
    w("\t\t\t};")
    w("\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXProject */;" % project_cfg_list)
    w("\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    w("\t\t\tdevelopmentRegion = vi;")
    w("\t\t\thasScannedForEncodings = 0;")
    w("\t\t\tknownRegions = (")
    w("\t\t\t\tvi,")
    w("\t\t\t\ten,")
    w("\t\t\t\tBase,")
    w("\t\t\t);")
    w("\t\t\tmainGroup = %s;" % main_group_id)
    w("\t\t\tproductRefGroup = %s /* Products */;" % products_group)
    w("\t\t\tprojectDirPath = \"\";")
    w("\t\t\tprojectRoot = \"\";")
    w("\t\t\ttargets = (")
    w("\t\t\t\t%s /* %s */," % (target_id, TARGET_NAME))
    w("\t\t\t);")
    w("\t\t};")
    w("/* End PBXProject section */")
    w("")

    w("/* Begin PBXResourcesBuildPhase section */")
    w("\t\t%s /* Resources */ = {" % resources_phase)
    w("\t\t\tisa = PBXResourcesBuildPhase;")
    w("\t\t\tbuildActionMask = 2147483647;")
    w("\t\t\tfiles = (")
    for bid, fid, name, phase in build_files:
        if phase == "resources":
            w("\t\t\t\t%s /* %s in Resources */," % (bid, name))
    w("\t\t\t);")
    w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w("\t\t};")
    w("/* End PBXResourcesBuildPhase section */")
    w("")

    w("/* Begin PBXSourcesBuildPhase section */")
    w("\t\t%s /* Sources */ = {" % sources_phase)
    w("\t\t\tisa = PBXSourcesBuildPhase;")
    w("\t\t\tbuildActionMask = 2147483647;")
    w("\t\t\tfiles = (")
    for bid, fid, name, phase in build_files:
        if phase == "sources":
            w("\t\t\t\t%s /* %s in Sources */," % (bid, name))
    w("\t\t\t);")
    w("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w("\t\t};")
    w("/* End PBXSourcesBuildPhase section */")
    w("")

    common_proj = [
        'ALWAYS_SEARCH_USER_PATHS = NO;',
        'CLANG_ANALYZER_NONNULL = YES;',
        'CLANG_ENABLE_MODULES = YES;',
        'CLANG_ENABLE_OBJC_ARC = YES;',
        'CLANG_WARN_BOOL_CONVERSION = YES;',
        'CLANG_WARN_DIRECT_OBJC_ISA_USAGE = YES_ERROR;',
        'CLANG_WARN_OBJC_ROOT_CLASS = YES_ERROR;',
        'CLANG_WARN_UNREACHABLE_CODE = YES;',
        'COPY_PHASE_STRIP = NO;',
        'ENABLE_STRICT_OBJC_MSGSEND = YES;',
        'GCC_C_LANGUAGE_STANDARD = gnu17;',
        'GCC_NO_COMMON_BLOCKS = YES;',
        'GCC_WARN_UNDECLARED_SELECTOR = YES;',
        'GCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;',
        'GCC_WARN_UNUSED_FUNCTION = NO;',
        'GCC_WARN_UNUSED_VARIABLE = NO;',
        'IPHONEOS_DEPLOYMENT_TARGET = %s;' % DEPLOYMENT_TARGET,
        'SDKROOT = iphoneos;',
    ]

    w("/* Begin XCBuildConfiguration section */")

    def emit_cfg(cid, name, settings, project_level):
        w("\t\t%s /* %s */ = {" % (cid, name))
        w("\t\t\tisa = XCBuildConfiguration;")
        w("\t\t\tbuildSettings = {")
        for line in settings:
            w("\t\t\t\t%s" % line)
        w("\t\t\t};")
        w("\t\t\tname = %s;" % name)
        w("\t\t};")

    proj_debug = common_proj + [
        'DEBUG_INFORMATION_FORMAT = dwarf;',
        'ENABLE_TESTABILITY = YES;',
        'GCC_OPTIMIZATION_LEVEL = 0;',
        'GCC_PREPROCESSOR_DEFINITIONS = (\n\t\t\t\t\t"DEBUG=1",\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t);',
        'MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;',
        'ONLY_ACTIVE_ARCH = YES;',
        'SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;',
        'SWIFT_OPTIMIZATION_LEVEL = "-Onone";',
    ]
    proj_release = common_proj + [
        'DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";',
        'ENABLE_NS_ASSERTIONS = NO;',
        'MTL_ENABLE_DEBUG_INFO = NO;',
        'SWIFT_COMPILATION_MODE = wholemodule;',
        'SWIFT_OPTIMIZATION_LEVEL = "-O";',
        'VALIDATE_PRODUCT = YES;',
    ]

    target_common = [
        'CODE_SIGN_STYLE = Automatic;',
        'CURRENT_PROJECT_VERSION = 1;',
        'DEVELOPMENT_TEAM = "";',
        'ENABLE_BITCODE = NO;',
        'GENERATE_INFOPLIST_FILE = NO;',
        'INFOPLIST_FILE = "PHANTOM/Support/Info.plist";',
        'IPHONEOS_DEPLOYMENT_TARGET = %s;' % DEPLOYMENT_TARGET,
        'MARKETING_VERSION = 1.0;',
        'OTHER_LDFLAGS = (\n\t\t\t\t\t"-framework",\n\t\t\t\t\tIOSurface,\n\t\t\t\t\t"-ObjC",\n\t\t\t\t);',
        'HEADER_SEARCH_PATHS = (\n\t\t\t\t\t"$(SRCROOT)/PHANTOM",\n\t\t\t\t\t"$(SRCROOT)/PHANTOM/Vendor/hotd0g",\n\t\t\t\t);',
        'PRODUCT_BUNDLE_IDENTIFIER = %s;' % BUNDLE_ID,
        'PRODUCT_NAME = %s;' % PRODUCT_NAME,
        'SWIFT_OBJC_BRIDGING_HEADER = "PHANTOM/Support/PHANTOM-Bridging-Header.h";',
        'SWIFT_VERSION = 5.0;',
        'TARGETED_DEVICE_FAMILY = "1,2";',
        'CODE_SIGNING_ALLOWED = NO;',
        'CODE_SIGNING_REQUIRED = NO;',
        'PROVISIONING_PROFILE_SPECIFIER = "";',
    ]

    emit_cfg(cfg_proj_debug, "Debug", proj_debug, True)
    emit_cfg(cfg_proj_release, "Release", proj_release, True)
    emit_cfg(cfg_tgt_debug, "Debug", target_common, False)
    emit_cfg(cfg_tgt_release, "Release", target_common, False)
    w("/* End XCBuildConfiguration section */")
    w("")

    w("/* Begin XCConfigurationList section */")
    w("\t\t%s /* Build configuration list for PBXProject */ = {" % project_cfg_list)
    w("\t\t\tisa = XCConfigurationList;")
    w("\t\t\tbuildConfigurations = (")
    w("\t\t\t\t%s /* Debug */," % cfg_proj_debug)
    w("\t\t\t\t%s /* Release */," % cfg_proj_release)
    w("\t\t\t);")
    w("\t\t\tdefaultConfigurationIsVisible = 0;")
    w("\t\t\tdefaultConfigurationName = Release;")
    w("\t\t};")
    w("\t\t%s /* Build configuration list for PBXNativeTarget */ = {" % target_cfg_list)
    w("\t\t\tisa = XCConfigurationList;")
    w("\t\t\tbuildConfigurations = (")
    w("\t\t\t\t%s /* Debug */," % cfg_tgt_debug)
    w("\t\t\t\t%s /* Release */," % cfg_tgt_release)
    w("\t\t\t);")
    w("\t\t\tdefaultConfigurationIsVisible = 0;")
    w("\t\t\tdefaultConfigurationName = Release;")
    w("\t\t};")
    w("/* End XCConfigurationList section */")
    w("")
    w("\t};")
    w("\trootObject = %s /* Project object */;" % project_id)
    w("}")

    text = "\n".join(out) + "\n"

    # --- sanity check: mọi ID được tham chiếu đều được định nghĩa ---
    import re
    defined = set(re.findall(r"^\t\t([0-9A-F]{24}) ", text, re.M))
    used = set(re.findall(r"\b([0-9A-F]{24})\b", text))
    missing = used - defined
    if missing:
        raise SystemExit("ID thiếu định nghĩa: %s" % sorted(missing))

    proj_dir = os.path.join(ROOT, "PHANTOM-Aim.xcodeproj")
    os.makedirs(proj_dir, exist_ok=True)
    with open(os.path.join(proj_dir, "project.pbxproj"), "w", encoding="utf-8") as fh:
        fh.write(text)

    # ---- shared scheme ----
    scheme_dir = os.path.join(proj_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)
    scheme = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1500" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{TARGET}"
               BuildableName = "{PRODUCT}.app"
               BlueprintName = "{NAME}"
               ReferencedContainer = "container:PHANTOM-Aim.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <LaunchAction buildConfiguration = "Release" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{TARGET}"
            BuildableName = "{PRODUCT}.app"
            BlueprintName = "{NAME}"
            ReferencedContainer = "container:PHANTOM-Aim.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
""".replace("{TARGET}", target_id).replace("{PRODUCT}", PRODUCT_NAME).replace("{NAME}", TARGET_NAME)
    with open(os.path.join(scheme_dir, "%s.xcscheme" % TARGET_NAME), "w", encoding="utf-8") as fh:
        fh.write(scheme)

    print("OK: %d file, %d ID" % (len(all_files), _counter[0]))
    print("   -> %s/project.pbxproj" % proj_dir)


if __name__ == "__main__":
    build()
