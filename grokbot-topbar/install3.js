(async () => { const L=window.DeckyPluginLoader;
 await DeckyBackend.call('utilities/install_plugin', 'http://127.0.0.1:18765/grokbot-topbar.zip', 'Grok Bot Top Bar', '0.2.1', '1083f5cc2e29bff12bf1573438b5e2b2cbd5d50f7f5b588e2f56b6480c87204b', 4);
 for (let i=0;i<40;i++){ const p=L.plugins.find(p=>p.name==='Grok Bot Top Bar'); if(p&&p.version==='0.2.1') break; await new Promise(r=>setTimeout(r,500)); }
 return L.plugins.filter(p=>p.name==='Grok Bot Top Bar').map(p=>p.name+' '+p.version); })()
