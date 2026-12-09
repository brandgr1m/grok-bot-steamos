import { definePlugin, callable } from "@decky/api";
import { findClassModule, findModule, Focusable, PanelSection, PanelSectionRow, ButtonItem, ToggleField, staticClasses } from "@decky/ui";
import { createElement, useEffect, useRef, useState } from "react";
import { FACES, BRAND } from "./assets";

// The shortcut id depends on this machine's launcher path. The backend reports it.
// game_id stays a string: the 64-bit value does not fit in a JavaScript number.
let shortcutAppId = 0;
let shortcutGameId = "";
const ICON_ID = "grokbot-topbar-icon";
const PREF_KEY = "grokbot-topbar-enabled";

type Status = {
  running: boolean; shown?: boolean;
  agent: { name: string; shape: string; color: string } | null;
  unread: number; active_ago: number | null;
  shortcut_appid?: number; game_id?: string;
};
const getStatus = callable<[], Status>("status");
const showGrok = callable<[mode: string], { ok: boolean; how: string; shortcut_appid?: number; game_id?: string }>("show");
const hideGrok = callable<[], boolean>("hide");

// Grok Bot's own avatar palette (Foe() in Grok Bot main-app). Black is lightened so it shows on Steam's dark bar.
const PALETTE: Record<string, string> = {
  black: "#e9e9ef", brown: "#936439", red: "#FF263C", orange: "#FF6700", yellow: "#FF9800", lemon: "#FFD400",
  green: "#00C972", cyan: "#00BCA6", blue: "#1084FE", violet: "#9159FE", magenta: "#FF309B", gray: "#777777",
};

// ---- Grok Bot tray face animation, same frame order and timings as its menubar tray ----
// 29 frames: 0 rest | 1-4 blink close (4 = closed) | 5-7 blink open | 8-14 glance left | 15-21 right | 22-28 up
const FRAMES = 29;
const rnd = (a: number, b: number) => Math.round(a + (b - a) * Math.random());
type Step = { f: number; ms: number };
function blink(): Step[] {
  return [1, 2, 3, 4].map((f) => ({ f, ms: f === 4 ? 35 : 18 })).concat([5, 6, 7].map((f) => ({ f, ms: 75 })), [{ f: 0, ms: 50 }]);
}
function nextSequence(): Step[] {
  if (Math.random() < 0.5) {
    const s: Step[] = [{ f: 0, ms: rnd(2800, 5500) }, ...blink()];
    if (Math.random() < 0.14) s.push(...blink());
    return s;
  }
  const base = [8, 15, 22][Math.floor(Math.random() * 3)];
  return [
    { f: 0, ms: rnd(1800, 3200) },
    ...[0, 1, 2].map((i) => ({ f: base + i, ms: 45 })),
    { f: base + 3, ms: rnd(500, 900) },
    ...[4, 5, 6].map((i) => ({ f: base + i, ms: 45 })),
    { f: 0, ms: 50 },
  ];
}

// ---- state ----
let status: Status = { running: false, agent: null, unread: 0, active_ago: null };

function noteStatus(next: Status) {
  status = next;
  if (typeof next.shortcut_appid === "number" && next.shortcut_appid > 0) shortcutAppId = next.shortcut_appid;
  if (next.game_id) shortcutGameId = next.game_id;
}
let animTimer: number | undefined;
let queue: Step[] = [];
let el: HTMLDivElement | null = null;
let face: HTMLDivElement | null = null;
let badge: HTMLDivElement | null = null;
let headerMod: any = null;
const mirrors = new Set<HTMLDivElement>(); // copies of the icon (Quick Access header), kept in sync with el
let warned = false;

const enabled = () => localStorage.getItem(PREF_KEY) !== "0";
// Grok Bot now runs outside Steam, so the backend's process check is the source of truth.
// (Steam's running-apps list still counts, for the fallback Steam launch.)
const isRunning = () => {
  if (status.running) return true;
  try {
    const ra = (window as any).SteamUIStore?.RunningApps;
    if (Array.isArray(ra) && shortcutAppId) return ra.some((a: any) => a?.appid === shortcutAppId);
  } catch { /* ignore */ }
  return false;
};
let shown = false; // we gave Grok Bot gamescope focus and haven't handed it back yet

function mainDoc(): Document | null {
  try {
    return (window as any).SteamUIStore?.WindowStore?.GamepadUIMainWindowInstance?.BrowserWindow?.document ?? null;
  } catch {
    return null;
  }
}

