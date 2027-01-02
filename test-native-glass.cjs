const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path'), {chromium}=require('playwright');
const dir=path.join(__dirname,'dist','native-css-fixture');
(async()=>{
  const browser=await chromium.launch(process.env.AFTERDARK_TEST_CHROMIUM?{headless:true,executablePath:process.env.AFTERDARK_TEST_CHROMIUM,args:['--no-sandbox']}:{headless:true});
  try{
    const page=await browser.newPage({viewport:{width:1280,height:720}});
    await page.route('**/*',route=>route.abort());
    const fixture='<div id="main"><div class="Root"><div class="Root__top-container"><aside class="Root__left-sidebar"><div class="main-yourLibraryX-libraryRootlist">Library</div></aside><main class="Root__main-view"><div class="main-view-container main-view-container__scroll-node"><div class="main-card-card"><div id="artwork" style="background-image:linear-gradient(red,blue)">art</div><button id="play">Play</button></div></div></main><div class="Root__now-playing-bar">Player</div></div></div></div>';
    for(const [mode,tint] of Object.entries({'clear':.12,'gaming-hub':.32,'frosted':.58,'solid':.94,'wallpaper':.32,'performance':.58})){
      const css=fs.readFileSync(path.join(dir,mode+'.css'),'utf8');
      await page.setContent('<!doctype html><html class="afterdark-themed'+(mode==='performance'?' afterdark-reduce-effects':'')+'"><meta charset="utf-8"><base href="https://afterdark-fixture.invalid/"><style>'+css+'</style>'+fixture);
      const result=await page.evaluate(()=>{
        const prop=(sel,key)=>getComputedStyle(document.querySelector(sel))[key];
        return {main:prop('.Root__main-view','backgroundColor'),inner:prop('.main-view-container','backgroundColor'),side:prop('.Root__left-sidebar','backgroundColor'),chrome:prop('.Root__now-playing-bar','backgroundColor'),blur:prop('.Root__now-playing-bar','backdropFilter'),root:prop('html','backgroundImage'),body:prop('body','backgroundImage'),transition:prop('.main-card-card','transitionProperty'),art:prop('#artwork','backgroundImage'),button:prop('#play','display'),buttonOpacity:prop('#play','opacity')};
      });
      const alpha=s=>s.startsWith('rgba(')?Number(s.slice(5,-1).split(',').at(-1)):1;
      assert(Math.abs(alpha(result.main)-(mode==='performance'?1:tint))<.011,mode+' main tint '+result.main);
      assert.equal(result.inner,'rgba(0, 0, 0, 0)');assert(alpha(result.chrome)>=.69);assert(result.art.includes('linear-gradient'));assert.equal(result.buttonOpacity,'1');assert.notEqual(result.button,'none');
      assert.equal(result.blur,mode==='frosted'?'blur(8px)':'none');
      assert.equal(result.body,'none');if(mode==='performance')assert.equal(result.transition,'none');
      if(mode==='performance')assert.equal(result.root,'none');else assert(result.root.includes(mode==='wallpaper'?'afterdark-wallpapers/':'radial-gradient'),mode+' backdrop');
    }
    console.log('Native glass CSS fixture: four surface tints, local wallpaper, intact artwork and control opacity passed.');
  }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});

