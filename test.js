const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path');
const root=path.join(__dirname,'dist');
function load(dir) {
 const ctx=vm.createContext({console});
 if(dir==='netflix'){for(const file of ['catalog.js','core.js'])vm.runInContext(fs.readFileSync(path.join(root,dir,file),'utf8'),ctx)}
 else {const code=fs.readFileSync(path.join(root,dir,'afterdark.js'),'utf8');vm.runInContext(code.slice(0,code.indexOf('globalThis.ADStudio =')),ctx)}
 return ctx;
}
(async()=>{
for(const dir of ['spotify']){
 const ctx=load(dir),A=ctx.AD,C=A.catalog;
 assert.equal(C.length,250);assert.equal(new Set(C.map(t=>t.id)).size,250);assert.equal(new Set(C.map(t=>t.name)).size,250);
 assert.equal(C.filter(t=>t.category==='Formula 1').length,dir==='spotify-friend'?0:50);
 assert.equal(C.filter(t=>t.category==='Gaming').length,dir==='spotify-friend'?120:70);
 assert(C.every(t=>t.colors.length===4&&t.colors.every(c=>/^#[a-f0-9]{6}$/.test(c))));
 assert.equal(new Set(C.map(t=>t.colors.join(','))).size,250);
 const d=A.defaults();assert.equal(A.map.get(d.theme).name,'Afterdark Graphite');assert.equal(d.motion,true);
 let s=A.clean({theme:'001',icon:'002',enabled:false,motion:false,custom:{bg:'#abcdef',accent:'} malicious'},favorites:{theme:['001','001','INVALID'],icon:['002']},extra:'bad'});
 assert.equal(s.theme,'001');assert.equal(s.icon,'002');assert.equal(s.enabled,false);assert.equal(s.motion,false);assert.equal(s.custom.bg,'#abcdef');assert.equal(s.custom.accent,undefined);assert.equal(s.favorites.theme.length,1);assert.equal(A.palette(s).bg,'#abcdef');
 assert.equal(A.clean({theme:'bad',icon:'bad'}).theme,d.theme);assert.equal(A.clean({theme:'bad',icon:'bad'}).icon,'default');assert.equal(A.rgb('#ff1100'),'255,17,0');assert.equal(A.fg('#ffffff'),'#101010');assert.equal(A.fg('#000000'),'#ffffff');
 assert.equal(A.clean(JSON.parse(JSON.stringify(s))).custom.bg,'#abcdef');
 for(const item of C){let file=path.join(root,dir,'icons',item.id+(dir==='netflix'?'.png':'.ico'));assert(fs.statSync(file).size>100);}
 console.log(dir+': 250 unique palettes/names/IDs, icon files, category split, settings validation, defaults, JSON roundtrip, contrast and custom-colour logic passed.');
}
})().catch(e=>{console.error(e);process.exit(1)});
