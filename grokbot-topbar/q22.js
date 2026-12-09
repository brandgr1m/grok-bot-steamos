(() => { const out=[]; for (const w of SteamUIStore.WindowStore.SteamUIWindows||[]) { try { const d=w.BrowserWindow.document; for (const e of d.querySelectorAll('.ModalPosition, [class*="ModalPosition"], [class*="DialogContent"]')) out.push((w.m_strName||'?')+': '+(e.textContent||'').slice(0,200)); } catch(e){} }
const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; for (const e of d.querySelectorAll('[class*="Modal"]')) out.push('main: '+(e.className+'').slice(0,40)+' '+(e.textContent||'').slice(0,160));
return out.slice(0,10); })()
