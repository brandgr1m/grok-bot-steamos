#!/bin/bash
# Build zip from plugin/, install through Decky (auto-confirms ITS OWN overwrite prompt once).
set -e
cd /home/deck/grokbot-topbar
VER=$(python3 -c "import json;print(json.load(open('plugin/package.json'))['version'])")
rm -rf pkg && mkdir -p pkg/grokbot-topbar/dist && cp plugin/plugin.json plugin/package.json plugin/main.py pkg/grokbot-topbar/ && cp plugin/dist/index.js pkg/grokbot-topbar/dist/ && cp -r plugin/src pkg/grokbot-topbar/src-ref
(cd pkg && python3 -c "
import zipfile,os
z=zipfile.ZipFile('../grokbot-topbar.zip','w',zipfile.ZIP_DEFLATED)
for r,ds,fs in os.walk('grokbot-topbar'):
  for f in fs: z.write(os.path.join(r,f))
z.close()")
SHA=$(sha256sum grokbot-topbar.zip | cut -d' ' -f1)
python3 -m http.server 18765 --bind 127.0.0.1 >http.log 2>&1 & HP=$!
sleep 1
cat > deploy.js <<JS
(async () => { const sleep=ms=>new Promise(r=>setTimeout(r,ms)); const L=DeckyPluginLoader; const log=[];
 const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
 DeckyBackend.call('utilities/install_plugin','http://127.0.0.1:18765/grokbot-topbar.zip','Grok Bot Top Bar','$VER','$SHA',4).catch(e=>log.push('err '+e));
 let clicked=false;
 for (let i=0;i<60;i++){ await sleep(500);
   const p=L.plugins.find(p=>p.name==='Grok Bot Top Bar'); if(p&&p.version==='$VER'){log.push('loaded '+p.version);break;}
   if(!clicked){ const mod=[...d.querySelectorAll('.ModalOverlayContent.active')].find(e=>e.textContent.includes('Grok Bot Top Bar'));
     if(mod){ const b=[...mod.querySelectorAll('button,.DialogButton')].find(b=>/^(Overwrite|Install|Update|Reinstall)$/.test(b.textContent.trim())); if(b){b.click();clicked=true;log.push('confirmed '+b.textContent.trim());} } } }
 log.push('modals left '+[...d.querySelectorAll('.ModalOverlayContent.active')].filter(e=>e.textContent.includes('Grok Bot Top Bar')).length);
 return log; })()
JS
TO=40000 node cdp.mjs SharedJSContext deploy.js
kill $HP
