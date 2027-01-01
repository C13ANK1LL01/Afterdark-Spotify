(() => {
  'use strict';
  const EDITION="full", KEY="afterdark.spotify.full.settings.v4", TAB='afterdark.spotify.desktop.v4.edition', A=globalThis.AD;
  let selected;
  try {
    const requested=new URL(location.href).searchParams.get('afterdark4');
    if (requested==='full'||requested==='gaming') sessionStorage.setItem(TAB,requested);
    selected=sessionStorage.getItem(TAB);
  } catch { selected=new URL(location.href).searchParams.get('afterdark4'); }
  if(selected!==EDITION) return;
  let st, favicon, state=A.defaults(), host, launch, overlay, dialog;
  function openStudio(){
    if(!overlay.hidden)return;
    dialog.replaceChildren();
    ADStudio(dialog,state,save,{brand:'Spotify',close:closeStudio,resolveIcon:path=>chrome.runtime.getURL(path),iconNote:'Change the app tab and toolbar icon here. To change the Windows shortcut icon, use the Start menu “Change shortcut icon” action.'});
    overlay.hidden=false; dialog.querySelector('button')?.focus();
  }
  function closeStudio(){overlay.hidden=true;dialog.replaceChildren();launch.focus()}
  function save(next){state=A.clean(next);apply(state);return chrome.storage.local.set({[KEY]:state});}
  function mount(){
    if(host||!document.body)return;
    host=document.createElement('div');host.id='afterdark-app-studio-'+EDITION;
    host.style.cssText='position:fixed;right:16px;top:76px;z-index:2147483000;';
    const shadow=host.attachShadow({mode:'open'});
    const css=document.createElement('style');
    css.textContent=globalThis.AD_STUDIO_CSS+`
      .ad-launch{display:flex;align-items:center;gap:7px;font:600 12px system-ui;color:#fff;background:#242735;border:1px solid #555b72;border-radius:20px;padding:8px 13px;cursor:pointer;box-shadow:0 3px 10px #0005}
      .ad-overlay{position:fixed;inset:0;background:#080b12b8;display:flex;justify-content:center;align-items:center;padding:16px;box-sizing:border-box}
      .ad-overlay[hidden]{display:none}
      .ad-dialog{width:min(970px,100%);max-height:93vh;overflow:auto;overscroll-behavior:contain;border:1px solid #4a5060;border-radius:16px;background:#191c24;box-shadow:0 12px 50px #0009}
    `;shadow.append(css);
    launch=document.createElement('button');launch.className='ad-launch';launch.textContent='Afterdark themes';launch.title='Open theme and icon studio';launch.onclick=openStudio;shadow.append(launch);
    overlay=document.createElement('div');overlay.className='ad-overlay';overlay.hidden=true;
    dialog=document.createElement('div');dialog.className='ad-dialog';dialog.setAttribute('role','dialog');dialog.setAttribute('aria-label','Afterdark theme studio');dialog.setAttribute('aria-modal','true');
    overlay.append(dialog);shadow.append(overlay);overlay.addEventListener('click',e=>{if(e.target===overlay)closeStudio()});
    shadow.addEventListener('keydown',e=>{if(e.key==='Escape'&&!overlay.hidden){e.stopPropagation();closeStudio()}});
    document.body.append(host);
  }
  function apply(raw) {
    const s=state=A.clean(raw||A.defaults()), p=A.palette(s), fg=A.fg(p.bg), panelFg=A.fg(p.panel);
    if(!document.head)return;
    if(!st){st=document.createElement('style');st.id='afterdark-spotify-'+EDITION;document.head.append(st);}
    // Only decorative browse surfaces, never audio, playback controls, ads, login or DRM.
    st.textContent=(s.enabled?`
      :root { --ad-bg:${p.bg}; --ad-panel:${p.panel}; --ad-accent:${p.accent}; --ad-edge:${p.edge}; }
      .Root__main-view,.main-view-container,.main-view-container__scroll-node,[data-testid="main-view"] {background-color:${p.bg}!important;color:${fg}!important}
      .Root__nav-bar,.Root__left-sidebar,.main-yourLibraryX-entryPoints,[data-testid="your-library"] {background-color:${p.panel}!important;color:${panelFg}!important}
      .main-card-card,[data-testid="card-container"] {background-color:${p.panel}!important;color:${panelFg}!important}
      .main-view-container a:focus-visible,[data-testid="your-library"] a:focus-visible {outline:2px solid ${p.accent}!important;outline-offset:2px}
      .main-view-container [data-testid="card-container"] {border-radius:10px}
      .main-card-card:hover,[data-testid="card-container"]:hover {outline:1px solid ${p.accent};outline-offset:-1px}
    `:'')+(s.motion?`
      .main-card-card,[data-testid="card-container"],.main-view-container [role="row"] {transition-duration:.01ms!important;animation-duration:.01ms!important;scroll-behavior:auto!important}
    `:'');
    if(s.icon==='default'){favicon?.remove();favicon=undefined}
    else{
      if(!favicon){favicon=document.createElement('link');favicon.rel='icon';favicon.type='image/png';favicon.id='afterdark-spotify-icon-'+EDITION;}
      favicon.href=chrome.runtime.getURL(A.map.get(s.icon).icon);document.head.append(favicon);
    }
  }
  const init=()=>{mount();chrome.storage.local.get(KEY).then(r=>apply(r[KEY])).catch(console.warn);};
  // No background animation or timer. The UI exists only when the studio is opened.
  if(document.readyState!=='loading')init();else document.addEventListener('DOMContentLoaded',init,{once:true});
  chrome.storage.onChanged.addListener((changes,area)=>{if(area==='local'&&changes[KEY])apply(changes[KEY].newValue)});
})();
