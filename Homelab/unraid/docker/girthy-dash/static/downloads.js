"use strict";

const REFRESH_MS = 3000;
let data = null, lastOk = 0;
const fmtRate = (bps) => (bps == null ? "—" : fmtBytes(bps) + "/s");
const fmtEta = (s) => (s == null ? "—" : fmtDur(s));
const SVC = { radarr: "Radarr", sonarr: "Sonarr" };

async function getJSON(url) {
  const r = await fetch(url, { cache: "no-store" });
  const body = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(body.error || `HTTP ${r.status}`);
  return body;
}

/* ------------------------------------------------------------------ helpers */
function matches(item, q) {
  if (!q) return true;
  const a = item.arr || {};
  return [item.name, item.cat, a.title, a.sub].some((s) => s && s.toLowerCase().includes(q));
}
function nameCell(td, item) {
  const box = el("div", { class: "dl-name" }, td);
  const a = item.arr;
  const t = el("strong", {}, box);
  if (a) {
    el("span", { text: a.title }, t);
    el("span", { class: `badge ${a.service}`, text: SVC[a.service] || a.service }, t);
    if (a.quality) el("span", { class: "badge", text: a.quality }, t);
    if (a.sub) el("span", { class: "ep", text: a.sub }, box);
    el("small", { text: item.name, title: item.name }, box);
  } else {
    el("span", { text: item.name }, t);
    if (item.cat && item.cat !== "*") el("span", { class: "badge", text: item.cat }, t);
  }
  return box;
}
function stateKind(st) {
  st = (st || "").toLowerCase();
  if (st === "downloading") return "good";
  if (st === "paused") return "warn";
  if (["failed"].includes(st)) return "crit";
  if (["queued", "idle"].includes(st)) return "idle";
  return "warn";   // grabbing, fetching, propagating, checking, ...
}

/* ------------------------------------------------------------------ tiles */
function renderTiles() {
  const host = $("tiles");
  host.replaceChildren();
  const s = data.status;
  if (!s) return;
  const tile = (label, value, sub, kind, icon) => {
    const d = el("div", { class: "tile" }, host);
    el("span", { text: label }, el("div", { class: "label" }, d));
    const v = el("div", { class: "value", style: kind === "crit" ? "color:var(--crit)" : kind === "warn" ? "color:var(--warn)" : null }, d);
    if (icon) statusIcon(icon, v, true);
    v.append(value);
    el("div", { class: "sub", text: sub || " ", title: sub || "" }, d);
  };
  const active = data.queue && data.queue.length;
  const state = s.paused ? "Paused" : active ? (s.speed > 0 ? "Active" : s.state || "Queued") : "Idle";
  tile("SABnzbd", state, s.paused ? (s.pause_left ? `resumes in ${s.pause_left}` : "queue paused") : `v${s.version}`,
    s.paused ? "warn" : null, s.paused ? "warn" : active ? "good" : "idle");
  let limit = "no speed limit";
  if (s.limit_pct && s.limit_pct < 100) limit = `limited to ${s.limit_pct.toFixed(0)}%` + (s.limit_abs ? ` (${fmtRate(s.limit_abs)})` : "");
  else if (s.limit_abs) limit = `max ${fmtRate(s.limit_abs)}`;
  tile("Speed", fmtRate(s.speed), limit);
  tile("Remaining", fmtBytes(s.left), `${s.count || 0} item${s.count === 1 ? "" : "s"} · ${fmtBytes(s.total)} total`);
  const finish = s.eta && !s.paused ? new Date(Date.now() + s.eta * 1000) : null;
  tile("Time left", s.paused ? "—" : fmtEta(s.eta),
    finish ? `done ~${finish.toLocaleString([], { weekday: finish.getDate() !== new Date().getDate() ? "short" : undefined, hour: "2-digit", minute: "2-digit" })}` : active ? "paused" : "queue empty");
  const freePct = s.disk_total ? (s.disk_free / s.disk_total) * 100 : null;
  tile("Disk free", fmtBytes(s.disk_free), s.disk_total ? `${fmtPct(freePct)} of ${fmtBytes(s.disk_total)}` : "",
    freePct != null && freePct < 5 ? "crit" : freePct != null && freePct < 10 ? "warn" : null);
  tile("Downloaded", (s.day || "—").replace(/ ([KMGTP])$/, " $1B"), `today · ${(s.week || "—").replace(/ ([KMGTP])$/, " $1B")} this week`);
}

