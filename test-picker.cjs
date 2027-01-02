const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch(process.env.AFTERDARK_TEST_CHROMIUM?{executablePath:process.env.AFTERDARK_TEST_CHROMIUM,args:['--no-sandbox']}:{});
 try{
 const catalog=JSON.parse(fs.readFileSync('dist/desktop-package/icon-index.json','utf8'));
 const template=fs.readFileSync('dist/desktop-package/native-user.css','utf8');
 const vars=':root{--ad-base:#10151f;--ad-panel:#1d2938;--ad-accent:#94ead4;--ad-edge:#384b5f;--ad-text:#fff;--ad-panel-text:#fff;--ad-accent-ink:#000;--ad-backdrop:linear-gradient(#10151f,#384b5f);--ad-background-mode:gradient;--ad-performance-default:1;--ad-alpha-main:.32;--ad-alpha-side:.41;--ad-alpha-card:.44;--ad-alpha-hover:.56;--ad-alpha-chrome:.70;--ad-glass-main:rgba(16,21,31,.32);--ad-glass-side:rgba(29,41,56,.41);--ad-glass-card:rgba(29,41,56,.44);--ad-glass-hover:rgba(56,75,95,.56);--ad-glass-chrome:rgba(29,41,56,.70);--ad-rich-blur:blur(8px);--ad-rich-transition:background-color 150ms ease;}';
 const markup='<div id="main"><div class="Root__globalNav">Nav <input data-testid="search-input"></div><div class="Root__top-container"><aside class="Root__left-sidebar">Library</aside><main class="Root__main-view"><div class="main-home-homeHeader">Home</div><div class="main-card-card"><div id="artwork" style="background-image:linear-gradient(red,blue)">Art</div><button class="main-playButton-PlayButton encore-bright-accent-set">Play</button></div><div class="encore-base-set" id="encore" style="color:var(--text-base);background-color:var(--background-base)">Text</div><div class="encore-over-media-set" id="over-media" style="--text-base:rgb(250,250,250);color:var(--text-base)">Media</div></main><aside class="Root__right-sidebar">Queue</aside><div class="Root__now-playing-bar"><div class="x-progressBar-progressBarFill">Progress</div></div></div><div class="main-contextMenu-menu encore-overlay-set">Menu</div></div>';
 const html=(style)=>'<!doctype html><html class="encore-dark-theme"><head><meta charset="utf-8"><style>'+template.replace('/*__AFTERDARK_GLASS_VARS__*/',style)+'</style></head><body>'+markup+'</body></html>';
 const p=await browser.newPage();
 await p.route('https://fixture.test/',r=>r.fulfill({contentType:'text/html',body:html(vars)}));
 await p.goto('https://fixture.test/');
 const load=()=>p.addScriptTag({path:'dist/desktop-package/native-picker.js'});
 await load();await load();
 const host=p.locator('#afterdark-picker'),list=host.locator('main button'),toggle=host.locator('#toggle');
 const style=(selector,key)=>p.locator(selector).evaluate((el,k)=>getComputedStyle(el)[k],key);
 const rootVal=name=>p.evaluate(n=>getComputedStyle(document.documentElement).getPropertyValue(n).trim(),name);
 const perf=()=>p.evaluate(()=>document.documentElement.classList.contains('afterdark-reduce-effects'));
 const rgb=hex=>'rgb('+[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)).join(', ')+')';
 assert.equal(await toggle.count(),1);assert.equal(await list.count(),0);
 assert(await perf());assert.equal(await style('html','backgroundImage'),'none');
 assert.equal(await style('.Root__now-playing-bar','backdropFilter'),'none');
 assert.equal(await style('.main-card-card','transitionProperty'),'none');
 await toggle.click();assert.equal(await list.count(),36);
 let seen=[];
 for(;;){
   const pageResults=await list.evaluateAll(nodes=>nodes.map(n=>{
     n.click();
     const r=getComputedStyle(document.documentElement);
     const l=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4).reduce((s,v,i)=>s+v*[.2126,.7152,.0722][i],0);
     const contrast=(a,b)=>{const x=l(r.getPropertyValue(a).trim()),y=l(r.getPropertyValue(b).trim());return(Math.max(x,y)+.05)/(Math.min(x,y)+.05)};
     return {id:n.dataset.id,bg:r.getPropertyValue('--ad-base').trim(),checks:[contrast('--ad-base','--ad-text'),contrast('--ad-panel','--ad-panel-text'),contrast('--ad-accent','--ad-accent-ink'),contrast('--ad-base','--ad-readable-accent'),contrast('--ad-panel','--ad-panel-readable-accent')]};
   }));
   assert(pageResults.length<=36);
   for(const result of pageResults){
     const expected=catalog.find(t=>t.id===result.id);
     assert.equal(result.bg.toLowerCase(),expected.colors[0].toLowerCase());
     assert(result.checks.every(n=>n>=4.5),result.id+' contrast '+result.checks);
     seen.push(result.id);
   }
   if(await host.locator('#next').isDisabled())break;
   await host.locator('#next').click();
 }
 assert.equal(seen.length,250);assert.equal(new Set(seen).size,250);
 assert.deepEqual(seen,catalog.map(t=>t.id));
 const theme=catalog[249];
 await host.locator('input[type=search]').fill(theme.name);assert.equal(await list.count(),1);await list.first().click();
 const [bg,side,accent]=theme.colors;
 assert.equal((await rootVal('--ad-base')).toLowerCase(),bg.toLowerCase());
 for(const sel of ['.Root__globalNav','.Root__left-sidebar','.Root__right-sidebar','.Root__now-playing-bar','.main-card-card','.main-contextMenu-menu','[data-testid="search-input"]','.main-home-homeHeader'])assert.equal(await style(sel,'backgroundColor'),rgb(side),sel);
 for(const sel of ['.Root__main-view','#encore'])assert.equal(await style(sel,'backgroundColor'),rgb(bg),sel);
 assert.equal(await style('.main-playButton-PlayButton','backgroundColor'),rgb(accent));
 assert.equal(await style('.x-progressBar-progressBarFill','backgroundColor'),rgb(accent));
 assert.equal(await style('#over-media','color'),'rgb(250, 250, 250)');
 assert((await style('#artwork','backgroundImage')).includes('linear-gradient'));
 const contrast=await p.evaluate(()=>{
   const r=getComputedStyle(document.documentElement);
   const l=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4).reduce((s,v,i)=>s+v*[.2126,.7152,.0722][i],0);
   const pair=(a,b)=>{const x=l(r.getPropertyValue(a).trim()),y=l(r.getPropertyValue(b).trim());return(Math.max(x,y)+.05)/(Math.min(x,y)+.05)};
   return [pair('--ad-base','--ad-text'),pair('--ad-panel','--ad-panel-text'),pair('--ad-accent','--ad-accent-ink'),pair('--ad-base','--ad-readable-accent'),pair('--ad-panel','--ad-panel-readable-accent')];
 });
 assert(contrast.every(n=>n>=4.5),JSON.stringify(contrast));
 await host.locator('#reduce').uncheck();assert(!(await perf()));assert((await style('html','backgroundImage')).includes('gradient'));
 assert.equal(await style('.Root__now-playing-bar','backdropFilter'),'blur(8px)');
 await host.locator('#close').click();await host.locator('dialog').waitFor({state:'hidden'});await list.first().waitFor({state:'detached'});assert.equal(await list.count(),0);
 await p.reload();await load();assert.equal(await toggle.count(),1);assert(!(await perf()));assert.equal((await rootVal('--ad-base')).toLowerCase(),bg.toLowerCase());
 await toggle.click();assert.equal(await list.count(),36);
 const baseBeforeIcons=await rootVal('--ad-base');
 await host.locator('#icons-tab').click();assert.equal(await list.count(),36);
 assert.equal(await host.locator('main img').count(),36);
 const firstPreview=host.locator('main img').first();
 assert.match(await firstPreview.getAttribute('src'),/^data:image\/webp;base64,/);
 await p.waitForFunction(()=>{const im=document.querySelector('#afterdark-picker').shadowRoot.querySelector('main img');return im.complete&&im.naturalWidth===56&&im.naturalHeight===56});
 let iconIds=[];
 for(;;){
   const ids=await list.evaluateAll(nodes=>nodes.map(n=>n.dataset.id));
   assert(ids.length<=36);iconIds.push(...ids);
   if(await host.locator('#next').isDisabled())break;
   await host.locator('#next').click();
 }
 assert.deepEqual(iconIds,catalog.map(t=>t.id));
 await host.locator('input[type=search]').fill('250');assert.equal(await list.count(),1);
 await list.first().click();assert.match(await host.locator('#icon-selection').innerText(),/ID 250/);
 const edition=fs.readFileSync('dist/desktop-package/edition.txt','utf8').trim();
 assert.equal(await host.locator('#apply-icon').getAttribute('href'),'afterdark-spotify-icon://select/'+edition+'/250');
 assert.equal(await host.locator('#apply-icon').getAttribute('target'),'_blank');
 await host.locator('#copy-icon-link').click();
 assert(await host.locator('#icon-manual').isVisible());
 assert.equal(await host.locator('#icon-manual').inputValue(),'afterdark-spotify-icon://select/'+edition+'/250');
 assert.match(await host.locator('#icon-help').innerText(),/Win \+ R/);
 assert.equal(await rootVal('--ad-base'),baseBeforeIcons,'Icon choice must not change the theme');
 await host.locator('#close').click();await host.locator('main img').first().waitFor({state:'detached'});
 assert.equal(await host.locator('main img').count(),0);
 await toggle.click();await host.locator('#updates-tab').click();
 assert.equal(await list.count(),0);assert.equal(await host.locator('main img').count(),0);
 assert(await host.locator('#update-settings').isVisible());assert(!(await host.locator('#catalog-search').isVisible()));
 assert.equal(await host.locator('#update-link').getAttribute('href'),'afterdark-spotify-update://manage/'+edition);
 assert.equal(await host.locator('#update-version').innerText(),'Loaded theme version: '+fs.readFileSync('dist/desktop-package/release-version.txt','utf8').trim());
 await host.locator('#close').click();await toggle.click();assert.equal(await list.count(),0);
 await host.locator('#themes-tab').click();
 assert.equal(await host.locator('main img').count(),0);assert.equal(await list.count(),36);
 await host.locator('select').selectOption(catalog[0].category);assert.match(await host.locator('#count').innerText(),/70 themes/);
 await host.locator('input[type=search]').fill('not a theme');assert.equal(await list.count(),0);
 await host.locator('#reset').click();assert.equal(await rootVal('--ad-base'),'#10151f');assert(await perf());
 await p.keyboard.press('Escape');assert(!await host.locator('dialog').isVisible());assert.equal(await list.count(),0);
 // A local wallpaper remains selected when the user changes palettes.
 const p2=await browser.newPage();
 const wallVars=vars.replace('--ad-background-mode:gradient','--ad-background-mode:wallpaper').replace('--ad-performance-default:1','--ad-performance-default:0').replace('linear-gradient(#10151f,#384b5f)','url("./afterdark-wallpapers/full.jpg")');
 await p2.route('**/*',r=>r.request().url()==='https://fixture.test/'?r.fulfill({contentType:'text/html',body:html(wallVars)}):r.abort());
 await p2.goto('https://fixture.test/');await p2.addScriptTag({path:'dist/desktop-package/native-picker.js'});await p2.locator('#toggle').click();await p2.locator('#afterdark-picker main button').first().click();
 assert((await p2.locator('html').evaluate(el=>getComputedStyle(el).backgroundImage)).includes('afterdark-wallpapers/full.jpg'));
 await p2.locator('#reduce').check();assert.equal(await p2.locator('html').evaluate(el=>getComputedStyle(el).backgroundImage),'none');
 console.log('Picker: 250 unique themes, 36 preview limit, no closed-menu previews, full surface colors, contrast, persistence, performance, wallpaper and independent 250-icon browsing passed.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});

