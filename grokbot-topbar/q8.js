(() => { const D=window.DFL; const m=D.findClassModule(m=>m.Header&&m.Clock&&m.WirelessIcon&&m.HeaderItem);
const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
const h=d.getElementsByClassName(m.Header)[0]; const c=d.getElementsByClassName(m.Clock)[0];
const desc=(e,depth)=>{ if(!e||depth>4)return null; const b=e.getBoundingClientRect(); return {tag:e.tagName, cls:[...e.classList].map(c=>{const k=Object.keys(m).find(k=>m[k]===c);return k||c}).join(' '), r:[b.x|0,b.y|0,b.width|0,b.height|0], t:e.children.length?undefined:(e.textContent||'').slice(0,15), kids:[...e.children].map(x=>desc(x,depth+1))}; };
let chain=[]; let e=c; for(let i=0;i<6&&e;i++){chain.push([...e.classList].map(c=>{const k=Object.keys(m).find(k=>m[k]===c);return k||c}).join(' ')+' kids='+e.children.length); e=e.parentElement;}
return {hdr:!!h, clock:!!c, chain, clockParent: c&&desc(c.parentElement.parentElement,0)}; })()
