(() => { const I=SteamClient.Input; const o={input:Object.keys(I).filter(k=>/Config|Keyboard|Mouse|Desktop|Guide|Overlay|Focus|Game|App/i.test(k))};
o.kbd = Object.keys(window).filter(k=>/keyboard/i.test(k));
o.stores = Object.keys(SteamUIStore).filter(k=>/keyboard|virtual/i.test(k));
try { const vk = SteamUIStore.WindowStore.GamepadUIMainWindowInstance.VirtualKeyboardManager; o.vkm = vk?Object.getOwnPropertyNames(Object.getPrototypeOf(vk)):null; } catch(e){o.e=String(e)}
o.overlay = Object.keys(SteamClient.Overlay||{}); o.apps=Object.keys(SteamClient.Apps).filter(k=>/Overlay|Input|Controller|Focus/i.test(k));
return o; })()
