const {chromium}=require('playwright'),assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch();
 try{
 const p=await browser.newPage();
 await p.route('https://fixture.test/',r=>r.fulfill({contentType:'text/html',body:'<body>Player</body>'}));
 await p.goto('https://fixture.test/');
 const load=()=>p.addScriptTag({path:'dist/desktop-package/native-picker.js'});
 await load();await load();
 assert.equal(await p.locator('#toggle').count(),1);
 await p.click('#toggle');
 assert.equal(await p.locator('#afterdark-picker main button').count(),250);
 const name=await p.locator('main button').first().innerText();
 await p.fill('input',name);await p.locator('main button').first().click();
 const backdrop=()=>p.evaluate(()=>document.documentElement.style.getPropertyValue('--ad-backdrop'));
 const color=await backdrop();assert(color.includes('gradient'));
 await p.reload();await load();assert.equal(await p.locator('#toggle').count(),1);await p.click('#toggle');assert.equal(await p.locator('main button').count(),250);await p.locator('header button').click();assert.equal(await backdrop(),color);
 await p.click('#toggle');await p.click('footer button');assert.equal(await backdrop(),'');
 await p.keyboard.press('Escape');assert(!await p.isVisible('dialog'));
 console.log('Picker passed');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
