((catalog,edition,revision,installedIcon,releaseVersion,bridgeToken)=>{
 'use strict';
 let PAGE_SIZE=36;
 function luminance(hex){
   const value=hex.slice(1);
   return [0,2,4].map(i=>parseInt(value.slice(i,i+2),16)/255)
     .map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4)
     .reduce((sum,v,i)=>sum+v*[.2126,.7152,.0722][i],0);
 }
 function ink(hex){return luminance(hex)>.179?'#000000':'#ffffff'}
 function contrast(a,b){
   const x=luminance(a),y=luminance(b);
   return (Math.max(x,y)+.05)/(Math.min(x,y)+.05);
 }
 function blend(a,b,t){
   return '#'+[1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-t)+parseInt(b.slice(i,i+2),16)*t).toString(16).padStart(2,'0')).join('');
 }
 function readable(accent,bg){
   for(let step=0;step<=20;step++){
     const shade=blend(accent,ink(bg),step/20);
     if(contrast(shade,bg)>=4.5)return shade;
   }
   return ink(bg);
 }
 function rgba(hex,a){return 'rgba('+[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)).join(',')+','+a+')'}
 function mount(){
   if(!document.body||document.getElementById('afterdark-picker'))return;
   const root=document.documentElement,initial=getComputedStyle(root);
   const read=(name,fallback)=>initial.getPropertyValue(name).trim()||fallback;
   const valid=(s,fallback)=>/^#[a-f0-9]{6}$/i.test(s)?s:fallback;
   const original=[
     valid(read('--ad-base','#10151f'),'#10151f'),
     valid(read('--ad-panel','#1d2938'),'#1d2938'),
     valid(read('--ad-accent','#94ead4'),'#94ead4'),
     valid(read('--ad-edge','#384b5f'),'#384b5f')
   ];
   const wallpaper=read('--ad-background-mode','gradient')==='wallpaper';
   const studioReduced=read('--ad-performance-default','1')==='1';
   const alpha=['main','side','card','hover','chrome'].map((key,i)=>{
     const n=Number(read('--ad-alpha-'+key,[.32,.41,.44,.56,.70][i]));
     return Number.isFinite(n)?Math.max(0,Math.min(1,n)):[.32,.41,.44,.56,.70][i];
   });
   const host=document.createElement('div');
   host.id='afterdark-picker';
   host.style.cssText='position:fixed;right:16px;bottom:108px;z-index:10000;-webkit-app-region:no-drag';
   const ui=host.attachShadow({mode:'open'});
   ui.innerHTML='<style>'+
     ':host{font:14px system-ui;color:var(--ad-panel-text,#fff)}'+
     'button,input,select,#apply-icon,#update-check{font:inherit;color:inherit;background:var(--ad-panel,#242531);border:1px solid var(--ad-outline,#ffffff25);padding:9px 12px;border-radius:10px}'+
     'button,select,input[type=checkbox]{cursor:pointer}button:hover,button[aria-pressed=true]{background:var(--ad-hover,#394845);border-color:var(--ad-accent,#85f3ce)}button:disabled{opacity:.45;cursor:default}'+
     '#toggle{border-radius:30px;box-shadow:0 3px 14px #0005;font-weight:700;color:var(--ad-panel-readable-accent,#a5ffe1);border-color:var(--ad-accent,#86ffdc)}'+
     'dialog{background:var(--ad-panel,#111219);color:var(--ad-panel-text,#fff);width:min(570px,84vw);max-height:85vh;border:1px solid var(--ad-outline,#ffffff30);border-radius:18px;padding:20px;box-shadow:0 20px 70px #0008}'+
     'dialog::backdrop{background:#0007}header,section,footer,nav{display:flex;gap:8px;align-items:center;justify-content:space-between}strong{font-size:20px}section{margin:14px 0}input[type=search]{flex:1;min-width:0}select{max-width:42%}'+
     'main{height:min(43vh,420px);overflow:auto;display:grid;grid-template-columns:1fr 1fr;gap:8px;align-content:start;contain:layout paint}main button{text-align:left;font-size:13px;min-width:0}i{display:block;height:24px;border-radius:6px;margin-bottom:5px}'+
     'nav{margin-top:10px;font-size:13px}footer{margin-top:12px;font-size:13px;flex-wrap:wrap}.mode-switch{display:flex;gap:6px;margin-top:12px}.mode-switch button{flex:1}.icon-preview{width:56px;height:56px;object-fit:contain;display:inline-block;vertical-align:middle;margin-right:8px}.settings-row{display:flex;gap:8px;align-items:center;flex-wrap:wrap;width:100%}.settings-row[hidden]{display:none}#apply-icon,#update-check{font-weight:700;text-decoration:none;color:var(--ad-panel-readable-accent);cursor:pointer}#icon-help{width:100%;font-size:12px;line-height:1.4}section[hidden],main[hidden],nav[hidden]{display:none}#update-settings{line-height:1.5;align-items:flex-start}#update-settings p{margin:0 0 6px;width:100%}label{display:flex;align-items:center;gap:6px}input[type=checkbox]{accent-color:var(--ad-accent);margin:0;width:16px;height:16px}'+
     ':host-context(.afterdark-reduce-effects) #toggle,:host-context(.afterdark-reduce-effects) dialog{box-shadow:none}'+
     '@media(max-width:440px){dialog{padding:12px}main{grid-template-columns:1fr}section{flex-wrap:wrap}select{max-width:100%}}'+
     'dialog.icons{width:min(940px,89vw);background:#15161e;color:#fff}.icons main{grid-template-columns:repeat(5,minmax(0,1fr));height:min(49vh,540px);grid-auto-rows:minmax(86px,1fr);gap:6px}.icons main button{background:#242633;border:2px solid #444756;border-radius:2px;text-align:center;padding:4px;overflow-wrap:anywhere}.icons main button[aria-pressed=true]{border-color:#ffa05d;background:#2e303e}.icons .icon-preview{display:block;margin:0 auto 4px;width:clamp(42px,7vh,80px);height:clamp(42px,7vh,80px);border-radius:9px}.icons #icon-settings{display:grid;grid-template-columns:repeat(4,1fr)}.icons #icon-selection,.icons #icon-help{grid-column:1/-1;text-align:left;color:#dbdeea}.icons #icon-settings button,.icons nav button{background:#fafafa;color:#15161e;border-radius:2px;font-weight:500}.icons button:disabled{opacity:.48;cursor:default}.icons main button:hover{border-color:#ffaf78}@media(max-width:670px){.icons main{grid-template-columns:repeat(3,1fr)}.icons #icon-settings{grid-template-columns:repeat(2,1fr)}}'+
     '</style><button id="toggle" aria-label="Open Afterdark themes">◈ Themes</button>'+
     '<dialog aria-label="Afterdark themes and icons"><header><strong>Afterdark <small id="loaded-version"></small></strong><button id="close" aria-label="Close">✕</button></header>'+
     '<div class="mode-switch" role="group" aria-label="Customization"><button id="themes-tab" aria-pressed="true">Themes</button><button id="icons-tab" aria-pressed="false">App icons</button><button id="updates-tab" aria-pressed="false">Updates</button></div>'+
     '<section id="catalog-search"><input type="search" placeholder="Search all 250 themes" aria-label="Search themes"><select aria-label="Category"><option value="">All categories</option></select></section>'+
     '<main aria-label="Available themes"></main><nav id="catalog-pages" aria-label="Theme pages"><button id="prev" aria-label="Previous page">Previous</button><span id="count" aria-live="polite"></span><button id="next" aria-label="Next page">Next</button></nav>'+
     '<footer><div class="settings-row" id="theme-settings"><span id="active" aria-live="polite"></span><button id="reset">Reset to Studio</button><label title="Use solid surfaces instead of wallpaper, blur and animated effects"><input id="reduce" type="checkbox"> Performance mode</label></div>'+
     '<div class="settings-row" id="icon-settings" hidden><span id="icon-selection" aria-live="polite"></span><span id="icon-help" role="status"></span><button id="import-ico">Import ICO</button><button id="icon-default">Reset default</button><button id="apply-icon" type="button" disabled>Apply icon</button><button id="icon-close">Close</button></div><div class="settings-row" id="update-settings" hidden><p id="update-version"></p><p>Afterdark can check automatically at sign-in and when you open the app. Verified updates install when safe, without restarting Spotify.</p><button id="update-check" type="button">Check for updates</button><button id="update-toggle" type="button">Automatic updates</button><span id="update-state" role="status"></span><p>Check now, enable or disable automatic updates right here.</p></div></footer></dialog>';
   document.body.append(host);
   const q=s=>ui.querySelector(s), panel=q('dialog'),search=q('input[type=search]'),filter=q('select'),list=q('main');
   const key='afterdark.palette.'+edition;
   let active='',page=0,matched=[],saved,mode='themes',candidateIcon='221',confirmedIcon='',requestNumber=0;
   const bridgeURL='http://127.0.0.1:'+(edition==='Gaming'?47652:47651);
   const bridgeReady=/^[a-f0-9]{64}$/.test(bridgeToken);
   async function bridge(path,method='GET'){
     if(!bridgeReady)throw new Error('Afterdark helper not initialized');
     const response=await fetch(bridgeURL+path,{method,headers:{'X-Afterdark-Token':bridgeToken},cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(path==='/import'?180000:24000)});
     if(!response.ok)throw new Error('Windows helper returned '+response.status);
     const data=await response.json();if(!data.ok||(data.version!==releaseVersion&&!path.startsWith('/update/')))throw new Error('Helper version differs; reopen Afterdark');return data;
   }
   try{saved=JSON.parse(localStorage.getItem(key))}catch{}
   const validSave=saved?.revision===revision;
   let reduced=validSave&&typeof saved.reduced==='boolean'?saved.reduced:studioReduced;
   const items=catalog;
   const byId=new Map(items.map(t=>[t.id,t]));
   const custom=id=>/^ico[a-f0-9]{64}$/.test(id||'');
   const iconInfo=id=>custom(id)?{name:'Imported ICO '+id.slice(3,9),id}:byId.get(id);
   if(iconInfo(installedIcon))candidateIcon=installedIcon;
   confirmedIcon=candidateIcon;
   let busy=false;
   function controls(){
     q('#apply-icon').disabled=busy||candidateIcon===confirmedIcon;
     q('#import-ico').disabled=q('#icon-default').disabled=busy;
   }
   q('#icon-close').onclick=()=>panel.close();
   q('#icon-default').onclick=()=>{++requestNumber;updateIcon(iconInfo('221'))};
   q('#import-ico').onclick=async()=>{
     ++requestNumber;busy=true;controls();
     q('#icon-help').textContent='Choose a local .ico file in Windows.';
     try{
       const data=await bridge('/import','POST');
       if(custom(data.id))updateIcon(iconInfo(data.id));
       else q('#icon-help').textContent='Import cancelled.';
     }catch{q('#icon-help').textContent='Could not import. Open Afterdark and choose a valid ICO up to 2 MB.'}
     finally{busy=false;controls()}
   };
   q('#update-version').textContent='Loaded theme version: '+releaseVersion;
   q('#loaded-version').textContent='v'+releaseVersion;
   const paletteVars=['--ad-base','--ad-panel','--ad-accent','--ad-edge','--ad-backdrop','--ad-glass-main','--ad-glass-side','--ad-glass-card','--ad-glass-hover','--ad-glass-chrome'];
   for(const category of [...new Set(items.map(t=>t.category))].sort())filter.add(new Option(category,category));
   const set=(name,value)=>root.style.setProperty(name,value,'important');
   function textTokens(colors){
     const [bg,side,accent]=colors;
     set('--ad-text',ink(bg));set('--ad-panel-text',ink(side));set('--ad-accent-ink',ink(accent));
     set('--ad-readable-accent',readable(accent,bg));set('--ad-panel-readable-accent',readable(accent,side));
     set('--ad-color-scheme',ink(bg)==='#ffffff'?'dark':'light');
   }
   function persist(){try{localStorage.setItem(key,JSON.stringify({revision,active,reduced}))}catch{}}
   function setPerformance(value){
     reduced=!!value;root.classList.toggle('afterdark-reduce-effects',reduced);q('#reduce').checked=reduced;
   }
   function apply(t){
     active=t?.id||'';
     if(t){
       const [bg,side,accent,edge]=t.colors;
       [bg,side,accent,edge].forEach((v,i)=>set(paletteVars[i],v));
       if(!wallpaper)set('--ad-backdrop','radial-gradient(ellipse at 85% 8%,'+accent+'55,transparent 54%),linear-gradient(140deg,'+bg+','+edge+','+side+')');
       [bg,side,side,edge,side].forEach((v,i)=>set(paletteVars[i+5],rgba(v,alpha[i])));
       textTokens(t.colors);
     }else{
       paletteVars.forEach(v=>root.style.removeProperty(v));
       textTokens(original);
     }
     q('#active').textContent=t?t.name:'Theme Studio settings';
     for(const b of list.children)if(b.dataset.id)b.setAttribute('aria-pressed',b.dataset.id===active);
   }
   function updateIcon(t){
     if(!t||!iconInfo(t.id))return;
     candidateIcon=t.id;
     q('#icon-selection').textContent='Current: '+iconInfo(confirmedIcon).name+'   |   Selected: '+t.name+(custom(t.id)?'':' (ID '+t.id+')');
     q('#icon-help').textContent=confirmedIcon===candidateIcon?'Already applied.':'Press Apply icon to save this selection.';controls();
     for(const b of list.children)if(b.dataset.id&&mode==='icons')b.setAttribute('aria-pressed',b.dataset.id===candidateIcon);
   }
   function changeMode(next){
     mode=next;search.value='';filter.value='';
     const icons=next==='icons',updates=next==='updates';
     panel.classList.toggle('icons',icons);PAGE_SIZE=icons?20:36;
     q('#themes-tab').setAttribute('aria-pressed',!icons&&!updates);q('#icons-tab').setAttribute('aria-pressed',icons);q('#updates-tab').setAttribute('aria-pressed',updates);
     q('#theme-settings').hidden=icons||updates;q('#icon-settings').hidden=!icons;q('#update-settings').hidden=!updates;
     q('#catalog-search').hidden=updates;q('#catalog-pages').hidden=updates;list.hidden=updates;
     if(updates){list.replaceChildren();matched=[];page=0;update('/update/status');return}
     search.placeholder=icons?'Search all 250 icons or enter an ID':'Search all 250 themes';
     search.setAttribute('aria-label',icons?'Search app icons':'Search themes');
     list.setAttribute('aria-label',icons?'Available app icons':'Available themes');
     const generation=++requestNumber;
     if(icons){
       updateIcon(iconInfo(candidateIcon));
       if(bridgeReady)bridge('/status').then(data=>{
         if(generation!==requestNumber)return;
         if(!iconInfo(data.id))return;if(confirmedIcon===candidateIcon)candidateIcon=data.id;confirmedIcon=data.id;updateIcon(iconInfo(candidateIcon));
       }).catch(()=>{if(generation===requestNumber)q('#icon-help').textContent='Afterdark is unavailable. Press Apply icon to retry.'});
     }
     filterItems();
   }
   function render(){
     const total=matched.length,pages=Math.max(1,Math.ceil(total/PAGE_SIZE));
     page=Math.min(page,pages-1);
     const start=page*PAGE_SIZE,frag=document.createDocumentFragment();
     for(const t of matched.slice(start,start+PAGE_SIZE)){
       const b=document.createElement('button');
       if(mode==='icons'){
         const preview=document.createElement('img');
         preview.className='icon-preview';preview.alt='';preview.width=56;preview.height=56;preview.loading='lazy';preview.decoding='async';
         if(typeof t.iconPreview==='string')preview.src='data:image/webp;base64,'+t.iconPreview;
         b.append(preview,t.name);b.setAttribute('aria-pressed',candidateIcon===t.id);
       }else{
         const swatch=document.createElement('i');swatch.style.background='linear-gradient(115deg,'+t.colors.join(',')+')';
         b.append(swatch,t.name);b.setAttribute('aria-pressed',active===t.id);
       }
       b.dataset.id=t.id;frag.append(b);
     }
     if(!total){const msg=document.createElement('span');msg.textContent=mode==='icons'?'No matching icons':'No matching themes';frag.append(msg)}
     list.replaceChildren(frag);list.scrollTop=0;
     const kind=mode==='icons'?'icons':'themes';
     q('#count').textContent=total?(start+1)+'–'+Math.min(start+PAGE_SIZE,total)+' of '+total+' '+kind:'0 '+kind;
     q('#prev').disabled=page===0;q('#next').disabled=page>=pages-1;
   }
   function filterItems(){
     const term=search.value.trim().toLowerCase(),category=filter.value;
     matched=items.filter(t=>(!category||t.category===category)&&(t.name.toLowerCase().includes(term)||(mode==='icons'&&t.id.includes(term))));
     page=0;render();
   }
   list.addEventListener('click',e=>{
     const button=e.target.closest('button[data-id]');
     if(!button)return;
     const t=byId.get(button.dataset.id);if(t){if(mode==='icons'){if(!busy){++requestNumber;updateIcon(t)}}else{apply(t);persist()}}
   });
   q('#prev').onclick=()=>{if(page>0){page--;render()}};
   q('#next').onclick=()=>{if((page+1)*PAGE_SIZE<matched.length){page++;render()}};
   q('#themes-tab').onclick=()=>changeMode('themes');
   q('#icons-tab').onclick=()=>changeMode('icons');
   // Stop Spotify's document-level bubble handlers intercepting the user gesture.
   // Never navigate Spotify's main frame to an external protocol.
   q('#apply-icon').addEventListener('click',async e=>{
     e.stopPropagation();e.preventDefault();
     const id=candidateIcon, button=q('#apply-icon'), help=q('#icon-help');
     if(button.getAttribute('aria-busy')==='true')return;
     ++requestNumber;busy=true;controls();button.disabled=true;button.setAttribute('aria-busy','true');help.textContent='Applying icon in Windows…';button.textContent='Applying…';let result='Failed';
     try{
       let data;
       for(let attempt=0;attempt<3;attempt++){
         try{data=await bridge('/apply/'+id,'POST');break}
         catch(error){
           if(attempt===2||error.name!=='TypeError')throw error;
           help.textContent='Reconnecting to Afterdark…';
           await new Promise(resolve=>setTimeout(resolve,600*(attempt+1)));
         }
       }
       if(data.id!==id)throw new Error('Windows did not confirm the selected icon');
       confirmedIcon=id;updateIcon(iconInfo(candidateIcon));result='Applied';
       help.textContent='Applied '+iconInfo(id).name+'. '+(data.spotifyShortcuts>0?'Updated '+data.spotifyShortcuts+' Spotify shortcut(s) and Afterdark.':'No existing Spotify shortcut found; Afterdark updated.')+(data.windowIcon?' Windows taskbar identity refreshed.':' Windows may cache the running taskbar icon.');
     }catch(error){
       help.textContent='Afterdark could not confirm the change ('+error.message+'). Press Apply icon to retry.';
     }finally{busy=false;controls();button.removeAttribute('aria-busy');button.textContent=result;setTimeout(()=>{button.textContent='Apply icon'},4000)}
   });
   let autoOn=null;
   async function update(path,method){
     const state=q('#update-state'),check=q('#update-check'),toggle=q('#update-toggle');
     check.disabled=toggle.disabled=true;state.textContent=path==='/update/check'?'Checking…':'Working…';
     try{
       const data=await bridge(path,method);
       autoOn=data.enabled;toggle.textContent='Automatic updates: '+(autoOn?'On':'Off');
       state.textContent=path==='/update/check'?'Check started. Open this tab again in a minute for the result.':
         (data.installed!==releaseVersion?'v'+data.installed+' is installed. Restart Spotify through Afterdark to load it.':data.last||'No checks yet.');
     }catch(error){state.textContent='Could not reach the helper: '+error.message}
     finally{check.disabled=false;toggle.disabled=autoOn===null}
   }
   q('#update-check').onclick=()=>update('/update/check','POST');
   q('#update-toggle').onclick=()=>{if(autoOn!==null)update(autoOn?'/update/off':'/update/on','POST')};
   q('#updates-tab').onclick=()=>changeMode('updates');
   search.oninput=filter.onchange=filterItems;
   q('#toggle').onclick=()=>{if(mode!=='updates')filterItems();else update('/update/status');panel.showModal();(mode==='updates'?q('#update-check'):search).focus({preventScroll:true})};
   q('#close').onclick=()=>panel.close();
   panel.addEventListener('close',()=>{list.replaceChildren();matched=[];page=0});
   q('#reset').onclick=()=>{apply(null);setPerformance(studioReduced);persist()};
   q('#reduce').onchange=()=>{setPerformance(q('#reduce').checked);persist()};
   apply(validSave?byId.get(saved.active):null);
   setPerformance(reduced);root.classList.add('afterdark-themed');
 }
 // One mount after the body exists. No polling, DOM observers, or background
 // rendering. The picker only builds preview nodes while its dialog is open.
 if(document.body)mount();else document.addEventListener('DOMContentLoaded',mount,{once:true});
})(__AD_ITEMS__,__AD_EDITION__,"__AD_REVISION__","__AD_ICON_ID__",__AD_RELEASE_VERSION__,"__AD_BRIDGE_TOKEN__");