function getHeaderMod() {
  if (!headerMod) {
    try {
      headerMod = findClassModule((m: any) => m.Header && m.Clock && m.WirelessIcon && m.HeaderItem) ?? null;
    } catch {
      headerMod = null;
    }
  }
  return headerMod;
}

let lastTap = 0;
let pendingShow = false;
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const steamListsGrok = () => {
  if (!shortcutAppId) return false;
  try { return ((window as any).SteamUIStore?.RunningApps ?? []).some((a: any) => a?.appid === shortcutAppId); } catch { return false; }
};

async function onTap(ev?: Event) {
  ev?.stopPropagation?.();
  ev?.preventDefault?.();
  if (Date.now() - lastTap < 1000) return; // touch fires both click and Focusable activate
  lastTap = Date.now();
  pendingShow = true;
  try {
    if (!shortcutAppId) {
      try { noteStatus(await getStatus()); } catch { /* show() still tags the window */ }
    }
    // backend: unhide/start it and tag its window with the shortcut id, so Steam treats it as the running
    // app (that's what gives it Steam Input: Steam+X keyboard, trackpad mouse).
    const r = await showGrok("steam");
    if (typeof r?.shortcut_appid === "number" && r.shortcut_appid > 0) shortcutAppId = r.shortcut_appid;
    if (r?.game_id) shortcutGameId = r.game_id;
    if (r?.ok) {
      const S = (window as any).SteamUIStore;
      for (let i = 0; i < 30 && !steamListsGrok(); i++) await sleep(100);
      if (steamListsGrok() && shortcutAppId) {
        S.SetRunningApp(shortcutAppId);
        S.NavigateToRunningApp();
      } else {
        await showGrok("private"); // Steam didn't pick it up: front it ourselves (typing works, no Steam Input)
      }
      shown = true;
      status.running = true;
      try { S?.WindowStore?.GamepadUIMainWindowInstance?.MenuStore?.CloseSideMenus?.(); } catch { /* ignore */ }
    } else {
      console.warn("[grokbot-topbar] show failed:", r?.how);
      if (!isRunning() && shortcutGameId) (window as any).SteamClient.Apps.RunGame(shortcutGameId, "", -1, 100);
    }
  } catch (e) {
    console.warn("[grokbot-topbar] tap failed", e);
  } finally {
    setTimeout(() => { pendingShow = false; }, 1500);
  }
}

function paint() {
  if (!el || !face || !badge) return;
  const running = isRunning();
  const a = status.agent;
  const strip = running && a ? FACES[a.shape] : undefined;
  if (strip) {
    const url = `url("${strip}")`;
    if (face.dataset.src !== a!.shape) {
      face.style.maskImage = url;
      (face.style as any).webkitMaskImage = url;
      face.style.maskSize = `${FRAMES * 100}% 100%`;
      (face.style as any).webkitMaskSize = `${FRAMES * 100}% 100%`;
      face.style.backgroundImage = "none";
      face.dataset.src = a!.shape;
    }
    face.style.backgroundColor = PALETTE[a!.color] ?? PALETTE.black;
    el.title = `Grok Bot · ${a!.name}`;
  } else {
    // Not running (or no avatar known): Grok Bot's brand mark, dimmed when not running.
    if (face.dataset.src !== "brand") {
      face.style.maskImage = `url("${BRAND}")`;
      (face.style as any).webkitMaskImage = `url("${BRAND}")`;
      face.style.maskSize = "100% 100%";
      (face.style as any).webkitMaskSize = "100% 100%";
      face.dataset.src = "brand";
    }
    face.style.backgroundColor = "#e9e9ef";
    el.title = running ? "Grok Bot" : "Grok Bot (not running) · tap to start";
  }
  el.style.opacity = running ? "1" : "0.4";
  const n = status.unread;
  badge.style.display = running && n > 0 ? "flex" : "none";
  badge.textContent = n > 9 ? "9+" : String(n);
  syncMirrors();
}

function syncMirrors() {
  if (!el) return;
  for (const m of mirrors) {
    if (!m.isConnected) continue;
    m.style.opacity = el.style.opacity;
    m.title = el.title;
    const [mf, mb] = m.children as any;
    const [f, b] = el.children as any;
    if (mf && f && mf.style.cssText !== f.style.cssText) mf.style.cssText = f.style.cssText;
    if (mb && b) { if (mb.style.cssText !== b.style.cssText) mb.style.cssText = b.style.cssText; mb.textContent = b.textContent; }
  }
}
const anyIconVisible = () => !!el?.isConnected || [...mirrors].some((m) => m.isConnected);

