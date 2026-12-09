(() => { const S=window.SteamUIStore; const proto=Object.getOwnPropertyNames(Object.getPrototypeOf(S));
const ra=S.RunningApps; 
return {proto: proto.filter(n=>/Run|Focus|App|Resume|Navigate/i.test(n)), running: (ra||[]).map(a=>({appid:a.appid, name:a.display_name, type: a.app_type})), mainRunning: S.MainRunningAppID ?? S.MainRunningApp?.appid, apps: Object.keys(SteamClient.Apps).filter(k=>/Run|Focus|Terminate|Game/i.test(k)), ui: Object.keys(SteamClient.UI||{}), route: S.WindowStore.GamepadUIMainWindowInstance?.m_history?.location?.pathname}; })()
