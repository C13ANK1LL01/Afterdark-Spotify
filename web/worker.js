const KEY='afterdark.spotify.full.settings.v4';
function path(s){const id=s?.icon;return /^\d{3}$/.test(id||'')&&Number(id)>=1&&Number(id)<=250?'icons/'+id+'.png':'icons/default.png'}
async function refresh(){try{const r=await chrome.storage.local.get(KEY);await chrome.action.setIcon({path:path(r[KEY])})}catch(e){console.warn('Afterdark icon:',e.message)}}
chrome.runtime.onInstalled.addListener(refresh);chrome.runtime.onStartup.addListener(refresh);
chrome.storage.onChanged.addListener((changes,area)=>{if(area==='local'&&changes[KEY])refresh()});
chrome.action.onClicked.addListener(()=>chrome.runtime.openOptionsPage());

