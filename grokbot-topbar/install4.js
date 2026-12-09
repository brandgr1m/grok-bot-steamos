(async () => { const L=window.DeckyPluginLoader;
 await DeckyBackend.call('utilities/install_plugin', 'http://127.0.0.1:18765/grokbot-topbar.zip', 'Grok Bot Top Bar', '0.2.2', 'dc60218004eafc783d8847f20078e1f45a04517e65b8ae586086b3b60920c12c', 4);
 for (let i=0;i<40;i++){ const p=L.plugins.find(p=>p.name==='Grok Bot Top Bar'); if(p&&p.version==='0.2.2') break; await new Promise(r=>setTimeout(r,500)); }
 return L.plugins.filter(p=>p.name==='Grok Bot Top Bar').map(p=>p.name+' '+p.version); })()
