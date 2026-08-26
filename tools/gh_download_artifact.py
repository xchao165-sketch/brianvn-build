import json
import os
import shutil
import sys
import urllib.request
import zipfile
import io

sys.stdout.reconfigure(encoding="utf-8")
token = open(os.path.join(os.environ["TEMP"], "brianvn_gh_token.txt")).read().strip()
H = {"Authorization": "token " + token, "User-Agent": "brianvn-recovery", "Accept": "application/vnd.github+json"}
BASE = "https://api.github.com/repos/gphucthereal/brianvn"

run_id = int(sys.argv[1]) if len(sys.argv) > 1 else int(open(os.path.join(os.environ["TEMP"], "brianvn_run_id.txt")).read().strip())
artifact_name = sys.argv[2] if len(sys.argv) > 2 else "BRIANVN-nokey-unsigned"
dest = sys.argv[3] if len(sys.argv) > 3 else r"C:\Users\WELCOME\Desktop\app\BRIANVN-nokey-unsigned.ipa"

req = urllib.request.Request(BASE + "/actions/runs/%d/artifacts" % run_id, headers=H)
artifacts = json.load(urllib.request.urlopen(req))
match = None
for a in artifacts.get("artifacts", []):
    print("artifact:", a["name"], a["size_in_bytes"], "bytes")
    if a["name"] == artifact_name:
        match = a
if not match:
    print("NOT FOUND: " + artifact_name)
    sys.exit(1)

req = urllib.request.Request(match["archive_download_url"], headers=H)
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None
opener = urllib.request.build_opener(NoRedirect)
try:
    raw = opener.open(req).read()
except urllib.error.HTTPError as e:
    loc = e.headers.get("Location")
    raw = urllib.request.urlopen(urllib.request.Request(loc)).read()
print("downloaded:", len(raw), "bytes")

zf = zipfile.ZipFile(io.BytesIO(raw))
names = zf.namelist()
print("archive contents:", names)
ipa_zip = next((n for n in names if n.endswith(".ipa.zip") or n.endswith(".ipa")), None)
if ipa_zip is None:
    print("no ipa inside artifact")
    sys.exit(1)

payload = zf.read(ipa_zip)
if ipa_zip.endswith(".zip"):
    inner = zipfile.ZipFile(io.BytesIO(payload))
    ipa_name = next(n for n in inner.namelist() if n.endswith(".ipa"))
    payload = inner.read(ipa_name)

os.makedirs(os.path.dirname(dest), exist_ok=True)
with open(dest, "wb") as f:
    f.write(payload)
print("IPA saved ->", dest, len(payload), "bytes")