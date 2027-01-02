from pathlib import Path
from PIL import Image
import catalog,json,hashlib,shutil,base64,io
root=Path(__file__).resolve().parent
out=root/'dist'/'desktop-package'
if out.exists():shutil.rmtree(out)
shutil.copytree(root/'package',out)
ext=out/'extension';shutil.copytree(root/'web',ext)
icons=ext/'icons';icons.mkdir()
items=catalog.catalog()
assert len(items)==len({t['id'] for t in items})==len({t['name'] for t in items})==len({tuple(t['colors']) for t in items})==250
assert sum(t['category']=='Formula 1' for t in items)==50
assert sum(t['category']=='Gaming' for t in items)==70
icon_previews={}
for t in items:
    im=catalog.icon(t,'spotify',128)
    im.save(icons/(t['id']+'.png'),optimize=True)
    im.save(icons/(t['id']+'.ico'),sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128)])
    t['icon']='icons/'+t['id']+'.png'
    # A small original thumbnail, decoded only while the icon picker is open.
    thumb=im.resize((40,40),Image.Resampling.LANCZOS).quantize(colors=64)
    preview=io.BytesIO()
    thumb.save(preview,format='PNG',optimize=True)
    icon_previews[t['id']]=base64.b64encode(preview.getvalue()).decode('ascii')
for suffix in ['png','ico']:
    files=list(icons.glob('*.'+suffix));assert len(files)==len({hashlib.sha256(f.read_bytes()).hexdigest() for f in files})==250
    for f in files:
        with Image.open(f) as im:im.verify()
shutil.copy(icons/'221.png',icons/'default.png')
(ext/'catalog.js').write_text('globalThis.AD_CATALOG='+json.dumps(items,separators=(',',':'))+';\n',encoding='utf-8')
(ext/'studio-inline.js').write_text('globalThis.AD_STUDIO_CSS='+json.dumps((ext/'studio.css').read_text())+';\n',encoding='utf-8')
(out/'icon-index.json').write_text(json.dumps(items,separators=(',',':')),encoding='utf-8')
print('Validated 250 themes and 250 original icons; built native Spotify launcher, native glass/wallpaper theme studio and optional web theme package.')

picker=out/'native-picker.js'
picker_items=[{**{k:t[k] for k in ('id','name','category','colors')},'iconPreview':icon_previews[t['id']]} for t in items]
picker.write_text(picker.read_text(encoding='utf8').replace('__AD_ITEMS__',json.dumps(picker_items,separators=(',',':'))).replace('__AD_EDITION__',json.dumps((out/'edition.txt').read_text().strip())).replace('__AD_RELEASE_VERSION__',json.dumps((out/'release-version.txt').read_text().strip())),encoding='utf8')
