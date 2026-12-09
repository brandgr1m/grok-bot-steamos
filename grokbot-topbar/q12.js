(() => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
const modals=[...d.querySelectorAll('[class*="Modal"], .ModalPosition, [role=dialog]')].filter(e=>e.offsetParent!==null||e.getClientRects().length).map(e=>(e.className+'').slice(0,60)+' :: '+(e.textContent||'').slice(0,120));
return {modals: modals.slice(0,10), icon: !!d.getElementById('grokbot-topbar-icon')}; })()
