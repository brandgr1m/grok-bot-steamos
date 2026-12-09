(() => { const w = SteamUIStore.WindowStore.GamepadUIMainWindowInstance; const d = w.BrowserWindow.document;
const res=[]; const walker=d.createTreeWalker(d.body, NodeFilter.SHOW_TEXT);
let n; while((n=walker.nextNode())){ if(/^\s*\d{1,2}:\d{2}\s*(AM|PM)?\s*$/i.test(n.textContent)){ let e=n.parentElement; const chain=[]; for(let i=0;i<8&&e;i++){chain.push(e.tagName+'.'+e.className+' kids='+e.children.length); e=e.parentElement;} res.push({t:n.textContent,chain}); } }
return {path: w.BrowserWindow.location.href, res}; })()
