(async () => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const btns=(t)=>[...d.querySelectorAll('.ModalOverlayContent button, .ModalOverlayContent [role=button], .ModalOverlayContent .DialogButton')].filter(b=>b.textContent.trim()===t);
const log=[]; let ok=btns('Overwrite'); log.push('overwrite btns '+ok.length);
if (ok.length) { ok[ok.length-1].click(); log.push('clicked overwrite'); }
await sleep(4000);
let cancel=btns('Cancel'); log.push('cancel btns '+cancel.length); for (const c of cancel) { c.click(); await sleep(300); }
await sleep(3000);
log.push('left modals '+d.querySelectorAll('.ModalOverlayContent.active').length);
log.push(DeckyPluginLoader.plugins.filter(p=>p.name==='Grok Bot Top Bar').map(p=>p.version).join(','));
return log; })()
