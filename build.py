from pathlib import Path
from PIL import Image
import catalog, json, hashlib, shutil
root=Path(__file__).resolve().parent
out=root/'native'/'assets'
if out.exists(): shutil.rmtree(out)
icons=out/'icons';icons.mkdir(parents=True)
items=catalog.catalog()
assert len(items)==len({t['id'] for t in items})==len({t['name'] for t in items})==len({tuple(t['colors']) for t in items})==250
assert sum(t['category']=='Formula 1' for t in items)==50
assert sum(t['category']=='Gaming' for t in items)==70
for t in items:
    catalog.icon(t,'spotify',128).save(icons/(t['id']+'.ico'),sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128)])
files=list(icons.glob('*.ico'))
assert len(files)==len({hashlib.sha256(f.read_bytes()).hexdigest() for f in files})==250
for f in files:
    with Image.open(f) as im: im.verify()
(out/'catalog.json').write_text(json.dumps(items,separators=(',',':')),encoding='utf-8')
(out/'edition.txt').write_text('Full\n')
print('Validated 250 native themes and ICO designs, including edition split.')
