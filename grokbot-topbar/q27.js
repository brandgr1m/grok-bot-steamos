(async () => { const S=SteamUIStore; const sleep=ms=>new Promise(r=>setTimeout(r,ms)); await sleep(500);
const r1={run:S.RunningApps.map(a=>a.appid), main:S.MainRunningAppID};
if (S.MainRunningAppID) { S.SetRunningApp(S.MainRunningAppID); S.NavigateToRunningApp(); }
await sleep(500); return {r1, main:S.MainRunningAppID}; })()
