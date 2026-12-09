(async () => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const f=d.getElementById('grokbot-topbar-icon').firstChild; const seen=new Set();
for(let i=0;i<700;i++){ seen.add(f.style.maskPosition); await new Promise(r=>setTimeout(r,20)); } return [...seen]; })()
