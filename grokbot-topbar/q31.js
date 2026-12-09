(() => { let src; for (const chunk of window.webpackChunksteamui) { if (chunk[1]['84978']) src=chunk[1]['84978'].toString(); }
const head=src.slice(0,800); const out={head};
let i=src.indexOf('(dr,'); out.use=src.slice(Math.max(0,i-2500), i+800);
const j=src.indexOf('function ie('); out.ie = j>=0?src.slice(j,j+900):'(no fn ie)';
return out; })()
