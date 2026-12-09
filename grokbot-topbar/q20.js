(async () => { const c=(m)=>DeckyBackend.call('loader/call_plugin_method','Grok Bot Top Bar',m); const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const ms=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.MenuStore;
const r=await c('show'); await sleep(6000); const s1=await c('status');
ms.OpenMainMenu(); await sleep(1500); const s2=await c('status'); const side=ms.m_eOpenSideMenu;
ms.CloseSideMenus(); await sleep(300);
return {show:r, shownBefore:s1.shown, side, shownAfterMenu:s2.shown, running: SteamUIStore.RunningApps.map(a=>a.display_name)}; })()
