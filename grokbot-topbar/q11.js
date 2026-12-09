(() => { const S=window.SteamUIStore; const p=Object.getPrototypeOf(S); const g=n=>{const d=Object.getOwnPropertyDescriptor(p,n); return String(d.value||d.get).slice(0,900)};
return {nav:g('NavigateToRunningApp'), set:g('SetRunningApp'), win:g('GetWindowForRunningAppNavigation'), main:g('MainRunningApp')}; })()
