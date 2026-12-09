(async()=>{ const A=SteamClient.Apps;
 const id = await A.AddShortcut('Brave','/home/deck/.local/share/grok-bot/brave-game.sh','/home/deck','');
 try{ await A.SetShortcutName(id,'Brave'); }catch(e){}
 return {id};})()
