(async()=>{ const S=SteamUIStore; const ID=3526269511; const o={};
 o.running=(S.RunningApps||[]).map(a=>a.appid); o.main=S.MainRunningAppID;
 S.SetRunningApp(ID); S.NavigateToRunningApp(); return o;})()