/* ------------------------------------------------------------------ speed chart */
function renderSpeed() {
  const host = $("speed");
  host.replaceChildren();
  const pts = data.speed || [];
  const W = Math.max(200, host.clientWidth), H = host.clientHeight || 170;
  const PL = 64, PR = 8, PT = 8, PB = 20;
  const svg = sv("svg", { viewBox: `0 0 ${W} ${H}`, role: "img", "aria-label": "Download speed over the last hour" }, host);
  const now = data.now, t0 = now - 3600;
  const s = data.status || {};
  const limit = s.limit_pct && s.limit_pct < 100 && s.limit_abs ? s.limit_abs : null;
  const max = niceMax(Math.max(...pts.map((p) => p[1]), limit || 0, 1048576));
  const x = (t) => PL + ((t - t0) / 3600) * (W - PL - PR);
  const y = (v) => PT + (1 - v / max) * (H - PT - PB);
  for (let i = 0; i <= 4; i++) {
    const v = (max * i) / 4;
    sv("line", { class: i ? "gridline" : "baseline", x1: PL, x2: W - PR, y1: y(v), y2: y(v) }, svg);
    sv("text", { class: "axis", x: PL - 6, y: y(v) + 3.5, "text-anchor": "end", text: fmtRate(v) }, svg);
  }
  for (let m = 0; m <= 60; m += 15) {
    const t = t0 + m * 60;
    sv("text", { class: "axis", x: x(t), y: H - 4, "text-anchor": m === 0 ? "start" : m === 60 ? "end" : "middle", text: m === 60 ? "now" : `-${60 - m}m` }, svg);
  }
  if (limit) {
    sv("line", { class: "limit", x1: PL, x2: W - PR, y1: y(limit), y2: y(limit) }, svg);
    sv("text", { class: "limit-l", x: W - PR, y: y(limit) - 4, "text-anchor": "end", text: "speed limit" }, svg);
  }
  const vis = pts.filter((p) => p[0] >= t0);
  if (vis.length < 2) {
    sv("text", { class: "empty-msg", x: (PL + W) / 2, y: H / 2, "text-anchor": "middle", text: "Collecting speed samples…" }, svg);
    return;
  }
  const line = vis.map((p, i) => `${i ? "L" : "M"}${x(p[0]).toFixed(1)},${y(p[1]).toFixed(1)}`).join("");
  sv("path", { class: "area", d: `${line}L${x(vis[vis.length - 1][0]).toFixed(1)},${y(0)}L${x(vis[0][0]).toFixed(1)},${y(0)}Z` }, svg);
  sv("path", { class: "line", d: line }, svg);
  const cross = sv("line", { class: "cross", y1: PT, y2: H - PB, visibility: "hidden" }, svg);
  const dot = sv("circle", { class: "dot", r: 4, fill: "var(--accent)", visibility: "hidden" }, svg);
  svg.addEventListener("pointermove", (e) => {
    const r = svg.getBoundingClientRect();
    const t = t0 + ((e.clientX - r.left) * (W / r.width) - PL) / (W - PL - PR) * 3600;
    let best = vis[0];
    for (const p of vis) if (Math.abs(p[0] - t) < Math.abs(best[0] - t)) best = p;
    cross.setAttribute("x1", x(best[0])); cross.setAttribute("x2", x(best[0])); cross.setAttribute("visibility", "visible");
    dot.setAttribute("cx", x(best[0])); dot.setAttribute("cy", y(best[1])); dot.setAttribute("visibility", "visible");
    showTip(e.clientX, e.clientY, (tp) => { tipTitle(tp, fmtClock(best[0], true)); tipRow(tp, "--accent", fmtRate(best[1]), "download"); });
  });
  svg.addEventListener("pointerleave", () => { hideTip(); cross.setAttribute("visibility", "hidden"); dot.setAttribute("visibility", "hidden"); });
  const avg = vis.reduce((a, p) => a + p[1], 0) / vis.length;
  $("speed-meta").textContent = `last hour · avg ${fmtRate(avg)} · peak ${fmtRate(Math.max(...vis.map((p) => p[1])))}`;
}

