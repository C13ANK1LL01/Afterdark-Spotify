const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const dir=path.join(__dirname,'dist','desktop-package','extension');
const context=vm.createContext({});
for(const f of ['catalog.js','core.js'])vm.runInContext(fs.readFileSync(path.join(dir,f),'utf8'),context);
const A=context.AD;assert.equal(A.catalog.length,250);assert.equal(new Set(A.catalog.map(t=>t.id)).size,250);
assert.equal(A.catalog.filter(t=>t.category==='Formula 1').length,50);
assert.equal(A.catalog.filter(t=>t.category==='Gaming').length,70);
const s=A.clean({theme:'bogus',icon:'005',custom:{accent:'#ff0044',bg:'url(bad)'},favorites:{theme:['003','003','bad']}});
assert.equal(s.theme,A.defaults().theme);assert.equal(s.icon,'005');assert.equal(s.custom.accent,'#ff0044');assert.equal(s.custom.bg,undefined);assert.equal(s.favorites.theme.length,1);
assert.equal(A.palette(s).accent,'#ff0044');
const manifest=JSON.parse(fs.readFileSync(path.join(dir,'manifest.json'),'utf8'));
assert.equal(manifest.version,'5.7.9');assert.deepEqual(manifest.permissions,['storage']);assert.deepEqual(manifest.content_scripts[0].matches,['https://open.spotify.com/*']);
for(const f of manifest.content_scripts[0].js)assert(fs.existsSync(path.join(dir,f)));
for(const t of A.catalog){assert(fs.existsSync(path.join(dir,t.icon)));assert(fs.existsSync(path.join(dir,'icons','scene-logo-v3',t.id+'.ico')));}
const content=fs.readFileSync(path.join(dir,'content.js'),'utf8');
assert(content.includes('if(selected!==EDITION) return'));assert(content.includes('afterdark4'));assert(content.includes('dialog.replaceChildren()'));assert(!/setInterval|MutationObserver|fetch\(/.test(content));
const root=path.dirname(dir);
const profiles=fs.readFileSync(path.join(root,'ChromeProfiles.ps1'),'utf8');assert(profiles.includes('--app='));assert(!profiles.includes('--user-data-dir'));assert(!profiles.includes('--load-extension'));assert(!profiles.includes('Cookies'));
assert(!fs.existsSync(path.join(root,'app')));
for(const f of ['NativeThemeCore.ps1','Native-Themes.ps1','Launch-Native.ps1','native-user.css','Apply-Icon-Link.ps1','Manage-Updates.ps1','Manage-Updates.cmd'])assert(fs.existsSync(path.join(root,f)));
const native=fs.readFileSync(path.join(root,'NativeThemeCore.ps1'),'utf8');assert(native.includes("Start-Process -FilePath 'spotify:'"));assert(native.includes("'current_theme'"));assert(native.includes("@('auto')"));assert(!/Invoke-WebRequest|Invoke-Expression|--enable-devtools|disable-spotify-updates|drm/i.test(native.replace(/^#.*$/gm,'')));
const setup=fs.readFileSync(path.join(root,'Setup.ps1'),'utf8');assert(setup.includes('Set-AfterdarkNativeShortcuts'));assert(setup.includes('Request-AfterdarkDependencies'));assert(setup.includes('Request-AfterdarkSpotifyReplacement'));for(const f of ['SpotifyReplacement.ps1','Replace-Spotify.ps1','Replace-Spotify.cmd'])assert(fs.existsSync(path.join(root,f)));assert(!native.includes("Invoke-AfterdarkWingetInstall"));assert(!setup.includes("throw 'Google Chrome is required"));
const css=fs.readFileSync(path.join(root,'native-user.css'),'utf8');assert(css.includes('--ad-glass-main'));assert(css.includes('background-image:var(--ad-backdrop)'));assert(css.includes('/*__AFTERDARK_GLASS_VARS__*/'));assert(native.includes('Import-AfterdarkWallpaper'));assert(native.includes('3840.0'));assert(native.includes('2160.0'));assert(native.includes("'overwrite_assets'"));assert(native.includes("Get-AfterdarkWallpaperAssetName"));
console.log('250/250 assets, validated settings, isolated activation, minimal permissions and app-mode packaging passed.');



