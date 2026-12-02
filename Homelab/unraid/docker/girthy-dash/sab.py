"""SABnzbd downloads: queue, recent history and a speed trace, labelled with the Radarr / Sonarr
item each download belongs to (the *arr queue's downloadId is SAB's nzo_id).

Read-only. Polls fast (FAST s) while someone has the Downloads page open, slowly otherwise,
so the speed chart still has an hour of history when the page is opened."""

import collections
import json
import logging
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

log = logging.getLogger("girthy-dash.sab")

FAST = 3            # poll interval while the page is being viewed
SLOW = 30           # poll interval otherwise
ACTIVE_FOR = 90     # a page request keeps fast polling on for this long
ARR_EVERY = 15      # *arr queue refresh interval while active
RING_SECONDS = 3600
MAX_POINTS = 360


def parse_eta(s):
    """SAB time left: 'H:MM:SS' or 'D:HH:MM:SS' -> seconds."""
    try:
        parts = [int(x) for x in (s or "").split(":")]
    except ValueError:
        return None
    if not parts or parts == [0, 0, 0]:
        return None
    mult = [1, 60, 3600, 86400]
    return sum(v * mult[i] for i, v in enumerate(reversed(parts)))


def mib(v):
    try:
        return float(v) * 1048576
    except (TypeError, ValueError):
        return None


