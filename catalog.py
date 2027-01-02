import colorsys, hashlib, json, math, pathlib, io, base64
from PIL import Image, ImageDraw
groups=[('Gaming', 'Neon Night City|Vice City Sunset|Liberty City Rain|San Andreas Gold|Los Santos Midnight|Ancient Egypt|Odyssey Aegean|Valhalla Frost|Mirage Sand|Unity Paris|Black Flag Ocean|Brotherhood Rome|Hidden Blade|Medieval Creed|Wild West|Outlaw Camp|Frontier Dawn|Blockcraft Forest|Nether Ember|Ender Violet|Diamond Mine|Redstone Circuit|Overworld Dawn|Deep Dark|Creeper Lime|Spartan Steel|Alien Ring|Covenant Violet|Doom Inferno|Mars Facility|Hellgate|Vault Blue|Wasteland Amber|Nuclear Green|Night City Chrome|Phantom Liberty|Samurai Neon|Ghost Hunt|Fog Realm|Blood Trial|Survival Forest|Horror Mansion|Resident Dusk|Raccoon Noir|Battlefield Dawn|Urban Warfare|Desert Ops|Arctic Ops|Black Ops|Modern Warfare|Titanfall Steel|Apex Arena|Rocket League Glow|Forza Horizon|Need for Speed|Underground Racer|Street Drift|Saints Purple|Gotham Night|Arkham Steel|Metropolis Blue|God of War Frost|Olympian Gold|Norwegian Rune|Hyrule Meadow|Kingdom Twilight|Elden Gold|Dark Souls Ember|Bloodborne Moon|Sekiro Crimson'), ('Formula 1', 'Ferrari Rosso|Ferrari Giallo|Scuderia Carbon|Maranello Night|Red Bull Navy|Red Bull Energy|Milton Keynes Gold|Mercedes Silver|Mercedes Petronas|Silver Arrow|McLaren Papaya|McLaren Chrome|Woking Midnight|Aston Martin Racing Green|Aston Lime|Williams Heritage|Williams Racing Blue|Alpine Tricolour|Alpine Pink|Haas Monochrome|Haas Crimson|Sauber Lime|Racing Bulls Blue|Cadillac Gold|Classic Lotus Gold|Classic Lotus Green|Jordan Yellow|Benetton Retro|Brawn Neon|Tyrrell Navy|Brabham Martini|Ligier Blue|Silverstone Rain|Monaco Harbour|Spa Forest|Monza Rosso|Suzuka Sakura|Interlagos Sunset|Bahrain Desert|Jeddah Night|Singapore Neon|Las Vegas Lights|Miami Vice|Austin Lone Star|Mexico Fiesta|Zandvoort Orange|Hungaroring Gold|Imola Heritage|Barcelona Sunset|Abu Dhabi Twilight'), ('RGB & Neon', 'Ultraviolet|Electric Blue|Laser Red|Acid Green|Neon Lime|Plasma Pink|Synthwave|Vaporwave|Rainbow Prism|RGB Ice|RGB Fire|RGB Galaxy|Laser Grid|Cyber Mint|Neon Coral|Electric Cyan|Hyper Purple|Magenta Pulse|Blue Plasma|Neon Peach|Electric Gold|Luminous Jade|Midnight RGB|Digital Sunset|Hologram|Arcade Glow|Retro CRT|Glitch Violet|Pulse Orange|Laser Teal|Neon Rose|Photon Blue|Aurora RGB|Pixel Pink|Cyber Yellow|Vivid Orchid|Fluorescent Mint|Electric Lavender|Neon Tangerine|Prism Night'), ('Premium', 'Carbon Fibre|Black Gold|Titanium|Brushed Steel|Champagne Chrome|Obsidian Copper|Forged Carbon|Platinum|Rose Gold|Gunmetal|Dark Aluminium|Satin Silver|Onyx Pearl|Bronze|Graphene|Ceramic White|Midnight Chrome|Imperial Gold|Copper Patina|Pearlescent Blue|Sapphire Steel|Ruby Metal|Emerald Metal|Amethyst Chrome|Luxury Navy|Matte Graphite|Smoked Glass|Pearl Black|Velvet Gold|Carbon Red'), ('Nature & Space', 'Northern Lights|Milky Way|Orion Nebula|Andromeda|Lunar Eclipse|Solar Flare|Saturn Rings|Mars Dust|Neptune Blue|Jupiter Storm|Ocean Depths|Coral Reef|Pacific Mist|Arctic Ice|Glacier|Thunderstorm|Storm Cloud|Desert Dunes|Sahara Night|Forest Canopy|Pine Woodland|Autumn Leaves|Cherry Blossom|Lavender Field|Sunset Coast|Sunrise Peak|Volcanic Ash|Tropical Lagoon|Mountain Snow|Blue Hour'), ('Classic', 'Afterdark Graphite|Midnight Blue|Crimson|Emerald|Royal Purple|Arctic Slate|Sunset Orange|Warm Gold|Monochrome|Rose Quartz|Lavender|Ocean Teal|Slate Blue|Coffee|Mocha|Forest Green|Dusty Rose|Soft Peach|Pastel Mint|Pastel Blue|Pastel Violet|Cream|Sandstone|Ink|Charcoal|Retro Beige|Classic Navy|Burgundy|Olive|Silver Grey')]
def rgb(h,s,v):return '#'+''.join(f'{round(c*255):02x}' for c in colorsys.hsv_to_rgb(h%1,s,v))
def color(name,cat,i):
    if name=="Afterdark Graphite": return ["#10151F","#1D2938","#94EAD4","#384B5F"]
    n=name.lower(); h=(int(hashlib.sha256(name.encode()).hexdigest()[:8],16)%360)/360
    matches=[(('rosso','ferrari','red','crimson','blood','ruby','scarlet','ember','inferno','flame'),0.01),(('papaya','orange','sunset','copper','bronze','mars','desert','amber'),.075),(('gold','yellow','sand','champagne','cream'),.12),(('lime','acid','neon green','toxic'),.25),(('green','emerald','forest','jade','meadow','mint'),.40),(('teal','petronas','ocean','lagoon','cyan','ice','arctic'),.52),(('blue','navy','williams','alpine','silverstone','sapphire','neptune'),.60),(('violet','purple','lavender','amethyst','ultraviolet'),.75),(('pink','rose','magenta','sakura','orchid'),.91)]
    for terms,value in matches:
        if any(t in n for t in terms): h=value; break
    h=(h+((i%7)-3)*.008)%1
    neutral=any(x in n for x in ['graphite','silver','steel','titanium','monochrome','charcoal','gunmetal','carbon','platinum','grey','chrome','aluminium'])
    sat=.10 if neutral else (.78 if cat=='RGB & Neon' else .60)
    if 'pastel' in n: sat=.35
    bg=rgb(h,.12 if neutral else .29,.15+(i%5)*.008)
    panel=rgb(h,.10 if neutral else .24,.22+(i%4)*.014)
    accent=rgb(h,sat,.83+(i%5)*.035)
    edge=rgb(h,.12 if neutral else .28,.36)
    return [bg,panel,accent,edge]
