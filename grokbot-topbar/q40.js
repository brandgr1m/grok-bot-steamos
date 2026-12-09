(() => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
 const items=[...d.querySelectorAll('[data-grokbot-item]')];
 return {route:location.pathname, side:SteamUIStore.WindowStore.GamepadUIMainWindowInstance.MenuStore.m_eOpenSideMenu, items: items.map(e=>({cls:e.className, tab:e.getAttribute('tabindex'), inQam:!!e.closest('#QuickAccess-Menu'), prev:(e.previousElementSibling?.className||'').slice(0,60), kids:e.innerHTML.length, w:e.getBoundingClientRect().width})), dom: d.querySelectorAll('#grokbot-topbar-icon').length}; })()