function setFrame(f: number) {
  if (!face || face.dataset.src === "brand") return;
  const pos = (f / (FRAMES - 1)) * 100;
  face.style.maskPosition = `${pos}% 0`;
  (face.style as any).webkitMaskPosition = `${pos}% 0`;
  syncMirrors();
}

function tickAnim() {
  if (!el || !anyIconVisible() || !isRunning() || face?.dataset.src === "brand") {
    setFrame(0);
    animTimer = window.setTimeout(tickAnim, 1000);
    return;
  }
  if (queue.length === 0) queue = nextSequence();
  const s = queue.shift()!;
  setFrame(s.f);
  animTimer = window.setTimeout(tickAnim, s.ms);
}

function getIconNode(doc: Document): HTMLDivElement {
  if (el && el.ownerDocument === doc) return el;
  return build(doc);
}

function build(doc: Document): HTMLDivElement {
  const d = doc.createElement("div");
  d.id = ICON_ID;
  Object.assign(d.style, {
    position: "relative", display: "flex", alignItems: "center", justifyContent: "center",
    width: "26px", height: "26px", margin: "0 6px", cursor: "pointer", transition: "opacity .3s", flex: "0 0 auto",
  } as CSSStyleDeclaration);
  const f = doc.createElement("div");
  Object.assign(f.style, {
    width: "22px", height: "22px", maskRepeat: "no-repeat", maskPosition: "0% 0",
  } as CSSStyleDeclaration);
  (f.style as any).webkitMaskRepeat = "no-repeat";
  const b = doc.createElement("div");
  Object.assign(b.style, {
    position: "absolute", right: "-4px", bottom: "-2px", minWidth: "12px", height: "12px", padding: "0 3px",
    borderRadius: "6px", background: "#E5484D", color: "#fff", fontSize: "9px", fontWeight: "700",
    display: "none", alignItems: "center", justifyContent: "center", lineHeight: "12px", boxSizing: "border-box",
  } as CSSStyleDeclaration);
  d.append(f, b);
  d.addEventListener("click", onTap, true);
  el = d; face = f; badge = b;
  paint();
  return d;
}

// Put the icon just left of the clock (next to wifi). If Steam's header can't be found, do nothing.
function ensureIcon() {
  try {
    if (!enabled()) { removeIcon(); return; }
    const doc = mainDoc();
    const m = getHeaderMod();
    if (!doc || !m) {
      if (!warned) { console.warn("[grokbot-topbar] header not found; icon disabled"); warned = true; }
      return;
    }
    const clock = doc.getElementsByClassName(m.Clock)[0] as HTMLElement | undefined;
    if (!clock || !clock.parentElement) return; // header not on screen (e.g. in-game); try again later
    // Walk up from the clock to the child of the row that also holds the other status icons.
    const other = (doc.getElementsByClassName(m.WirelessIcon)[0] || doc.getElementsByClassName(m.BatteryIcon)[0]) as HTMLElement | undefined;
    let anchor: HTMLElement = clock;
    if (other) {
      while (anchor.parentElement && !anchor.parentElement.contains(other)) anchor = anchor.parentElement;
    }
    const row = anchor.parentElement;
    if (!row) return;
    if (doc.querySelector("[data-grokbot-item]")) return; // the D-pad selectable (React) item is mounted
    const existing = doc.getElementById(ICON_ID) as HTMLDivElement | null;
    if (existing && existing.parentElement === row && existing.nextElementSibling === anchor) return;
    const node = existing ?? getIconNode(doc);
    if (m.HeaderItem) node.classList.add(m.HeaderItem);
    row.insertBefore(node, anchor);
  } catch (e) {
    console.warn("[grokbot-topbar] ensureIcon failed", e);
  }
}

function removeIcon() {
  try { mainDoc()?.getElementById(ICON_ID)?.remove(); } catch { /* ignore */ }
  el = face = badge = null;
}

async function poll() {
  try {
    noteStatus(await getStatus());
    if (!status.shown) shown = false;
    else shown = true;
  } catch { /* keep last */ }
  paint();
}

async function backToSteam() {
  shown = false;
  try { await hideGrok(); } catch { /* ignore */ }
}

// While Grok Bot is in front, pressing the Steam button (main menu) hands focus back to Steam.
// Also: if Steam lists Grok Bot as running while it isn't in front (it moved on), retag it so it drops off.
let listedSince = 0;
function watchSteamButton() {
  try {
    const S = (window as any).SteamUIStore;
    if (!pendingShow && steamListsGrok() && S?.MainRunningAppID !== shortcutAppId) {
      if (!listedSince) listedSince = Date.now();
      else if (Date.now() - listedSince > 2000) { listedSince = 0; backToSteam(); return; }
    } else listedSince = 0;
  } catch { /* ignore */ }
  if (!shown) return;
  try {
    const ms = (window as any).SteamUIStore?.WindowStore?.GamepadUIMainWindowInstance?.MenuStore;
    const open = ms?.GetOpenSideMenu?.() ?? ms?.m_eOpenSideMenu;
    if (open === 1) backToSteam(); // 1 = main (Steam) menu; the Quick Access menu (2) stays over Grok Bot
  } catch { /* ignore */ }
}