def catalog(friend=False):
    out=[];used=set()
    for cat, raw in groups:
        for name in raw.split('|'):
            i=len(out)+1
            colors=color(name,cat,i)
            while tuple(colors) in used:
                x=int(colors[3][1:],16); colors[3]='#'+f'{(x+0x000103)%0x1000000:06x}'
            used.add(tuple(colors))
            out.append(dict(id=f'{i:03}',name=name,category=cat,colors=colors))
    assert len(out)==250 and len(set(x['name'] for x in out))==250
    return out
# Original individually illustrated artwork, packed in ten 5×5 WebP atlases.
# IDs and palettes are deliberately unchanged; the artwork is independent.
from functools import lru_cache
ART_CELL=192
ART_ROOT=pathlib.Path(__file__).resolve().parent/'icon-art'
@lru_cache(maxsize=2)
def art_sheet(number):
    path=ART_ROOT/f'sheet-{number:02}.webp'
    with Image.open(path) as source:
        if source.size!=(ART_CELL*5,ART_CELL*5):
            raise ValueError(f'Invalid icon art dimensions: {path}')
        return source.convert('RGBA')

def icon(t,brand='spotify',size=128):
    index=int(t['id'])-1
    if not 0<=index<250: raise ValueError('Invalid icon ID')
    sheet,cell=divmod(index,25)
    y,x=divmod(cell,5)
    p=ART_CELL
    return art_sheet(sheet+1).crop((x*p,y*p,(x+1)*p,(y+1)*p)).resize((size,size),Image.Resampling.LANCZOS)

def make(out,brand,friend=False):
    out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
    data=catalog(friend); folder=out/'icons';folder.mkdir(exist_ok=True)
    for t in data:
        im=icon(t,brand,128)
        if brand=='spotify':
            icon(t,brand,256).save(folder/(t['id']+'.ico'),sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
            im.save(folder/(t['id']+'.png'));t['icon']='icons/'+t['id']+'.png'
        else:
            im.save(folder/(t['id']+'.png'))
            t['icon']='icons/'+t['id']+'.png'
    (out/'catalog.js').write_text('globalThis.AD_CATALOG='+json.dumps(data,separators=(',',':'))+';\n')
    (out/'icon-index.json').write_text(json.dumps([{'id':t['id'],'name':t['name'],'category':t['category']} for t in data],indent=2))

