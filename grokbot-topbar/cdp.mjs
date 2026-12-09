// usage: node cdp.mjs "<target title substring>" <jsfile|->  ; evaluates expression, prints result
import fs from 'fs';
const [title, file] = process.argv.slice(2);
const expr = fs.readFileSync(file === '-' ? 0 : file, 'utf8');
const list = await (await fetch('http://127.0.0.1:8080/json')).json();
const t = list.find(x => x.title === title) || list.find(x => x.title.includes(title));
if (!t) { console.log('no target', list.map(x=>x.title)); process.exit(1); }
const ws = new WebSocket(t.webSocketDebuggerUrl);
let id = 0; const pend = {};
const send = (method, params={}) => new Promise(r => { const i=++id; pend[i]=r; ws.send(JSON.stringify({id:i,method,params})); });
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) pend[m.id](m); };
ws.onopen = async () => {
  if (process.env.SHOT) {
    const r = await send('Page.captureScreenshot', {format:'png'});
    fs.writeFileSync(process.env.SHOT, Buffer.from(r.result.data,'base64')); console.log('shot ok');
  } else {
    const r = await send('Runtime.evaluate', {expression: expr, awaitPromise: true, returnByValue: true});
    console.log(JSON.stringify(r.result?.result?.value ?? r.result, null, 1));
  }
  ws.close(); process.exit(0);
};
setTimeout(()=>{console.log('timeout');process.exit(2)}, +(process.env.TO||15000));
