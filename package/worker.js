const KEY='afterdark.spotify.full.settings.v2';
function path(s){const id=s?.icon;return /^\d{3}$/.test(id||'')&&Number(id)>=1&&Number(id)<=250?'icons/'+id+'.png':'icons/default.png'}
async function refresh(){try{const r=await chrome.storage.local.get(KEY);await chrome.action.setIcon({path:path(r[KEY])})}catch(e){console.warn('Afterdark icon:',e.message)}}
chrome.runtime.onInstalled.addListener(refresh);chrome.runtime.onStartup.addListener(refresh);
chrome.storage.onChanged.addListener((changes,area)=>{if(area==='local'&&changes[KEY])refresh()});
chrome.action.onClicked.addListener(()=>chrome.runtime.openOptionsPage());

// Detect a locally installed file update at Chrome startup, without networking.
chrome.runtime.onStartup.addListener(async () => {
  try {
    const next=(await (await fetch(chrome.runtime.getURL('release-version.txt'),{cache:'no-store'})).text()).trim();
    const current=chrome.runtime.getManifest().version;
    if(!/^\d+\.\d+\.\d+$/.test(next)||next===current)return;
    const key='afterdark.localReloadVersion';
    if((await chrome.storage.local.get(key))[key]===next)return;
    const newer=next.split('.').map(Number), old=current.split('.').map(Number);
    const first=newer.findIndex((n,i)=>n!==old[i]);
    if(first<0||newer[first]<old[first])return;
    await chrome.storage.local.set({[key]:next});
    chrome.runtime.reload();
  }catch(e){console.warn('Afterdark local update:',e.message);}
});
