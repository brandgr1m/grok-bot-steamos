(() => { 
let req; window.webpackChunksteamui.push([[Math.random()],{},r=>{req=r}]);
if(!req) return 'noreq';
const ids=Object.keys(req.c||{}); const mods=[];
for (const id of ids){ let e; try{e=req.c[id].exports}catch{continue}; if(!e||typeof e!=='object')continue; let ks; try{ks=Object.keys(e)}catch{continue}; const hit=ks.filter(k=>/clock|battery|wifi|topbar|header/i.test(k)); if(hit.length) mods.push({id, n:ks.length, hit: hit.slice(0,20).map(k=>k+'='+(typeof e[k]==='string'?e[k]:typeof e[k]))}); }
return {n:ids.length, mods:mods.slice(0,40)}; })()
