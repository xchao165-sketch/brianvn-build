import json
import os
import sys
import urllib.request
import zipfile
import io

sys.stdout.reconfigure(encoding="utf-8")
token = open(os.path.join(os.environ["TEMP"], "brianvn_gh_token.txt")).read().strip()
H = {"Authorization": "token " + token, "User-Agent": "brianvn-recovery", "Accept": "application/vnd.github+json"}
BASE = "https://api.github.com/repos/gphucthereal/brianvn"

run_id = int(sys.argv[1])
req = urllib.request.Request(BASE + "/actions/runs/%d/jobs" % run_id, headers=H)
jobs = json.load(urllib.request.urlopen(req))
for j in jobs["jobs"]:
    if j["conclusion"] != "failure":
        continue
    print("=== JOB:", j["name"][:60])
    for s in j["steps"]:
        print("   step:", s["name"], "->", s.get("conclusion"))
    log_url = j["url"] + "/logs"
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args, **kwargs):
            return None
    opener = urllib.request.build_opener(NoRedirect)
    try:
        req = urllib.request.Request(log_url, headers=H)
        resp = opener.open(req)
        raw = resp.read()
    except urllib.error.HTTPError as e:
        loc = e.headers.get("Location")
        req2 = urllib.request.Request(loc)  # no auth on signed URL
        raw = urllib.request.urlopen(req2).read()
    try:
        zf = zipfile.ZipFile(io.BytesIO(raw))
        text = ""
        for name in zf.namelist():
            if "Build" in name and name.endswith(".txt"):
                text += zf.read(name).decode("utf-8", errors="replace")
        if not text:
            text = raw.decode("utf-8", errors="replace")
    except zipfile.BadZipFile:
        text = raw.decode("utf-8", errors="replace")
    lines = text.splitlines()
    errors = [l for l in lines if "error:" in l.lower() or "FAILED" in l or "** BUILD FAILED **" in l]
    print("   --- error lines (%d) ---" % len(errors))
    seen = set()
    for e in errors[:40]:
        key = e[:150]
        if key not in seen:
            seen.add(key)
            print("   ", e[:200])