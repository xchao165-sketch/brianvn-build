import base64
import json
import os
import sys
import time
import urllib.request

sys.stdout.reconfigure(encoding="utf-8")
token = open(os.path.join(os.environ["TEMP"], "brianvn_gh_token.txt")).read().strip()
H = {"Authorization": "token " + token, "User-Agent": "brianvn-recovery", "Accept": "application/vnd.github+json"}
BASE = "https://api.github.com/repos/gphucthereal/brianvn"

WORKFLOW = sys.argv[1] if len(sys.argv) > 1 else "minimal"
sha = None
try:
    req = urllib.request.Request(BASE + "/contents/.github/workflows/build-ipa.yml", headers=H)
    sha = json.load(urllib.request.urlopen(req))["sha"]
except urllib.error.HTTPError:
    pass

content = {
    "minimal": "name: Build IPA\non: push\njobs:\n  build:\n    runs-on: macos-15\n    steps:\n      - run: echo hello\n",
    "matrix": (
        "name: Build IPA\non: push\njobs:\n  build:\n    runs-on: macos-15\n    strategy:\n"
        "      fail-fast: false\n      matrix:\n        include:\n"
        "          - variant: paid\n            conditions: \"\"\n"
        "          - variant: trial\n            conditions: 'X=1'\n"
        "    steps:\n      - run: echo ${{ matrix.variant }}\n"
    ),
    "full-noif": None,
    "full": None,
}[WORKFLOW]
if content is None:
    content = open(r"C:\Users\WELCOME\Desktop\app\BRIANVN\source\.github\workflows\build-ipa.yml", encoding="utf-8").read()
    if WORKFLOW == "full-noif":
        content = "\n".join(
            line for line in content.splitlines() if not line.strip().startswith("if: ${{ secrets")
        ) + "\n"

body = {
    "message": "ci: test workflow variant " + WORKFLOW,
    "content": base64.b64encode(content.encode()).decode(),
}
if sha:
    body["sha"] = sha
req = urllib.request.Request(
    BASE + "/contents/.github/workflows/build-ipa.yml",
    data=json.dumps(body).encode(),
    headers={**H, "Content-Type": "application/json"},
    method="PUT",
)
resp = json.load(urllib.request.urlopen(req))
print("pushed:", resp["commit"]["sha"][:10])

print("waiting for run...")
for i in range(40):
    time.sleep(10)
    req = urllib.request.Request(BASE + "/actions/runs?per_page=1", headers=H)
    runs = json.load(urllib.request.urlopen(req))
    if not runs.get("workflow_runs"):
        continue
    run = runs["workflow_runs"][0]
    if run["head_sha"][:10] != resp["commit"]["sha"][:10]:
        continue
    if run["status"] == "completed":
        print("run:", run["id"], run["conclusion"])
        req = urllib.request.Request(BASE + "/actions/runs/%d/jobs" % run["id"], headers=H)
        jobs = json.load(urllib.request.urlopen(req))
        for j in jobs.get("jobs", []):
            print("  job:", j["name"], j["conclusion"])
        break
    print("  ...", run["status"])
else:
    print("timeout waiting")