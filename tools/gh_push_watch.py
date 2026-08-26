import json
import os
import subprocess
import sys
import time
import urllib.request

sys.stdout.reconfigure(encoding="utf-8")
token = open(os.path.join(os.environ["TEMP"], "brianvn_gh_token.txt")).read().strip()
H = {"Authorization": "token " + token, "User-Agent": "brianvn-recovery", "Accept": "application/vnd.github+json"}
BASE = "https://api.github.com/repos/gphucthereal/brianvn"
SRC = r"C:\Users\WELCOME\Desktop\app\BRIANVN\source"
DST = os.path.join(os.environ["TEMP"], "brianvn_repo")

subprocess.run(
    ["robocopy", SRC, DST, "/E", "/NFL", "/NDL", "/NJH", "/NJS", "/XD", ".git"],
    capture_output=True,
)
subprocess.run("git add -A", cwd=DST, shell=True, capture_output=True)
subprocess.run(
    'git -c core.autocrlf=false commit -m "fix: xcodebuild SYMROOT + workflow env guards"',
    cwd=DST,
    shell=True,
    capture_output=True,
)
push = subprocess.run(
    "git push origin main",
    cwd=DST,
    shell=True,
    capture_output=True,
    text=True,
)
out = (push.stdout + push.stderr).replace(token, "***")
print("push:", "OK" if push.returncode == 0 else out[-400:])

print("waiting for run...")
run_id = None
for i in range(30):
    time.sleep(10)
    req = urllib.request.Request(BASE + "/actions/runs?per_page=1", headers=H)
    runs = json.load(urllib.request.urlopen(req))
    if not runs.get("workflow_runs"):
        continue
    run = runs["workflow_runs"][0]
    if run["event"] != "push" or run["run_attempt"] and run["id"] == run_id:
        pass
    if run["status"] == "completed":
        run_id = run["id"]
        print("run:", run_id, run["conclusion"])
        break
    if run_id is None:
        run_id = run["id"]
    print("  ...", run["status"])
if run_id:
    with open(os.path.join(os.environ["TEMP"], "brianvn_run_id.txt"), "w") as f:
        f.write(str(run_id))
    print("run id saved:", run_id)