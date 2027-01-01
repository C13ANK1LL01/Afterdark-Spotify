function afterdarkInit() {
  if (!document.body || document.getElementById('afterdark-host')) return;
  const KEY='afterdark.spotify.settings.v1', A=globalThis.AD;
  let s=A.defaults();try{s=A.clean(JSON.parse(localStorage.getItem(KEY))||s)}catch{}
  const st=document.createElement('style');st.id='afterdark-spotify-style';document.head.append(st);
  const host=document.createElement('div');host.id='afterdark-host';host.style.cssText='position:fixed;right:14px;bottom:110px;z-index:9999;';document.body.append(host);
  const shadow=host.attachShadow({mode:'open'}), css=document.createElement('style');
  css.textContent=globalThis.AD_STUDIO_CSS+`
    .ad-launch{display:flex;align-items:center;gap:7px;font:600 12px system-ui;color:#fff;background:#242735;border:1px solid #555b72;border-radius:22px;padding:6px 11px;cursor:pointer;box-shadow:0 4px 14px #0006}
    .ad-launch img{width:25px;height:25px;border-radius:6px}.ad-launch img[hidden]{display:none}
    .ad-overlay{position:fixed;inset:0;background:#080b12b8;display:flex;justify-content:center;align-items:center;padding:18px;}
    .ad-overlay[hidden]{display:none}.ad-dialog{width:min(970px,100%);max-height:94vh;overflow:auto;overscroll-behavior:contain;border:1px solid #4a5060;border-radius:18px;background:#191c24;box-shadow:0 20px 80px #0009;}
  `;shadow.append(css);
  const launch=document.createElement('button');launch.className='ad-launch';launch.title='Open Afterdark theme settings (Ctrl+Shift+D)';launch.innerHTML='<img alt="" hidden><span>Afterdark</span>';shadow.append(launch);
  const overlay=document.createElement('div');overlay.className='ad-overlay';overlay.hidden=true;const dialog=document.createElement('div');dialog.className='ad-dialog';dialog.setAttribute('role','dialog');dialog.setAttribute('aria-label','Afterdark theme studio');dialog.setAttribute('aria-modal','true');overlay.append(dialog);shadow.append(overlay);
  function apply(){
    const p=A.palette(s), keys={main:p.bg,sidebar:p.panel,player:p.panel,card:p.panel,'button':p.accent,'button-active':p.accent,'button-disabled':p.edge,'selected-row':p.edge,'tab-active':p.panel,'main-elevated':p.panel,'highlight':p.panel,'highlight-elevated':p.edge,text:A.fg(p.bg),subtext:A.fg(p.bg)};
    const vars=Object.entries(keys).map(([k,v])=>'--spice-'+k+':'+v+' !important;--spice-rgb-'+k+':'+A.rgb(v)+' !important;').join('');
    st.textContent=(s.enabled?`:root { ${vars} }
      .main-view-container,.main-view-container__scroll-node {background:var(--spice-main)!important}
      .Root__nav-bar,.Root__now-playing-bar,.main-yourLibraryX-entryPoints {background-color:var(--spice-sidebar)!important}
      .main-card-card,.main-contextMenu-menu {background-color:var(--spice-card)!important}
      .main-playButton-PlayButton {color:${A.fg(p.accent)}!important}
    `:'')+(s.motion?`.main-view-container .main-card-card,.main-view-container [role="row"],.main-view-container .main-playButton-PlayButton,.main-yourLibraryX-entryPoints button {transition-duration:0.01ms!important;animation-duration:0.01ms!important;scroll-behavior:auto!important}`:'');
    const img=launch.querySelector('img');img.hidden=s.icon==='default';if(!img.hidden)img.src=A.map.get(s.icon).icon;else img.removeAttribute('src');
  }
  function save(next){s=A.clean(next);localStorage.setItem(KEY,JSON.stringify(s));apply();}
  function close(){overlay.hidden=true;launch.focus();}
  function open(){dialog.replaceChildren();globalThis.ADStudio(dialog,s,save,{brand:'Spotify',close,iconNote:'Icon selection changes the Afterdark launcher. To change your Windows desktop shortcut, run Set-Shortcut-Icon.ps1 from the installation folder and enter the icon ID from icon-index.json.'});overlay.hidden=false;dialog.querySelector('button')?.focus()}
  launch.onclick=open;overlay.onclick=e=>{if(e.target===overlay)close()};
  document.addEventListener('keydown',e=>{if(e.ctrlKey&&e.shiftKey&&e.key.toLowerCase()==='d'){e.preventDefault();overlay.hidden?open():close()}else if(e.key==='Escape'&&!overlay.hidden){e.stopPropagation();close()}},true);
  apply();
}
if(document.body) afterdarkInit(); else document.addEventListener("DOMContentLoaded",afterdarkInit,{once:true});
