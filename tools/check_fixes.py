import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
root = pathlib.Path(r"..\source\ThreeOneOSFive")
files = [
    r"helpers\LicenseManager.swift",
    r"helpers\GamePatchModels.swift",
    r"helpers\FFMPatchController.swift",
    r"helpers\FFTHPatchController.swift",
    r"views\GamePatchView.swift",
    r"views\GameSelectionView.swift",
]
for f in files:
    txt = (root / f).read_text(encoding="utf-8", errors="replace")
    stripped = re.sub(r'"(?:[^"\\]|\\.)*"', '""', txt, flags=re.S)
    ok = stripped.count("{") == stripped.count("}")
    print(f, "braces:", ok)

sel = (root / r"views\GameSelectionView.swift").read_text(encoding="utf-8")
print("protocol gone:", "GamePatchControlling" not in sel)
patch_view = (root / r"views\GamePatchView.swift").read_text(encoding="utf-8")
print("base class used:", "GamePatchControllerBase" in patch_view)
models = (root / r"helpers\GamePatchModels.swift").read_text(encoding="utf-8")
print("LS helper referenced:", "LSAppIsInstalled" in models and "LSAppOpen" in models)
lm = (root / r"helpers\LicenseManager.swift").read_text(encoding="utf-8")
print("LicenseVerifyOutcome defined:", "LicenseVerifyOutcome" in lm)
print("no Result<Void,String>:", "Result<Void, String>" not in lm)