import shutil, json, hashlib, subprocess, zipfile
from pathlib import Path
from PIL import Image
import catalog

root=Path(__file__).resolve().parent
dist=root/"dist"
out=dist/'spotify'
if out.exists(): shutil.rmtree(out)
shutil.copytree(root/"package",out)
(out/"release-version.txt").write_text((root/"VERSION").read_text().strip()+"\n")
catalog.make(out,'spotify')
for batch in out.glob("*.cmd"):
    batch.write_bytes(batch.read_bytes().replace(b"\r\n",b"\n").replace(b"\n",b"\r\n"))
src=root/"src"
if 'spotify'=="spotify":
    parts=[(out/"catalog.js").read_text(),(src/"core.js").read_text(),(src/"studio.js").read_text(),
           "globalThis.AD_STUDIO_CSS="+json.dumps((src/"studio.css").read_text())+";",
           (src/"spotify-runtime.js").read_text()]
    (out/"afterdark.js").write_text("\n".join(parts),encoding="utf-8")
    (out/"catalog.js").unlink()
else:
    for file in ["core.js","studio.js","studio.css"]:shutil.copy(src/file,out/file)
    shutil.copy(out/"icons/221.png",out/"icons/default.png")
for f in out.glob("*.js"):subprocess.run(["node","--check",str(f)],check=True)
subprocess.run(["node",str(root/"test.js")],check=True)
files=[f for f in (out/"icons").iterdir() if f.stem.isdigit()]
assert len(files)==len({hashlib.sha256(f.read_bytes()).hexdigest() for f in files})==250
for f in files:
    with Image.open(f) as im:im.verify()
version=(root/"VERSION").read_text().strip()
target=dist/f"Afterdark-Spotify-{version}-Windows.zip"
with zipfile.ZipFile(target,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    for f in sorted(out.rglob("*")):
        if f.is_file():z.write(f,f.relative_to(out))
with zipfile.ZipFile(target) as z:assert z.testzip() is None
print(target)
