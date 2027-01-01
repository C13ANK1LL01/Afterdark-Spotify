(() => {
  const open=document.getElementById('open-spotify');
  const studio=document.getElementById('open-studio');
  const status=document.getElementById('status');
  open.addEventListener('click', async () => {
    open.disabled=true; status.textContent='';
    try {
      const [tab]=await chrome.tabs.query({active:true,currentWindow:true});
      if(!tab || !Number.isInteger(tab.windowId) || tab.windowId<0) throw new Error('No active Chrome window. Open the extension from a regular Chrome tab.');
      // Explicit existing window ID; never call windows.create or force another Chrome profile.
      const params={url:'https://open.spotify.com/?afterdark4=full',windowId:tab.windowId,active:true};
      if(Number.isInteger(tab.index)&&tab.index>=0)params.index=tab.index+1;
      await chrome.tabs.create(params);
      window.close();
    } catch(e){status.textContent=e.message||'Could not open Spotify in this window.';open.disabled=false}
  });
  studio.addEventListener('click',async()=>{
    try{await chrome.runtime.openOptionsPage();window.close()}
    catch(e){status.textContent=e.message||'Could not open the theme studio.'}
  });
})();
