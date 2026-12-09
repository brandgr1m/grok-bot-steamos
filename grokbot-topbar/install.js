(async () => {
  const L = window.DeckyPluginLoader;
  const orig = Object.getPrototypeOf(L).addPluginInstallPrompt;
  let seen = null;
  L.addPluginInstallPrompt = function (artifact, version, request_id, hash, install_type) {
    if (artifact === "Grok Bot Top Bar") { seen = {artifact, version, install_type}; return DeckyBackend.call('utilities/confirm_plugin_install', request_id); }
    return orig.apply(this, arguments);
  };
  try {
    await DeckyBackend.call('utilities/install_plugin', 'http://127.0.0.1:18765/grokbot-topbar.zip', 'Grok Bot Top Bar', '0.1.0', '2796d41f23d6901175a6f20ba65174eb93fac42ec3270c7e70771348b6b78bb8', 0);
    for (let i = 0; i < 40 && !L.plugins.some(p => p.name === 'Grok Bot Top Bar'); i++) await new Promise(r => setTimeout(r, 500));
  } finally { delete L.addPluginInstallPrompt; }
  return { seen, loaded: L.plugins.map(p => p.name), restored: L.addPluginInstallPrompt === orig };
})()