// ---- D-pad selectable header item: patch Steam's gamepad header (memo export "hB") to render a
// Focusable next to the wifi icon. If anything doesn't match, nothing is patched (DOM icon is used).
function GrokItem(props: { qam?: boolean }) {
  const ref = useRef<HTMLDivElement>(null);
  const m = getHeaderMod();
  useEffect(() => {
    const host = ref.current;
    if (!host) return;
    if (props.qam) {
      // Quick Access header: a synced copy, so the main header can keep the real icon.
      getIconNode(host.ownerDocument);
      const c = el!.cloneNode(true) as HTMLDivElement;
      c.removeAttribute("id");
      if (m?.HeaderItem) c.classList.remove(m.HeaderItem);
      c.style.margin = "0";
      host.appendChild(c);
      mirrors.add(c);
      syncMirrors();
      return () => { mirrors.delete(c); c.remove(); };
    }
    const node = getIconNode(host.ownerDocument);
    if (m?.HeaderItem) node.classList.remove(m.HeaderItem);
    node.style.margin = "0";
    host.appendChild(node);
    return () => { if (node.parentElement === host) node.remove(); };
  }, []);
  return createElement(Focusable as any, {
    "data-grokbot-item": "1",
    className: [m?.HeaderItem, m?.Clickable].filter(Boolean).join(" "),
    noFocusRing: true,
    role: "link",
    "aria-label": "Grok Bot",
    onOKActionDescription: "Open Grok Bot",
    onActivate: () => onTap(),
    onClick: () => onTap(),
    style: { display: "flex", alignItems: "center", justifyContent: "center" },
  }, createElement("div", { ref, style: { display: "flex", alignItems: "center" } }));
}

let hdrMemo: any = null;
let hdrOrig: any = null;
let hdrPatched: any = null;
const wifiCache = new WeakMap<Function, boolean>();
const isWifi = (fn: any) => {
  if (typeof fn !== "function") return false;
  let v = wifiCache.get(fn);
  if (v === undefined) { try { v = String(fn).includes("WirelessIcon"); } catch { v = false; } wifiCache.set(fn, v); }
  return v;
};
function insertItem(node: any, depth: number, qam: boolean): boolean {
  if (!node || depth > 10) return false;
  if (Array.isArray(node)) {
    for (let i = 0; i < node.length; i++) {
      const inner = node[i]?.props?.children;
      if (inner && !Array.isArray(inner) && typeof inner === "object" && isWifi(inner.type)) {
        if (!node.some((x: any) => x?.key === "grokbot-item")) node.splice(i + 1, 0, createElement(GrokItem, { key: "grokbot-item", qam }));
        return true;
      }
    }
    for (const c of node) if (insertItem(c, depth + 1, qam)) return true;
    return false;
  }
  if (typeof node === "object" && node.props) return insertItem(node.props.children, depth + 1, qam);
  return false;
}
function walkFibers(fn: (f: any) => void) {
  const doc = mainDoc();
  if (!doc) return;
  let root: any = null;
  for (const host of [doc.getElementById("root"), ...Array.from(doc.body?.children ?? [])] as any[]) {
    const key = host && Object.keys(host).find((k) => k.startsWith("__reactContainer$"));
    if (key) { root = host[key]; break; }
  }
  if (!root) return;
  const stack = [root];
  let n = 0;
  while (stack.length && n++ < 300000) {
    const f = stack.pop();
    fn(f);
    if (f.sibling) stack.push(f.sibling);
    if (f.child) stack.push(f.child);
  }
}
// Mounted header fibers keep the component function they were created with, so after swapping the memo's
// type we must also retype the live fibers and make them re-render (bump the header's first useState hook).
function headerFibers(): any[] {
  const out = new Set<any>();
  const doc = mainDoc();
  if (!doc || !hdrMemo) return [];
  const fiberOf = (e: any) => { const k = e && Object.keys(e).find((k) => k.startsWith("__reactFiber$")); return k ? e[k] : null; };
  for (const h of Array.from(doc.querySelectorAll("#header"))) {
    let f = fiberOf(h);
    for (let i = 0; f && i < 30; i++, f = f.return) if (f.elementType === hdrMemo) { out.add(f); break; }
  }
  const qam = fiberOf(doc.getElementById("QuickAccess-Menu"));
  if (qam) {
    const stack = [qam.child]; let n = 0;
    while (stack.length && n++ < 400) {
      const f = stack.pop(); if (!f) continue;
      if (f.elementType === hdrMemo) { out.add(f); continue; }
      if (f.sibling) stack.push(f.sibling);
      if (f.child) stack.push(f.child);
    }
  }
  walkFibers((f) => { if (f.elementType === hdrMemo) out.add(f); });
  return [...out];
}
function retypeHeaders(to: any) {
  for (const f of headerFibers()) {
    try {
      f.type = to; if (f.alternate) f.alternate.type = to;
      const h = f.memoizedState;
      if (h?.queue && typeof h.queue.dispatch === "function" && typeof h.memoizedState === "number") h.queue.dispatch((x: number) => x + 1);
    } catch (e) { console.warn("[grokbot-topbar] retype", e); }
  }
}
function patchHeader() {
  try {
    if (!enabled() || hdrPatched) return;
    const ex: any = findModule((m: any) => m && typeof m === "object" && m.hB && m.Lq && m._j && m.YF && typeof m.hB.type === "function");
    if (!ex || !String(ex.hB.type).includes("quickAccessHeader") || String(ex.hB.type).includes("insertItem")) return;
    hdrMemo = ex.hB;
    hdrOrig = hdrMemo.type;
    hdrPatched = function (this: any, props: any) {
      const ret = hdrOrig.apply(this, arguments as any);
      try { if (enabled()) insertItem(ret, 0, !!props?.quickAccessHeader); } catch (e) { console.warn("[grokbot-topbar] header insert", e); }
      return ret;
    };
    hdrMemo.type = hdrPatched;
    retypeHeaders(hdrPatched);
  } catch (e) {
    console.warn("[grokbot-topbar] header patch failed", e);
  }
}
function unpatchHeader() {
  try {
    if (!hdrMemo || !hdrOrig) return;
    hdrMemo.type = hdrOrig;
    retypeHeaders(hdrOrig);
  } catch { /* ignore */ }
  hdrPatched = null;
}