/* ------------------------------------------------------------------ queue */
function renderQueue() {
  const t = $("qtable");
  t.replaceChildren();
  const q = $("filter").value.trim().toLowerCase();
  const rows = (data.queue || []).filter((i) => matches(i, q));
  $("q-meta").textContent = data.queue ? `${data.queue.length} item${data.queue.length === 1 ? "" : "s"}${q ? ` · ${rows.length} shown` : ""}` : "";
  if (!rows.length) {
    el("td", { class: "empty-note", text: data.queue && data.queue.length ? "Nothing matches the filter." : "Queue is empty." }, el("tr", {}, t));
    return;
  }
  const hr = el("tr", {}, el("thead", {}, t));
  for (const [h, cls] of [["#", "num"], ["Download", ""], ["Progress", ""], ["Time left", "num"], ["Status", ""], ["Age", "num hide-sm"]]) el("th", { class: cls, text: h }, hr);
  const tb = el("tbody", {}, t);
  for (const item of rows) {
    const tr = el("tr", {}, tb);
    el("td", { class: "num dim", text: String(data.queue.indexOf(item) + 1) }, tr);
    nameCell(el("td", {}, tr), item);
    const pc = el("div", { class: "prog" }, el("td", {}, tr));
    pc.appendChild(meter(item.pct, { label: "progress", warn: 101, crit: 101 }));
    const sm = el("small", {}, pc);
    el("b", { text: `${item.pct.toFixed(0)}%` }, sm);
    el("span", { text: `${fmtBytes(item.size - item.left)} / ${fmtBytes(item.size)}` }, sm);
    el("td", { class: "num", text: data.status && data.status.paused ? "—" : fmtEta(item.eta) }, tr);
    const st = el("td", {}, tr);
    pill(stateKind(item.status), item.status + (item.priority && !["Normal", "Default"].includes(item.priority) ? ` · ${item.priority}` : ""), st);
    if (item.missing > 0) el("small", { class: "fail", text: `${fmtBytes(item.missing)} missing articles` }, st);
    el("td", { class: "num dim hide-sm", text: item.age || "—" }, tr);
  }
}

/* ------------------------------------------------------------------ issues */
const STATE_TEXT = { importPending: "Waiting to import", importBlocked: "Import blocked", failedPending: "Failed", importing: "Importing", downloading: "Downloading" };
function renderIssues() {
  const list = data.issues || [];
  $("issues-card").hidden = !list.length;
  const host = $("issues");
  host.replaceChildren();
  for (const it of list) {
    const d = el("div", { class: "issue" }, host);
    const t = el("div", { class: "t" }, d);
    statusIcon(it.status === "error" || it.state === "failedPending" ? "crit" : "warn", t);
    el("span", { text: it.title }, t);
    el("span", { class: `badge ${it.service}`, text: SVC[it.service] }, t);
    el("span", { class: "badge", text: STATE_TEXT[it.state] || it.state || it.status }, t);
    if (it.sub) el("span", { class: "ep", style: "color:var(--ink2);font-size:12.5px", text: it.sub }, d);
    if (it.messages && it.messages.length) {
      const ul = el("ul", {}, d);
      for (const m of it.messages) el("li", { text: m }, ul);
    }
  }
}

