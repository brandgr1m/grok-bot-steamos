(() => { const D=window.DFL; const ks=Object.keys(D);
const mods=[]; D.findAllModules ? 0:0;
const all = D.findAllModules ? D.findAllModules(m=>{ if(!m||typeof m!=='object')return false; try{return Object.keys(m).some(k=>/clock|battery|topbar|header/i.test(k)&&typeof m[k]==='string')}catch{return false}}) : [];
return {ks: ks.filter(k=>/find|class|module|patch|after/i.test(k)), mods: all.slice(0,30).map(m=>Object.keys(m).filter(k=>/clock|battery|wifi|topbar|header|status|right|icon/i.test(k)).slice(0,25).map(k=>k+'='+m[k]))}; })()
