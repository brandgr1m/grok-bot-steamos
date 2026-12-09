(async () => { const c=(m)=>DeckyBackend.call('loader/call_plugin_method','Grok Bot Top Bar',m);
const s0=await c('status'); const r=await c('show'); await new Promise(r=>setTimeout(r,2500));
const s1=await c('status'); return {s0:{running:s0.running,shown:s0.shown,agent:s0.agent}, show:r, s1:{shown:s1.shown}, side: SteamUIStore.WindowStore.GamepadUIMainWindowInstance.MenuStore.m_eOpenSideMenu}; })()
