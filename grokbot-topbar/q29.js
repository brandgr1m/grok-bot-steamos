(() => { const m=DFL.findClassModule(m=>m.Header&&m.Clock&&m.WirelessIcon&&m.HeaderItem); const out=[];
for (const mod of DFL.findAllModules(x=>true)) { if(!mod||typeof mod!=='object') continue; let ks; try{ks=Object.keys(mod)}catch{continue}
 for (const k of ks) { let v; try{v=mod[k]}catch{continue} const fn = typeof v==='function'?v:(v&&typeof v==='object'&&(v.type||v.render))?(v.type?.render||v.type||v.render):null; if(typeof fn!=='function') continue; let s; try{s=fn.toString()}catch{continue}
  if (s.includes('.Clock') && s.includes('HeaderItem')) out.push({k, len:s.length, kind: typeof v, snip:s.slice(0,1500)}); } }
return out.slice(0,5); })()
