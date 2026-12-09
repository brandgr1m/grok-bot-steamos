(() => { const D=window.DFL; const m=D.findClassModule(m=>m.Header&&m.Clock&&m.WirelessIcon&&m.HeaderItem);
const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const el=d.getElementById('grokbot-topbar-icon');
const name=e=>e.tagName+'.'+[...e.classList].map(c=>Object.keys(m).find(k=>m[k]===c)||c.slice(0,10)).join('.');
const r=e=>{const b=e.getBoundingClientRect();return [b.x|0,b.y|0,b.width|0,b.height|0]};
const row=el.parentElement;
return {row:name(row), rowR:r(row), sibs:[...row.children].map(c=>name(c)+' '+JSON.stringify(r(c))+' '+(c.textContent||'').slice(0,12)), el:r(el), face: el.firstChild.style.cssText.slice(0,200).replace(/data:[^)]*/,'data..'), op: el.style.opacity, route: location.pathname}; })()