class Sab:
    def __init__(self, config_file, arr):
        self.arr = arr
        self.url = self.key = None
        self.config_error = None
        try:
            with open(config_file) as f:
                svc = json.load(f).get("sabnzbd") or {}
            if svc.get("url") and svc.get("key"):
                self.url, self.key = svc["url"].rstrip("/"), svc["key"]
            else:
                self.config_error = f'no "sabnzbd" entry in {config_file}'
        except FileNotFoundError:
            self.config_error = f"no config at {config_file}"
        except Exception as e:
            self.config_error = f"bad config: {e}"
        self.lock = threading.Lock()
        self.wake = threading.Event()
        self.last_view = 0
        self.data = None
        self.error = None
        self.ring = collections.deque()      # (ts, bytes/s)
        self.arr_map, self.arr_issues, self.arr_errors, self.arr_ts = {}, [], {}, 0

    # -- http
    def api(self, mode, **params):
        q = urllib.parse.urlencode({"mode": mode, "output": "json", "apikey": self.key, **params})
        try:
            with urllib.request.urlopen(f"{self.url}/api?{q}", timeout=10) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError as e:
            raise RuntimeError(f"SABnzbd {mode}: HTTP {e.code}") from None
        except urllib.error.URLError as e:
            raise RuntimeError(f"can't reach SABnzbd: {e.reason}") from None

    # -- *arr labels
    def refresh_arr(self):
        labels, issues, errors = {}, [], {}
        for svc, params in (("radarr", {"includeMovie": "true"}),
                            ("sonarr", {"includeSeries": "true", "includeEpisode": "true"})):
            if not self.arr.enabled(svc):
                continue
            try:
                recs = (self.arr.req(svc, "GET", "/queue", params={"pageSize": 500, **params}, timeout=15) or {}).get("records") or []
            except Exception as e:
                errors[svc] = str(e)
                continue
            for r in recs:
                did = (r.get("downloadId") or "").lower()
                if svc == "radarr":
                    m = r.get("movie") or {}
                    title = f"{m.get('title') or r.get('title')}" + (f" ({m['year']})" if m.get("year") else "")
                    ep = None
                else:
                    s = r.get("series") or {}
                    e = r.get("episode") or {}
                    title = s.get("title") or r.get("title")
                    ep = (e.get("seasonNumber"), e.get("episodeNumber"), e.get("title"))
                lab = labels.setdefault(did, {"service": svc, "title": title, "eps": [],
                                              "quality": ((r.get("quality") or {}).get("quality") or {}).get("name"),
                                              "state": r.get("trackedDownloadState"),
                                              "status": r.get("trackedDownloadStatus"), "messages": []})
                if ep and ep[0] is not None:
                    lab["eps"].append(ep)
                for sm in r.get("statusMessages") or []:
                    for msg in sm.get("messages") or [sm.get("title")]:
                        if msg and msg not in lab["messages"]:
                            lab["messages"].append(msg)
                if r.get("trackedDownloadStatus") not in (None, "ok"):
                    lab["status"] = r.get("trackedDownloadStatus")
        for did, lab in labels.items():
            lab["sub"] = self.label_sub(lab)
            if lab["status"] not in (None, "ok") or lab["state"] in ("importPending", "importBlocked", "failedPending"):
                issues.append({"id": did, "service": lab["service"], "title": lab["title"], "sub": lab["sub"],
                               "state": lab["state"], "status": lab["status"], "messages": lab["messages"][:4]})
        with self.lock:
            self.arr_map, self.arr_issues, self.arr_errors, self.arr_ts = labels, issues, errors, time.time()

    @staticmethod
    def label_sub(lab):
        eps = sorted(set(lab["eps"]), key=lambda e: (e[0], e[1] or 0))
        if not eps:
            return None
        if len(eps) == 1:
            s, n, t = eps[0]
            return f"S{s:02d}E{(n or 0):02d}" + (f" · {t}" if t else "")
        seasons = sorted({e[0] for e in eps})
        if len(seasons) == 1:
            return f"Season {seasons[0]} · {len(eps)} episodes"
        return f"{len(seasons)} seasons · {len(eps)} episodes"

    # -- polling
    def touch(self):
        idle = time.time() - self.last_view > ACTIVE_FOR
        self.last_view = time.time()
        if idle:
            self.wake.set()

    def poll(self):
        q = (self.api("queue", limit=200) or {}).get("queue") or {}
        h = (self.api("history", limit=25) or {}).get("history") or {}
        now = time.time()
        speed = float(q.get("kbpersec") or 0) * 1024
        with self.lock:
            labels = self.arr_map
        queue = []
        for s in q.get("slots") or []:
            lab = labels.get((s.get("nzo_id") or "").lower())
            queue.append({
                "id": s.get("nzo_id"), "name": s.get("filename"), "cat": s.get("cat"),
                "status": s.get("status"), "priority": s.get("priority"),
                "pct": float(s.get("percentage") or 0), "size": mib(s.get("mb")), "left": mib(s.get("mbleft")),
                "missing": mib(s.get("mbmissing")), "eta": parse_eta(s.get("timeleft")),
                "age": s.get("avg_age"), "added": s.get("time_added"), "labels": s.get("labels") or [],
                "arr": lab and {"service": lab["service"], "title": lab["title"], "sub": lab["sub"], "quality": lab["quality"]},
            })
        hist = []
        for s in h.get("slots") or []:
            lab = labels.get((s.get("nzo_id") or "").lower())
            hist.append({
                "id": s.get("nzo_id"), "name": s.get("name"), "cat": s.get("category"), "status": s.get("status"),
                "fail": s.get("fail_message") or None, "size": s.get("bytes"), "completed": s.get("completed"),
                "dl_time": s.get("download_time"), "pp_time": s.get("postproc_time"),
                "action": s.get("action_line") or None,
                "arr": lab and {"service": lab["service"], "title": lab["title"], "sub": lab["sub"]},
            })
        status = {
            "version": q.get("version"), "state": q.get("status"),
            "paused": bool(q.get("paused")), "pause_left": q.get("pause_int") if q.get("pause_int") not in (None, "0") else None,
            "speed": speed, "limit_pct": float(q.get("speedlimit") or 0) or None,
            "limit_abs": float(q.get("speedlimit_abs") or 0) or None,
            "left": mib(q.get("mbleft")), "total": mib(q.get("mb")), "count": q.get("noofslots_total"),
            "eta": parse_eta(q.get("timeleft")),
            "disk_free": mib(float(q.get("diskspace2") or 0) * 1024), "disk_total": mib(float(q.get("diskspacetotal2") or 0) * 1024),
            "warnings": int(q.get("have_warnings") or 0),
            "day": h.get("day_size"), "week": h.get("week_size"), "month": h.get("month_size"), "all": h.get("total_size"),
        }
        with self.lock:
            self.data = {"status": status, "queue": queue, "history": hist}
            self.error = None
            self.ring.append((now, speed))
            while self.ring and self.ring[0][0] < now - RING_SECONDS:
                self.ring.popleft()

    def run(self):
        if not self.url:
            return
        while True:
            active = time.time() - self.last_view < ACTIVE_FOR
            if time.time() - self.arr_ts > (ARR_EVERY if active else 60):
                try:
                    self.refresh_arr()
                except Exception as e:
                    log.warning("arr queue refresh failed: %s", e)
            try:
                self.poll()
            except Exception as e:
                with self.lock:
                    self.error = str(e)
            self.wake.wait(FAST if active else SLOW)
            self.wake.clear()

    def payload(self):
        self.touch()
        with self.lock:
            pts = list(self.ring)
            data = self.data
            out = {"enabled": bool(self.url), "config_error": self.config_error, "error": self.error,
                   "arr_errors": dict(self.arr_errors), "issues": list(self.arr_issues), "now": time.time()}
        if len(pts) > MAX_POINTS:
            step = len(pts) / MAX_POINTS
            pts = [pts[int(i * step)] for i in range(MAX_POINTS)] + [pts[-1]]
        out["speed"] = [[round(t, 1), round(v)] for t, v in pts]
        if data:
            out.update(data)
        return out
