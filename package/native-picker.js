((catalog,edition,revision)=>{
 function mount(){
 if(document.getElementById('afterdark-picker'))return;
 const host=document.createElement('div');
 host.id='afterdark-picker';
 host.style.cssText='position:fixed;right:16px;bottom:108px;z-index:10000;-webkit-app-region:no-drag';
 const ui=host.attachShadow({mode:'open'});
 ui.innerHTML=`<style>
 :host{font:14px system-ui;color:white}button,input,select{font:inherit;color:white;background:#242531;border:1px solid #ffffff25;padding:9px 13px;border-radius:12px}
 button,select{cursor:pointer}button:hover,button[aria-pressed=true]{background:#394845;border-color:#85f3ce}
 #toggle{border-radius:30px;box-shadow:0 3px 14px #0006;font-weight:700;background:#182326;border-color:#86ffdc;color:#a5ffe1}
 dialog{background:#111219;color:white;width:min(540px,82vw);border:1px solid #ffffff30;border-radius:20px;padding:20px;box-shadow:0 20px 70px #0009}
 dialog::backdrop{background:#0005}header,section,footer{display:flex;gap:10px;align-items:center;justify-content:space-between}
 strong{font-size:20px}section{margin:14px 0}input{flex:1;min-width:0}main{height:45vh;overflow:auto;display:grid;grid-template-columns:1fr 1fr;gap:8px;align-content:start}
 main button{text-align:left;font-size:13px}i{display:block;height:28px;border-radius:6px;margin-bottom:6px}footer{margin-top:14px;color:#b8c2cb;font-size:13px}
 </style><button id="toggle">◈ Themes</button><dialog aria-label="Afterdark themes"><header><strong>Afterdark Themes</strong><button aria-label="Close">✕</button></header>
 <section><input type="search" placeholder="Search themes" aria-label="Search themes"><select aria-label="Category"><option value="">All categories</option></select></section>
 <main></main><footer><span aria-live="polite"></span><button>Reset to Studio</button></footer></dialog>`;
 document.body.append(host);
 const q=s=>ui.querySelector(s), panel=q('dialog'),search=q('input'),filter=q('select'),list=q('main');
 const key='afterdark.palette.'+edition,root=document.documentElement;
 let active='';
 for(const category of [...new Set(catalog.map(t=>t.category))].sort())filter.add(new Option(category,category));
 const vars=['--ad-base','--ad-backdrop','--ad-glass-main','--ad-glass-side','--ad-glass-card','--ad-glass-hover','--ad-glass-chrome','--spice-button','--spice-button-active'];
 function apply(t){
 active=t?.id||'';
 if(t){
 const [bg,panelColor,accent,edge]=t.colors;
 const values=[bg,'radial-gradient(ellipse at 85% 8%,'+accent+'88,transparent 54%),linear-gradient(140deg,'+bg+','+edge+','+panelColor+')',bg+'52',panelColor+'80',panelColor+'99',edge+'cc',panelColor+'dd',accent,accent];
 vars.forEach((v,i)=>root.style.setProperty(v,values[i],'important'));
 }else vars.forEach(v=>root.style.removeProperty(v));
 try{localStorage.setItem(key,JSON.stringify({revision,active}))}catch{}
 q('span').textContent=t?t.name:'Theme Studio settings';
 for(const b of list.children)b.setAttribute('aria-pressed',b.dataset.id===active);
 }
 function render(){
 list.replaceChildren();
 for(const t of catalog){
 if(filter.value&&filter.value!==t.category||!t.name.toLowerCase().includes(search.value.trim().toLowerCase()))continue;
 const b=document.createElement('button'),swatch=document.createElement('i');
 swatch.style.background='linear-gradient(115deg,'+t.colors.join(',')+')';
 b.append(swatch,t.name);b.dataset.id=t.id;b.setAttribute('aria-pressed',active===t.id);
 b.onclick=()=>apply(t);list.append(b);
 }
 if(!list.children.length)list.textContent='No matching themes';
 }
 let saved;
 try{saved=JSON.parse(localStorage.getItem(key))}catch{}
 const selected=catalog.find(t=>saved?.revision===revision&&t.id===saved.active);
 if(selected)apply(selected);else q('span').textContent='Theme Studio settings';
 search.oninput=filter.onchange=render;
 q('#toggle').onclick=()=>{render();panel.showModal();search.focus()};
 q('header button').onclick=()=>panel.close();
 q('footer button').onclick=()=>apply(null);
 }
 // Spicetify can load theme.js before Spotify's React root is attached,
 // and Spotify frequently renames its internal root selectors. Do not gate
 // the picker on private class names: this script only runs inside Spotify.
 function ready(){
   if(document.body){mount();return}
   setTimeout(ready,50);
 }
 if(document.readyState==='loading'){
   document.addEventListener('DOMContentLoaded',ready,{once:true});
 }
 ready();
})(__AD_ITEMS__,__AD_EDITION__,"__AD_REVISION__");
