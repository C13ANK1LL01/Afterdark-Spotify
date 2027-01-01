globalThis.ADStudio = function(root, initial, save, opts={}){
  const iconURL=opts.resolveIcon||((path)=>path);
  const A=globalThis.AD, el=document.createElement('div'); el.className='ad-shell'; root.appendChild(el);
  let s=A.clean(initial), mode='theme', page=0, filter='', category='All', onlyFav=false;
  const cats=[...new Set(A.catalog.map(t=>t.category))];
  el.innerHTML=`<header class="ad-header"><div><h1>Afterdark ${opts.brand} Studio</h1><p>250 colour themes · 250 original icon designs</p></div><button data-act="close">Close</button></header>
  <section class="ad-panel"><div class="ad-row"><h2>Current appearance</h2><label><input type="checkbox" id="enable"> Apply theme</label></div>
  <div class="ad-preview" id="preview"><img id="preview-icon" alt="" hidden><div><strong id="preview-name"></strong><span>Accent preview</span></div></div>
  <div class="ad-controls"><label><input type="checkbox" id="motion"> Reduce interface motion</label><button data-act="default-icon">Default icon</button></div>
  <div class="ad-controls" id="colors"></div>
  <div class="ad-controls"><button data-act="clear-custom">Reset custom colours</button><button data-act="random">Surprise me</button><button data-act="export">Export settings</button><button data-act="import">Import settings</button><button data-act="reset">Restore defaults</button><input id="import-file" type="file" accept=".json,application/json" hidden></div>
  <p class="ad-status" role="status" aria-live="polite"></p><small id="icon-note"></small></section>
  <div class="ad-tabs"><button data-tab="theme" aria-pressed="true">Colour themes</button><button data-tab="icon" aria-pressed="false">Icon designs</button></div>
  <div class="ad-search"><input type="search" id="search" aria-label="Search designs" placeholder="Search collections…"><select id="category" aria-label="Collection"></select><button data-act="favorites" aria-pressed="false">★ Favourites</button></div>
  <div class="ad-grid"></div><div class="ad-row ad-footer"><button data-act="previous">Previous</button><small id="page"></small><button data-act="next">Next</button></div>`;
  const q=x=>el.querySelector(x), status=m=>q('.ad-status').textContent=m;
  if(!opts.close)q('[data-act=close]').remove();
  q('#icon-note').textContent=opts.iconNote||'';
  for(const v of ['All',...cats]){const o=document.createElement('option');o.value=o.textContent=v;q('#category').append(o)}
  for(const k of ['bg','panel','accent','edge']){
    const label=document.createElement('label'), inp=document.createElement('input');inp.type='color';inp.id='color-'+k;label.append(({bg:'Background',panel:'Panel',accent:'Accent',edge:'Border'})[k],inp);q('#colors').append(label);
    inp.addEventListener('change',()=>{s.custom[k]=inp.value;commit('Custom colour applied.');});
    inp.addEventListener('input',()=>{const p=A.palette(s);p[k]=inp.value;paintPreview(p);});
  }
  function paintPreview(p){const node=q('#preview');for(const [k,v] of Object.entries(p))node.style.setProperty('--'+k,v);node.style.setProperty('--text',A.fg(p.bg));node.style.setProperty('--accenttext',A.fg(p.accent))}
  function updateTop(){
    const p=A.palette(s);paintPreview(p);q('#preview-name').textContent=A.map.get(s.theme).name+(Object.keys(s.custom).length?' · Custom':'')+(s.enabled?'':' · Theme off');
    const img=q('#preview-icon');img.hidden=s.icon==='default';if(!img.hidden)img.src=iconURL(A.map.get(s.icon).icon);else img.removeAttribute('src');
    q('#enable').checked=s.enabled;q('#motion').checked=s.motion;for(const k of Object.keys(p))q('#color-'+k).value=p[k];
  }
  function visible(){return A.catalog.filter(t=>(category==='All'||category===t.category)&&(!onlyFav||s.favorites[mode].includes(t.id))&&(t.name+' '+t.category).toLowerCase().includes(filter.toLowerCase()))}
  function render(){
    const rows=visible(), max=Math.max(0,Math.ceil(rows.length/24)-1);page=Math.min(max,Math.max(0,page));const g=q('.ad-grid');g.replaceChildren();
    for(const t of rows.slice(page*24,page*24+24)){
      const a=document.createElement('article');a.className='ad-tile'+(s[mode]===t.id?' selected':'');
      const b=document.createElement('button');b.className='ad-pick';b.setAttribute('aria-pressed',String(s[mode]===t.id));
      if(mode==='theme'){const sw=document.createElement('div');sw.className='ad-swatch';['bg','panel','accent','edge'].forEach((k,i)=>sw.style.setProperty('--'+k,t.colors[i]));sw.append(document.createElement('b'),document.createElement('i'));b.append(sw)}
      else {const img=document.createElement('img');img.className='ad-icon-preview';img.loading='lazy';img.src=iconURL(t.icon);img.alt='';b.append(img)}
      const name=document.createElement('strong'), cat=document.createElement('small');name.textContent=t.name;cat.textContent=t.category+(mode==='icon'?' · #'+t.id:'');b.append(name,cat);b.onclick=()=>{s[mode]=t.id;if(mode==='theme'){s.custom={};s.enabled=true}commit(t.name+' selected.');};
      const f=document.createElement('button');f.className='ad-fav';const yes=s.favorites[mode].includes(t.id);f.textContent=yes?'★':'☆';f.setAttribute('aria-pressed',String(yes));f.setAttribute('aria-label',(yes?'Remove ':'Favourite ')+t.name);f.onclick=()=>{s.favorites[mode]=yes?s.favorites[mode].filter(x=>x!==t.id):[...s.favorites[mode],t.id];commit(yes?'Removed favourite.':'Added favourite.');};a.append(b,f);g.append(a);
    }
    if(!rows.length){const empty=document.createElement('div');empty.className='ad-empty';empty.textContent='No matching designs.';g.append(empty)}
    q('#page').textContent=rows.length+' designs · Page '+(page+1)+' of '+(max+1);
    q('[data-act=previous]').disabled=page===0;q('[data-act=next]').disabled=page===max;
  }
  function commit(msg){s=A.clean(s);try{Promise.resolve(save(s)).then(()=>status(msg)).catch(()=>status('Could not save settings.'));}catch{status('Could not save settings.')}updateTop();render()}
  q('#enable').onchange=e=>{s.enabled=e.target.checked;commit('Theme '+(s.enabled?'enabled.':'disabled.'))};
  q('#motion').onchange=e=>{s.motion=e.target.checked;commit('Motion setting saved.')};
  q('#search').oninput=e=>{filter=e.target.value;page=0;render()};q('#category').onchange=e=>{category=e.target.value;page=0;render()};
  el.querySelectorAll('[data-tab]').forEach(b=>b.onclick=()=>{mode=b.dataset.tab;page=0;el.querySelectorAll('[data-tab]').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));render()});
  function act(k,fn){const b=q('[data-act='+k+']');if(b)b.onclick=fn}
  act('close',opts.close);act('previous',()=>{page--;render()});act('next',()=>{page++;render()});act('favorites',()=>{onlyFav=!onlyFav;q('[data-act=favorites]').setAttribute('aria-pressed',String(onlyFav));page=0;render()});
  act('default-icon',()=>{s.icon='default';commit('Default icon restored.')});
  act('clear-custom',()=>{s.custom={};commit('Custom colours cleared.')});
  act('random',()=>{const rows=visible();if(!rows.length)return;const t=rows[Math.floor(Math.random()*rows.length)];s[mode]=t.id;if(mode==='theme'){s.custom={};s.enabled=true}commit(t.name+' selected.')});
  act('reset',()=>{if(!confirm('Restore appearance, motion and favourites to defaults?'))return;s=A.defaults();s.enabled=false;s.motion=false;commit('Original appearance restored.')});
  act('export',()=>{const u=URL.createObjectURL(new Blob([JSON.stringify(s,null,2)],{type:'application/json'}));const a=document.createElement('a');a.href=u;a.download='afterdark-'+opts.brand.toLowerCase()+'-settings.json';a.click();setTimeout(()=>URL.revokeObjectURL(u),1000);status('Settings export created.')});
  act('import',()=>q('#import-file').click());q('#import-file').onchange=async e=>{const file=e.target.files[0];if(!file)return;try{if(file.size>100000)throw Error();const obj=JSON.parse(await file.text());if(!obj||obj.version!==1)throw Error();s=A.clean(obj);commit('Settings imported.')}catch{status('Invalid settings file. Choose an Afterdark version 1 JSON export.')}e.target.value=''};
  updateTop();render();return el;
};
