(() => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
 const ex=DFL.findModule(m=>m&&typeof m==='object'&&m.hB&&m.Lq&&m._j&&m.YF);
 const fibers=[]; for(const h of d.querySelectorAll('#header')){ const fk=Object.keys(h).find(k=>k.startsWith('__reactFiber$')); let f=h[fk]; while(f&&f.elementType!==ex.hB) f=f.return; if(f) fibers.push(f); }
 return fibers.map(f=>{ const hooks=[]; let s=f.memoizedState; while(s&&hooks.length<40){ hooks.push((s.queue?('Q'+(typeof s.queue.dispatch)+':'+String(s.queue.lastRenderedReducer).slice(0,40)):'')+' '+String(typeof s.memoizedState==='object'&&s.memoizedState?Object.keys(s.memoizedState).slice(0,4):s.memoizedState).slice(0,40)); s=s.next;} return {tag:f.tag, qa:!!f.memoizedProps?.quickAccessHeader, hooks}; }); })()
