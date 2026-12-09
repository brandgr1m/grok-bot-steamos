(() => { const D=window.DFL;
const all=D.findAllModules(m=>{ if(!m||typeof m!=='object')return false; try{const ks=Object.keys(m); return ks.length<400 && ks.some(k=>/^(Clock|Battery|BatteryIcon|ClockContainer|StatusIcons|Wifi|HeaderRight|DesktopBar|GamepadHeader)/.test(k))}catch{return false}});
return all.map(m=>Object.keys(m).filter(k=>!/Break|duration/.test(k)).map(k=>k+'='+m[k]).join(' | ').slice(0,1500)); })()