function Panel() {
  const [on, setOn] = useState(enabled());
  const [st, setSt] = useState<Status>(status);
  useEffect(() => {
    const t = setInterval(() => setSt({ ...status, running: isRunning() }), 1000);
    return () => clearInterval(t);
  }, []);
  return (
    <PanelSection>
      <PanelSectionRow>
        <div style={{ fontSize: 13, opacity: 0.8 }}>
          {st.running ? `Running${st.agent ? ` · showing ${st.agent.name}` : ""}` : "Not running"}
        </div>
      </PanelSectionRow>
      <PanelSectionRow>
        <ToggleField label="Show icon in top bar" checked={on}
          onChange={(v) => { localStorage.setItem(PREF_KEY, v ? "1" : "0"); setOn(v); v ? ensureIcon() : removeIcon(); }} />
      </PanelSectionRow>
      <PanelSectionRow>
        <ButtonItem layout="below" onClick={(e: any) => onTap(e?.nativeEvent ?? new Event("click"))}>Open Grok Bot</ButtonItem>
      </PanelSectionRow>
      <PanelSectionRow>
        <ButtonItem layout="below" onClick={() => backToSteam()}>Back to Steam</ButtonItem>
      </PanelSectionRow>
    </PanelSection>
  );
}

function PluginIcon() {
  return <div style={{ width: 20, height: 20, background: "currentColor", maskImage: `url("${BRAND}")`, maskSize: "100% 100%", WebkitMaskImage: `url("${BRAND}")`, WebkitMaskSize: "100% 100%" } as any} />;
}

export default definePlugin(() => {
  let alive = true;
  const ensureTimer = window.setInterval(ensureIcon, 1000);
  const pollTimer = window.setInterval(poll, 5000);
  const menuTimer = window.setInterval(watchSteamButton, 250);
  poll();
  patchHeader();
  ensureIcon();
  animTimer = window.setTimeout(tickAnim, 500);
  return {
    name: "Grok Bot Top Bar",
    titleView: <div className={staticClasses.Title}>Grok Bot Top Bar</div>,
    content: <Panel />,
    icon: <PluginIcon />,
    onDismount() {
      if (!alive) return;
      alive = false;
      clearInterval(ensureTimer);
      clearInterval(pollTimer);
      clearInterval(menuTimer);
      if (animTimer) clearTimeout(animTimer);
      unpatchHeader();
      removeIcon();
    },
  };
});
