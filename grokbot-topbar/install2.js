(async () => { const L=window.DeckyPluginLoader;
 await DeckyBackend.call('utilities/install_plugin', 'http://127.0.0.1:18765/grokbot-topbar.zip', 'Grok Bot Top Bar', '0.2.0', '9fb12e9c148b45c406c0d8de79342749b812460cd316d3b1319d2916419d31b0', 4);
 for (let i=0;i<40;i++){ const p=L.plugins.find(p=>p.name==='Grok Bot Top Bar'); if(p&&p.version==='0.2.0') break; await new Promise(r=>setTimeout(r,500)); }
 return L.plugins.filter(p=>p.name==='Grok Bot Top Bar').map(p=>p.name+' '+p.version); })()
