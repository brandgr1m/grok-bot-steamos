(() => { const m=DFL.findClassModule(m=>m.Header&&m.Clock&&m.WirelessIcon&&m.HeaderItem);
const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
const clock=d.getElementsByClassName(m.Clock)[0]; if(!clock) return 'noclock';
const fk=Object.keys(clock).find(k=>k.startsWith('__reactFiber')); let f=clock[fk]; const out=[];
for(let i=0;i<14&&f;i++){ const t=f.type; const name=typeof t==='string'?t:(t?.displayName||t?.name||(t?.render&&('fwd:'+(t.render.name||'')))||(t?.type&&('memo:'+(t.type.name||t.type.displayName||'')))||typeof t);
 const ch=f.memoizedProps?.children; out.push(i+' '+name+' key='+f.key+' kids='+(Array.isArray(ch)?ch.length:typeof ch)+' cls='+(f.memoizedProps?.className||'').slice(0,40)); f=f.return; }
return out; })()
