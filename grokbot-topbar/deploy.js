(async () => { const sleep=ms=>new Promise(r=>setTimeout(r,ms)); const L=DeckyPluginLoader; const log=[];
 const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
 DeckyBackend.call('utilities/install_plugin','http://127.0.0.1:18765/grokbot-topbar.zip','Grok Bot Top Bar','0.3.2','64fec84a2bdcd0831397f5972ea8f5dd6ca1fbd11254332f9f7f92cdf5d08813',4).catch(e=>log.push('err '+e));
 let clicked=false;
 for (let i=0;i<60;i++){ await sleep(500);
   const p=L.plugins.find(p=>p.name==='Grok Bot Top Bar'); if(p&&p.version==='0.3.2'){log.push('loaded '+p.version);break;}
   if(!clicked){ const mod=[...d.querySelectorAll('.ModalOverlayContent.active')].find(e=>e.textContent.includes('Grok Bot Top Bar'));
     if(mod){ const b=[...mod.querySelectorAll('button,.DialogButton')].find(b=>/^(Overwrite|Install|Update|Reinstall)$/.test(b.textContent.trim())); if(b){b.click();clicked=true;log.push('confirmed '+b.textContent.trim());} } } }
 log.push('modals left '+[...d.querySelectorAll('.ModalOverlayContent.active')].filter(e=>e.textContent.includes('Grok Bot Top Bar')).length);
 return log; })()
