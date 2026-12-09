(async () => { const S=SteamUIStore; const sleep=ms=>new Promise(r=>setTimeout(r,ms));
for (let i=0;i<20 && !S.RunningApps.some(a=>a.appid===4093080514);i++) await sleep(100);
S.SetRunningApp(4093080514); S.NavigateToRunningApp(); await sleep(300);
return {run:S.RunningApps.map(a=>a.appid), main:S.MainRunningAppID}; })()
