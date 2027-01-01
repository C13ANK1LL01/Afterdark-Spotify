import shutil, json, hashlib, subprocess, zipfile
from pathlib import Path
from PIL import Image
import catalog

root=Path(__file__).resolve().parent
dist=root/"dist"
out=dist/'spotify-web'
if out.exists(): shutil.rmtree(out)
shutil.copytree(root/"package",out)
(out/"release-version.txt").write_text((root/"VERSION").read_text().strip()+"\n")
catalog.make(out,'spotify')
for batch in out.glob("*.cmd"):
    batch.write_bytes(batch.read_bytes().replace(b"\r\n",b"\n").replace(b"\n",b"\r\n"))
src=root/"src"
for file in ["core.js","studio.js","studio.css"]:shutil.copy(src/file,out/file)
(out/"studio-inline.js").write_text("globalThis.AD_STUDIO_CSS="+json.dumps((src/"studio.css").read_text())+";\n")
shutil.copy(out/"icons/221.png",out/"icons/default.png")
manifest=json.loads((out/"manifest.json").read_text())
manifest["version"]=(root/"VERSION").read_text().strip()
(out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
for f in out.glob("*.js"):subprocess.run(["node","--check",str(f)],check=True)
subprocess.run(["node",str(root/"test.js")],check=True)
files=[f for f in (out/"icons").glob("*.png") if f.stem.isdigit()]
assert len(list((out/"icons").glob("*.ico")))==250
assert len(files)==len({hashlib.sha256(f.read_bytes()).hexdigest() for f in files})==250
for f in files:
    with Image.open(f) as im:im.verify()
version=(root/"VERSION").read_text().strip()
target=dist/f"Afterdark-Spotify-{version}-Chrome.zip"
with zipfile.ZipFile(target,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    for f in sorted(out.rglob("*")):
        if f.is_file():z.write(f,f.relative_to(out))
with zipfile.ZipFile(target) as z:assert z.testzip() is None
print(target)
