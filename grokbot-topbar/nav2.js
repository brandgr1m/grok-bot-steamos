(async()=>{ const S=SteamUIStore; S.SetRunningApp(4093080514); S.NavigateToRunningApp(); return (S.RunningApps||[]).map(a=>a.appid);})()
