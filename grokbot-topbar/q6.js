(() => { const D=window.DFL; const w=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow; const d=w.document;
const W=w.innerWidth; const out=[];
for (const e of d.querySelectorAll('*')){ const b=e.getBoundingClientRect(); if(b.y<60&&b.height>0&&b.height<70&&b.x>W*0.55&&b.width<W*0.5){ out.push({tag:e.tagName, cls:[...e.classList].map(c=>{try{return D.unminifyClass(c)||c}catch{return c}}).join(' '), raw:e.className&&e.className.baseVal===undefined?e.className:'', r:[b.x|0,b.y|0,b.width|0,b.height|0], t:e.children.length?'':(e.textContent||'').slice(0,15)}); } }
return {W, H:w.innerHeight, n:out.length, out:out.slice(0,80)}; })()
