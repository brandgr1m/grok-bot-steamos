(async () => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
 const ex=DFL.findModule(m=>m&&typeof m==='object'&&m.hB&&m.Lq&&m._j&&m.YF);
 const h=d.getElementById('header'); const fk=Object.keys(h).find(k=>k.startsWith('__reactFiber$')); let f=h[fk]; while(f&&f.elementType!==ex.hB) f=f.return;
 f.type=ex.hB.type; if(f.alternate) f.alternate.type=ex.hB.type;
 const q=f.memoizedState.queue; q.dispatch(x=>x+1);
 await new Promise(r=>setTimeout(r,500));
 const g=d.querySelector('[data-grokbot-item]');
 return {item:!!g, html:g&&g.outerHTML.slice(0,250), prev:g&&g.previousElementSibling?.className, dom:d.querySelectorAll('#grokbot-topbar-icon').length}; })()
