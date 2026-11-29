#!/usr/bin/env python3
"""Builds the release zip: build-zip.py <tag> <output dir>
Session-Flow-<ver>-unzip-me.zip holds "Session Flow <ver>/" with
  Install.desktop   "Install (double-click me)", runs plugin/install.sh in a terminal
  plugin/           this repo at <tag> (git archive)
"""
import io, json, os, subprocess, sys, tarfile, time, zipfile

tag, out = sys.argv[1:3]
repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tar = tarfile.open(fileobj=io.BytesIO(subprocess.run(["git", "-C", repo, "archive", "--format=tar", tag], check=True, capture_output=True).stdout))
version = json.load(tar.extractfile("metadata.json"))["version"]
assert tag == "v" + version, (tag, version)
top = f"Session Flow {version}/"
path = os.path.join(out, f"Session-Flow-{version}-unzip-me.zip")
stamp = time.localtime()[:6]

def add(zf, name, data, mode):
    info = zipfile.ZipInfo(name, stamp)
    info.create_system = 3
    info.external_attr = (mode & 0xFFFF) << 16
    info.compress_type = zipfile.ZIP_DEFLATED
    zf.writestr(info, data)

desktop = """[Desktop Entry]
Type=Application
Name=Install (double-click me)
Comment=Installs Session Flow for Caelestia KDE
Icon=system-software-install
Exec=sh -c "cd \\\\"\\\\$(dirname \\\\"\\\\$1\\\\")\\\\" && exec bash plugin/install.sh" sh %k
Terminal=false
"""
os.makedirs(out, exist_ok=True)
with zipfile.ZipFile(path, "w") as zf:
    add(zf, top, b"", 0o40755)
    add(zf, top + "Install.desktop", desktop, 0o100755)
    add(zf, top + "plugin/", b"", 0o40755)
    for m in tar.getmembers():
        if m.isdir():
            add(zf, top + "plugin/" + m.name.rstrip("/") + "/", b"", 0o40755)
        elif m.isfile():
            add(zf, top + "plugin/" + m.name, tar.extractfile(m).read(), 0o100000 | (m.mode & 0o777))
print(path)
