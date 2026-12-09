(() => { const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const h=d.getElementById('header');
 if(!h) return 'noheader';
 const fk=e=>Object.keys(e).find(k=>k.startsWith('__reactFiber$'));
 const rows=[...h.querySelectorAll('*')].filter(e=>e.parentElement===h||e.parentElement?.parentElement===h).map(e=>((e.getAttribute('data-grokbot-item')!=null)?'GROK ':'')+e.tagName+'.'+(e.className||'').toString().slice(0,70)+' tab='+e.getAttribute('tabindex'));
 const g=d.querySelector('[data-grokbot-item]');
 let path=[]; if(g){ let f=g[fk(g)]; for(let i=0;i<14&&f;i++,f=f.return){ path.push((typeof f.type==='string'?f.type:(f.type?.displayName||f.type?.name||typeof f.type))+(f.memoizedProps?.['flow-children']?' flow='+f.memoizedProps['flow-children']:'')); } }
 return {rows, grokOuter:g&&g.outerHTML.slice(0,300), path, ingroup: g&&h.contains(g)}; })()
