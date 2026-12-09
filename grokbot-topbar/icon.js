(async()=>{ const A=SteamClient.Apps; const r=[];
 try{ r.push(await A.SetShortcutIcon(3526269511,'/home/deck/.local/share/grok-bot/brave-icon.png')); }catch(e){r.push('err '+e)}
 return r;})()
