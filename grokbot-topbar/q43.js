(() => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const h=d.getElementById('header');
 const ex=DFL.findModule(m=>m&&typeof m==='object'&&m.hB&&m.Lq&&m._j&&m.YF);
 const fk=Object.keys(h).find(k=>k.startsWith('__reactFiber$')); let f=h[fk]; const out=[];
 for(let i=0;i<12&&f;i++,f=f.return){ const t=f.type; let s=''; if(typeof t==='function'){ s=String(t).slice(0,80);} else if(t&&typeof t==='object'){ s='obj '+(t.$$typeof?.toString())+' '+String(t.type||t.render||'').slice(0,60);} else s=String(t);
   out.push(i+': '+s.replace(/\s+/g,' ')+(t===ex.hB.type?'  <== hB.type':'')+(t===ex.hB?' <== hB memo':'')+(f.elementType===ex.hB?' <== elementType hB':'')); }
 return {out, dom:d.querySelectorAll('#grokbot-topbar-icon').length, hbIsPatched:String(ex.hB.type).includes('insertItem')}; })()
