const {chromium}=require('playwright');
const assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const edition='full';
(async()=>{
 const ext=path.resolve(__dirname,'dist/desktop-package/extension');
 const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'ad4-'));
 const ctx=await chromium.launchPersistentContext(tmp,{channel:'chromium',headless:true,ignoreDefaultArgs:['--disable-extensions'],args:['--disable-extensions-except='+ext,'--load-extension='+ext]});
 try{
  await ctx.route('https://open.spotify.com/**',route=>route.fulfill({status:200,contentType:'text/html',body:'<!doctype html><html><head><title>Test fixture only</title></head><body><main class="main-view-container" data-testid="main-view"><a href="#example">Sample navigation</a><div data-testid="card-container">Sample card</div><button id="play" onclick="this.textContent=&#39;Playing&#39;">Play</button></main><aside data-testid="your-library">Sample library</aside></body></html>'}));
  const page=await ctx.newPage();
  await page.goto('https://open.spotify.com/?afterdark4='+edition);
  await page.waitForSelector('#afterdark-app-studio-'+edition,{state:'attached'});
  await page.waitForSelector('#afterdark-spotify-'+edition,{state:'attached'});
  await page.locator('#play').click();assert.equal(await page.locator('#play').textContent(),'Playing');
  const color=await page.locator('main').evaluate(el=>getComputedStyle(el).backgroundColor);assert.notEqual(color,'rgba(0, 0, 0, 0)');
  await page.getByRole('button',{name:'Afterdark themes'}).click();
  await page.getByRole('dialog').waitFor();
  assert.equal(await page.locator('.ad-tile').count(),24);
  await page.getByRole('button',{name:'Icon designs'}).click();
  assert.equal(await page.locator('.ad-icon-preview').count(),24);
  await page.locator('.ad-pick').first().click();
  await page.getByRole('button',{name:'Close',exact:true}).click();
  assert.equal(await page.locator('.ad-tile').count(),0);
  await page.reload();await page.waitForSelector('#afterdark-app-studio-'+edition,{state:'attached'});await page.waitForSelector('#afterdark-spotify-'+edition,{state:'attached'});
  await page.getByRole('button',{name:'Afterdark themes'}).click();
  assert.equal(await page.locator('#preview-icon').isVisible(),true);
  const plain=await ctx.newPage();await plain.goto('https://open.spotify.com/');await plain.waitForTimeout(400);assert.equal(await plain.locator('[id^="afterdark-app-studio"]').count(),0);
  const other=await ctx.newPage();await other.goto('https://open.spotify.com/?afterdark4='+(edition==='full'?'gaming':'full'));await other.waitForTimeout(400);assert.equal(await other.locator('[id^="afterdark-app-studio"]').count(),0);
  console.log('Actual Chromium fixture: activation, appearance, preserved button, studio pagination, icon save/reload, clean close and edition isolation passed.');
 }finally{await ctx.close();fs.rmSync(tmp,{recursive:true,force:true});}
})().catch(e=>{console.error(e);process.exit(1)});
