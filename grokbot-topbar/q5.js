(() => { const D=window.DFL; const m=D.findClassModule(m=>m.TopBar&&m.StatusIcon);
const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
const tb=[...d.getElementsByClassName(m.TopBar)];
const desc=(e,depth)=>{ if(!e||depth>5)return null; const cls=[...e.classList].map(c=>D.unminifyClass?.(c)||c).join(' '); return {tag:e.tagName, cls, txt:e.children.length?undefined:(e.textContent||'').slice(0,20), r:(()=>{const b=e.getBoundingClientRect();return [b.x|0,b.y|0,b.width|0,b.height|0]})(), kids:[...e.children].map(c=>desc(c,depth+1))}; };
return {keys:Object.keys(m), tbcount:tb.length, tree: tb.map(e=>desc(e,0))}; })()
