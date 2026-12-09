(() => { const L=window.DeckyPluginLoader; const p=Object.getPrototypeOf(L);
const names=Object.getOwnPropertyNames(p);
const pick=n=>{try{return String(p[n]).slice(0,700)}catch{return ''}};
return {names, backend: typeof window.DeckyBackend, bk: window.DeckyBackend?Object.getOwnPropertyNames(Object.getPrototypeOf(window.DeckyBackend)):null, add: pick('addPluginInstallPrompt'), imp: pick('importPlugin'), plugins: L.plugins?.map(x=>x.name)}; })()
