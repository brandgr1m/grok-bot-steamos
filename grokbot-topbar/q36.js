(async () => { const R=window.SP_REACT, RD=DFL.findModule(m=>m&&typeof m==="object"&&typeof m.createRoot==="function"); const ex=DFL.findModule(m=>m&&typeof m==='object'&&m.hB&&m.Lq&&m._j&&m.YF);
 const d=SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document; const div=d.createElement('div'); div.style.cssText='position:fixed;left:-9999px;top:0;';
 d.body.appendChild(div); let out={rd:Object.keys(RD||{}).slice(0,12)};
 try { const root=RD.createRoot?RD.createRoot(div):null; if(root){root.render(R.createElement(ex.hB,{quickAccessHeader:true,visible:true})); } else RD.render(R.createElement(ex.hB,{quickAccessHeader:true,visible:true}),div);
  await new Promise(r=>setTimeout(r,800));
  const it=div.querySelector('[data-grokbot-item]'); out.item=!!it; out.html=it?it.outerHTML.slice(0,400):div.innerHTML.slice(0,300);
  out.order=[...div.querySelectorAll('[role=link],[data-grokbot-item]')].map(e=>(e.getAttribute('data-grokbot-item')!=null?'GROK':'')+(e.className||'').slice(0,40));
  if(root) root.unmount(); else RD.unmountComponentAtNode(div);
 } catch(e){ out.err=String(e).slice(0,300); }
 div.remove(); return out; })()
