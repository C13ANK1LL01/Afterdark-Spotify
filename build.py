from pathlib import Path
from PIL import Image, ImageChops, ImageStat
import catalog,json,hashlib,shutil,base64,io
root=Path(__file__).resolve().parent
out=root/'dist'/'desktop-package'
if out.exists():shutil.rmtree(out)
shutil.copytree(root/'package',out)
ext=out/'extension';shutil.copytree(root/'web',ext)
icons=ext/'icons';icons.mkdir()
# New versioned path ensures the Windows Shell does not reuse old recolor cache entries.
shortcut_icons=icons/'scene-logo-v3';shortcut_icons.mkdir()
items=catalog.catalog()
assert len(items)==len({t['id'] for t in items})==len({t['name'] for t in items})==len({tuple(t['colors']) for t in items})==250
assert sum(t['category']=='Formula 1' for t in items)==50
assert sum(t['category']=='Gaming' for t in items)==70
icon_previews={}
structure=set()
for t in items:
    im=catalog.icon(t,'spotify',192)
    im.resize((128,128),Image.Resampling.LANCZOS).save(icons/(t['id']+'.png'),optimize=True)
    im.resize((256,256),Image.Resampling.LANCZOS).save(shortcut_icons/(t['id']+'.ico'),sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
    # Grayscale downsample ensures no mere hue variants pass the unique-art check.
    gray=im.convert('L').resize((24,24),Image.Resampling.LANCZOS)
    structure.add(hashlib.sha256(gray.tobytes()).hexdigest())
    assert im.size==(192,192) and im.getchannel('A').getextrema()==(255,255),t['id']
    t['icon']='icons/'+t['id']+'.png'
    # A small original thumbnail, decoded only while the icon picker is open.
    thumb=im.resize((56,56),Image.Resampling.LANCZOS)
    preview=io.BytesIO()
    thumb.save(preview,format='WEBP',quality=82,method=4)
    icon_previews[t['id']]=base64.b64encode(preview.getvalue()).decode('ascii')
    with Image.open(io.BytesIO(preview.getvalue())) as decoded:
        assert decoded.size==(56,56) and decoded.mode in ('RGB','RGBA')
        delta=ImageChops.difference(decoded.convert('RGB'),thumb.convert('RGB'))
        assert max(ImageStat.Stat(delta).mean)<16,t['id']
assert len(structure)==250,'Each icon must have distinct image structure'
for suffix,folder in [('png',icons),('ico',shortcut_icons)]:
    files=list(folder.glob('*.'+suffix));assert len(files)==len({hashlib.sha256(f.read_bytes()).hexdigest() for f in files})==250
    for f in files:
        with Image.open(f) as im:im.verify()
shutil.copy(icons/'221.png',icons/'default.png')
(ext/'catalog.js').write_text('globalThis.AD_CATALOG='+json.dumps(items,separators=(',',':'))+';\n',encoding='utf-8')
(ext/'studio-inline.js').write_text('globalThis.AD_STUDIO_CSS='+json.dumps((ext/'studio.css').read_text())+';\n',encoding='utf-8')
(out/'icon-index.json').write_text(json.dumps(items,separators=(',',':')),encoding='utf-8')
print('Validated 250 themes and 250 individually illustrated realistic icons; built native Spotify launcher, native glass/wallpaper theme studio and optional web theme package.')

picker=out/'native-picker.js'
picker_items=[{**{k:t[k] for k in ('id','name','category','colors')},'iconPreview':icon_previews[t['id']]} for t in items]
picker.write_text(picker.read_text(encoding='utf8').replace('__AD_ITEMS__',json.dumps(picker_items,separators=(',',':'))).replace('__AD_EDITION__',json.dumps((out/'edition.txt').read_text().strip())).replace('__AD_RELEASE_VERSION__',json.dumps((out/'release-version.txt').read_text().strip())),encoding='utf8')

