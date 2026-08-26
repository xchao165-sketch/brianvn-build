import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
app = pathlib.Path(r"..\source\ThreeOneOSFive\App.swift").read_text(encoding="utf-8", errors="replace")

for f in [
    r"..\source\ThreeOneOSFive\App.swift",
    r"..\source\ThreeOneOSFive\helpers\TrialGate.swift",
    r"..\source\ThreeOneOSFive\views\TrialGateView.swift",
]:
    txt = pathlib.Path(f).read_text(encoding="utf-8", errors="replace")
    stripped = re.sub(r'"(?:[^"\\]|\\.)*"', '""', txt, flags=re.S)
    ok = stripped.count("{") == stripped.count("}")
    print(pathlib.Path(f).name, "braces ok:", ok)

print("NOKEY branch:", "#if NOKEY" in app)
print("TRIAL branch:", "#elseif TRIAL" in app)
print("PAID branch:", "#else" in app and "LicenseGateView" in app)
print("mainContent defined:", "private var mainContent: some View" in app)
print("mainContent used:", app.count("mainContent") >= 2)
print("no direct gate in NOKEY path:", "mainContent\n" in app)

pbx = pathlib.Path(r"..\source\ThreeOneOSFive.xcodeproj\project.pbxproj").read_text(encoding="utf-8")
print("pbx L008/L009:", "3105L008 /* TrialGate.swift */" in pbx, "3105L009 /* TrialGateView.swift */" in pbx)
print("pbx braces:", pbx.count("{") == pbx.count("}"))

wf = pathlib.Path(r"..\source\.github\workflows\build-ipa.yml").read_text(encoding="utf-8")
for variant in ("paid", "trial", "nokey"):
    print("workflow variant", variant, ":", ("variant: " + variant) in wf)