(() => { const w=SteamUIStore.WindowStore.GamepadUIMainWindowInstance; const ms=w.MenuStore;
return {wkeys:Object.keys(w).filter(k=>/menu|side|visible|focus/i.test(k)), ms: ms?Object.keys(ms):null, msproto: ms?Object.getOwnPropertyNames(Object.getPrototypeOf(ms)):null, open: ms?.m_eOpenSideMenu, focused: SteamUIStore.WindowStore.GetFocusedWindowInstance?.()?.m_strName ?? null}; })()
