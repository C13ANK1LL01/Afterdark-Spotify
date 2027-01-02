const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch(process.env.AFTERDARK_TEST_CHROMIUM?{executablePath:process.env.AFTERDARK_TEST_CHROMIUM,args:['--no-sandbox']}:{});try{
 const p=await browser.newPage(),edition=fs.readFileSync('dist/desktop-package/edition.txt','utf8').trim(),version=fs.readFileSync('dist/desktop-package/release-version.txt','utf8').trim();
 const token='a'.repeat(64);
 await p.route('https://xpui.app.spotify.com/',r=>r.fulfill({contentType:'text/html',body:'<body><div class="Root__top-container">Spotify fixture</div></body>'}));
 await p.goto('https://xpui.app.spotify.com/');
 await p.evaluate(({version,edition})=>{
   window.applied=[];window.selected='221';window.fail=false;window.autoOn=true;window.updateActions=[];
   window.fetch=async (url,opts)=>{
     if(window.fail)throw Error('Blocked');
     if(opts.headers['X-Afterdark-Token']!=='a'.repeat(64)||opts.credentials!=='omit')throw Error('Missing authorization');
     if(url===('http://127.0.0.1:'+(edition==='Gaming'?47652:47651)+'/status'))return new Response(JSON.stringify({ok:true,id:window.selected,version}));
     if(url.includes('/update/')){
       const action=url.split('/').pop();
       if(action==='status'){if(opts.method!=='GET')throw Error('Wrong update status method')}
       else{if(opts.method!=='POST'||!['check','on','off'].includes(action))throw Error('Wrong update action');window.updateActions.push(action);if(action!=='check')window.autoOn=action==='on'}
       return new Response(JSON.stringify({ok:true,version,installed:version,enabled:window.autoOn,last:'Up to date.'}));
     }
     if(opts.method!=='POST'||!url.endsWith('/apply/'+(window.applied.length?'221':'250')))throw Error('Wrong action');
     window.applied.push(url);window.selected=url.split('/').pop();return new Response(JSON.stringify({ok:true,id:window.selected,version,windowIcon:true,spotifyShortcuts:2}));
   };
 },{version,edition});
 await p.addScriptTag({content:fs.readFileSync('dist/desktop-package/native-picker.js','utf8').replace('__AD_BRIDGE_TOKEN__',token).replace('__AD_ICON_ID__','221')});
 const host=p.locator('#afterdark-picker');
 assert.equal(await host.locator('#loaded-version').textContent(),'v'+version);
 await host.locator('#toggle').click();await host.locator('#icons-tab').click();
 await host.locator('input[type=search]').fill('250');await host.locator('main button').click();
 const image=host.locator('main img');await p.waitForFunction(()=>{const im=document.querySelector('#afterdark-picker').shadowRoot.querySelector('main img');return im&&im.complete&&im.naturalWidth===56});
 await host.locator('#apply-icon').click();
 await host.locator('#icon-help').filter({hasText:'Applied'}).waitFor();
 assert.match(await host.locator('#icon-selection').textContent(),/Current: .*Selected:/);
 assert.match(await host.locator('#icon-help').textContent(),/Updated 2 Spotify shortcut/);
 assert.equal(await p.evaluate(()=>window.selected),'250');assert.equal(await p.evaluate(()=>window.applied.length),1);
 assert(await host.locator('#apply-icon').isDisabled());await host.locator('#icon-default').click();assert(await host.locator('#apply-icon').isEnabled());
 await p.evaluate(()=>window.fail=true);await host.locator('#apply-icon').click();
 await host.locator('#icon-help').filter({hasText:'could not confirm'}).waitFor();
 assert.equal(await host.locator('#icon-manual,#copy-icon-link,#apply-icon[href]').count(),0);assert(await host.locator('#apply-icon').isEnabled());assert.equal(await p.evaluate(()=>window.applied.length),1);
 await p.evaluate(()=>window.fail=false);await host.locator('#apply-icon').click();
 await host.locator('#icon-help').filter({hasText:'Applied'}).waitFor();
 assert.equal(await p.evaluate(()=>window.selected),'221');assert.equal(await p.evaluate(()=>window.applied.length),2);assert.equal(browser.contexts()[0].pages().length,1);
 await host.locator('#updates-tab').click();
 await host.locator('#update-toggle').filter({hasText:'Automatic updates: On'}).waitFor();
 await host.locator('#update-toggle').click();
 await host.locator('#update-toggle').filter({hasText:'Automatic updates: Off'}).waitFor();
 await host.locator('#update-toggle').click();
 await host.locator('#update-toggle').filter({hasText:'Automatic updates: On'}).waitFor();
 await host.locator('#update-check').click();
 await host.locator('#update-state').filter({hasText:'Check started'}).waitFor();
 assert.deepEqual(await p.evaluate(()=>window.updateActions),['off','on','check']);
 assert.equal(browser.contexts()[0].pages().length,1);
 console.log('Icon picker shows artwork, authenticates Apply, verifies selected ID and reports blocked requests.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});