/* ------------------------------------------------------------------ history */
function renderHistory() {
  const t = $("htable");
  t.replaceChildren();
  const q = $("filter").value.trim().toLowerCase();
  const rows = (data.history || []).filter((i) => matches(i, q));
  const failed = (data.history || []).filter((h) => h.status === "Failed").length;
  $("h-meta").textContent = data.history ? `last ${data.history.length}${failed ? ` · ${failed} failed` : ""}` : "";
  if (!rows.length) {
    el("td", { class: "empty-note", text: data.history && data.history.length ? "Nothing matches the filter." : "No history in SABnzbd." }, el("tr", {}, t));
    return;
  }
  const hr = el("tr", {}, el("thead", {}, t));
  for (const [h, cls] of [["Download", ""], ["Result", ""], ["Size", "num"], ["Took", "num hide-sm"], ["Finished", "num"]]) el("th", { class: cls, text: h }, hr);
  const tb = el("tbody", {}, t);
  for (const item of rows) {
    const tr = el("tr", {}, tb);
    const box = nameCell(el("td", {}, tr), item);
    if (item.fail) el("span", { class: "fail", text: item.fail }, box);
    const st = item.status || "";
    const kind = st === "Completed" ? "good" : st === "Failed" ? "crit" : "warn";
    pill(kind, item.action && st !== "Completed" && st !== "Failed" ? `${st} · ${item.action}` : st, el("td", {}, tr));
    el("td", { class: "num", text: fmtBytes(item.size) }, tr);
    el("td", { class: "num dim hide-sm", text: item.dl_time ? fmtDur(item.dl_time + (item.pp_time || 0)) : "—" }, tr);
    el("td", { class: "num dim", text: item.completed ? fmtWhen(item.completed) : "—" }, tr);
  }
}

/* ------------------------------------------------------------------ loading */
function renderNotices(err) {
  const n = $("notices");
  n.replaceChildren();
  const add = (kind, text) => { const d = el("div", { class: "notice" }, n); statusIcon(kind, d); el("span", { text }, d); };
  if (err) { add("crit", `Can't reach the dashboard: ${err}`); return; }
  if (!data.enabled) { add("crit", `SABnzbd isn't configured: ${data.config_error}`); return; }
  if (data.error) add("crit", `${data.error}${data.status ? ". Showing the last good data." : ""}`);
  if (data.status && data.status.warnings) add("warn", `SABnzbd has ${data.status.warnings} warning${data.status.warnings === 1 ? "" : "s"}. Check its web UI for details.`);
  for (const [svc, e] of Object.entries(data.arr_errors || {})) add("warn", `${SVC[svc]} queue unavailable, so names may be missing: ${e}`);
}
function renderUpdated() {
  const u = $("updated");
  u.replaceChildren();
  if (!lastOk) return;
  statusIcon(data && !data.error ? "good" : "warn", u);
  el("span", { text: `Updated ${fmtDur(Math.max(0, (Date.now() - lastOk) / 1000))} ago` }, u);
}
function renderAll() {
  renderTiles();
  renderSpeed();
  renderIssues();
  renderQueue();
  renderHistory();
}
async function load() {
  clearTimeout(load.timer);
  try {
    data = await getJSON("api/downloads");
    lastOk = Date.now();
    renderNotices();
    renderAll();
  } catch (e) {
    renderNotices(e.message);
  }
  renderUpdated();
  load.timer = setTimeout(load, document.hidden ? 30000 : REFRESH_MS);
}
setInterval(renderUpdated, 1000);
document.addEventListener("visibilitychange", () => { if (!document.hidden) load(); });
$("filter").addEventListener("input", () => { if (data) { renderQueue(); renderHistory(); } });
let rz;
window.addEventListener("resize", () => { clearTimeout(rz); rz = setTimeout(() => data && renderSpeed(), 150); });
load();
