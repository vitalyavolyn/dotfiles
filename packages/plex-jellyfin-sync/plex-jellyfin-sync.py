#!/usr/bin/env python3
import argparse
import datetime
import json
import os
import re
import sqlite3
import sys
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

TICKS_PER_MS = 10_000
OFFSET_TOLERANCE_MS = 2_000


def read_plex_token(prefs_path):
    text = open(prefs_path, encoding="utf-8").read()
    m = re.search(r'PlexOnlineToken="([^"]+)"', text)
    if not m:
        raise RuntimeError(f"PlexOnlineToken not found in {prefs_path}")
    return m.group(1)


def read_jellyfin_creds(db_path, username):
    con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        if username:
            row = con.execute("SELECT Id, Username FROM Users WHERE lower(Username) = lower(?)", (username,)).fetchone()
        else:
            row = con.execute("SELECT Id, Username FROM Users LIMIT 1").fetchone()
        if not row:
            raise RuntimeError(f"Jellyfin user {username!r} not found")
        key = con.execute("SELECT AccessToken FROM ApiKeys LIMIT 1").fetchone()
        if not key:
            raise RuntimeError("No Jellyfin API key found")
        return key[0], row[0].replace("-", ""), row[1]
    finally:
        con.close()


def plex_req(base, token, path):
    sep = "&" if "?" in path else "?"
    url = f"{base.rstrip('/')}{path}{sep}X-Plex-Token={urllib.parse.quote(token)}"
    with urllib.request.urlopen(url, timeout=30) as r:
        return r.read()


def jf_req(base, key, path, method="GET", body=None):
    headers = {"Authorization": f'MediaBrowser Token="{key}"'}
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(f"{base.rstrip('/')}{path}", data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=30) as r:
        raw = r.read().decode().strip()
        return json.loads(raw) if raw else None


def stem(path):
    return os.path.splitext(os.path.basename(path))[0].lower()


def parse_ts(val):
    if not val:
        return 0
    s = re.sub(r"\.(\d{6})\d+", r".\1", val.strip().replace("Z", "+00:00"))
    try:
        return int(datetime.datetime.fromisoformat(s).timestamp())
    except ValueError:
        return 0


def get_plex_items(base, token):
    items = []
    for sec in ET.fromstring(plex_req(base, token, "/library/sections")).findall("Directory"):
        st = sec.get("type")
        if st not in ("movie", "show"):
            continue
        q = "type=4&includeGuids=1" if st == "show" else "includeGuids=1"
        root = ET.fromstring(plex_req(base, token, f"/library/sections/{sec.get('key')}/all?{q}"))
        for v in root.findall("Video"):
            guids = {}
            for g in v.findall("Guid"):
                if "://" in g.get("id", ""):
                    k, val = g.get("id").split("://", 1)
                    guids[k.lower()] = val.strip()

            if st == "movie":
                label = f"{v.get('title')} ({v.get('year', '?')})"
                ep_key = None
            else:
                show = v.get("grandparentTitle", "?")
                sn, en = int(v.get("parentIndex") or 0), int(v.get("index") or 0)
                label = f"{show} S{sn:02d}E{en:02d} - {v.get('title')}"
                ep_key = (show.lower(), sn, en)

            vc = int(v.get("viewCount") or 0)
            items.append({
                "key": v.get("ratingKey"),
                "type": "Movie" if st == "movie" else "Episode",
                "label": label,
                "paths": [p.get("file") for p in v.findall(".//Part") if p.get("file")],
                "guids": guids,
                "ep_key": ep_key,
                "played": vc > 0,
                "count": vc,
                "ms": int(v.get("viewOffset") or 0),
                "ts": int(v.get("lastViewedAt") or 0),
            })
    return items


def index_jellyfin(base, key, uid):
    res = jf_req(base, key, f"/Users/{uid}/Items?Recursive=true&IncludeItemTypes=Movie,Episode&Fields=Path,ProviderIds,UserData")
    idx = {"total": 0, "path": {}, "stem": {}, "prov": {}, "ep": {}}
    for it in res.get("Items", []):
        idx["total"] += 1
        p = it.get("Path") or ""
        if p:
            idx["path"][p] = it
            idx["stem"][stem(p)] = it
        t = it.get("Type")
        for k, v in (it.get("ProviderIds") or {}).items():
            if v:
                idx["prov"][(t, k.lower(), str(v).strip())] = it
        if t == "Episode" and it.get("SeriesName") and it.get("ParentIndexNumber") is not None and it.get("IndexNumber") is not None:
            idx["ep"][(it["SeriesName"].lower(), int(it["ParentIndexNumber"]), int(it["IndexNumber"]))] = it
    return idx


def find_match(pitem, idx):
    for p in pitem["paths"]:
        if p in idx["path"]:
            return idx["path"][p]
    for p in pitem["paths"]:
        if stem(p) in idx["stem"]:
            return idx["stem"][stem(p)]
    for k, v in pitem["guids"].items():
        if (pitem["type"], k, v) in idx["prov"]:
            return idx["prov"][(pitem["type"], k, v)]
    if pitem["ep_key"] in idx["ep"]:
        return idx["ep"][pitem["ep_key"]]
    return None


def fmt_ms(ms):
    s = ms // 1000
    h, r = divmod(s, 3600)
    m, s = divmod(r, 60)
    return f"{h}:{m:02d}:{s:02d}" if h else f"{m}:{s:02d}"


def fmt_state(played, ms):
    if played and ms:
        return f"watched+{fmt_ms(ms)}"
    if played:
        return "watched"
    return f"resume {fmt_ms(ms)}" if ms else "unwatched"


def decide(p, j, direction):
    if p["played"] == j["played"] and abs(p["ms"] - j["ms"]) < OFFSET_TOLERANCE_MS:
        return None
    if direction == "plex-to-jellyfin":
        return "jellyfin", p["played"], max(p["count"], j["count"]) if p["played"] else 0, p["ms"], p["ts"]
    if direction == "jellyfin-to-plex":
        return "plex", j["played"], max(p["count"], j["count"]) if j["played"] else 0, j["ms"], j["ts"]

    if p["played"] != j["played"]:
        src, dst = (p, "jellyfin") if p["played"] else (j, "plex")
        return dst, True, max(p["count"], j["count"], 1), src["ms"], src["ts"]

    if bool(p["ms"]) != bool(j["ms"]):
        hi, lo, hi_dst, lo_dst = (p, j, "jellyfin", "plex") if p["ms"] else (j, p, "plex", "jellyfin")
        if lo["played"] and lo["ts"] > hi["ts"] + 5:
            return lo_dst, True, max(p["count"], j["count"], 1), 0, lo["ts"]
        return hi_dst, hi["played"], max(p["count"], j["count"]), hi["ms"], hi["ts"]

    if p["ts"] > j["ts"] or (p["ts"] == j["ts"] and p["ms"] >= j["ms"]):
        return "jellyfin", p["played"], max(p["count"], j["count"]), p["ms"], p["ts"]
    return "plex", j["played"], max(p["count"], j["count"]), j["ms"], j["ts"]


def push_jellyfin(base, key, uid, item_id, played, count, ms, ts):
    body = {
        "Played": played,
        "PlayCount": max(count, 1) if played else 0,
        "PlaybackPositionTicks": ms * TICKS_PER_MS,
    }
    if ts > 0:
        body["LastPlayedDate"] = datetime.datetime.fromtimestamp(ts, tz=datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    jf_req(base, key, f"/UserItems/{item_id}/UserData?userId={uid}", method="POST", body=body)


def push_plex(base, token, key, cur_played, played, ms):
    if played and not cur_played:
        plex_req(base, token, f"/:/scrobble?identifier=com.plexapp.plugins.library&key={key}")
    elif not played and cur_played:
        plex_req(base, token, f"/:/unscrobble?identifier=com.plexapp.plugins.library&key={key}")
    if ms > 0 or not played:
        plex_req(base, token, f"/:/progress?identifier=com.plexapp.plugins.library&key={key}&time={ms}&state=stopped")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--direction", choices=["both", "plex-to-jellyfin", "jellyfin-to-plex"], default="both")
    ap.add_argument("--plex-url", default=os.environ.get("PLEX_URL", "http://127.0.0.1:32400"))
    ap.add_argument("--plex-token", default=os.environ.get("PLEX_TOKEN"))
    ap.add_argument("--plex-prefs", default="/var/lib/plex/Plex Media Server/Preferences.xml")
    ap.add_argument("--jellyfin-url", default=os.environ.get("JELLYFIN_URL", "http://127.0.0.1:8096"))
    ap.add_argument("--jellyfin-key", default=os.environ.get("JELLYFIN_API_KEY"))
    ap.add_argument("--jellyfin-user", default=os.environ.get("JELLYFIN_USER"))
    ap.add_argument("--jellyfin-db", default="/var/lib/jellyfin/data/jellyfin.db")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    ptoken = args.plex_token or read_plex_token(args.plex_prefs)
    if args.jellyfin_key and args.jellyfin_user:
        jkey = args.jellyfin_key
        users = jf_req(args.jellyfin_url, jkey, "/Users")
        u = next((x for x in users if x["Name"].lower() == args.jellyfin_user.lower()), None)
        if not u:
            raise RuntimeError(f"Jellyfin user {args.jellyfin_user!r} not found")
        juid = u["Id"]
    else:
        jkey, juid, _ = read_jellyfin_creds(args.jellyfin_db, args.jellyfin_user)

    plex_items = get_plex_items(args.plex_url, ptoken)
    jf_idx = index_jellyfin(args.jellyfin_url, jkey, juid)

    counts = {"jellyfin": 0, "plex": 0, "ok": 0, "miss": 0}
    for p in plex_items:
        jit = find_match(p, jf_idx)
        if not jit:
            if p["played"] or p["ms"]:
                counts["miss"] += 1
                print(f"unmatched: {p['label']}", flush=True)
            continue

        ud = jit.get("UserData") or {}
        j = {
            "played": bool(ud.get("Played")),
            "count": int(ud.get("PlayCount") or 0),
            "ms": int(ud.get("PlaybackPositionTicks") or 0) // TICKS_PER_MS,
            "ts": parse_ts(ud.get("LastPlayedDate")),
        }
        if not (p["played"] or p["ms"] or j["played"] or j["ms"]):
            continue

        res = decide(p, j, args.direction)
        if not res:
            counts["ok"] += 1
            continue

        dst, played, count, ms, ts = res
        tag = "dry" if args.dry_run else "sync"
        arrow = "plex->jf" if dst == "jellyfin" else "jf->plex"
        print(f"[{tag}] {arrow} {fmt_state(played, ms):18s} {p['label']}", flush=True)

        if not args.dry_run:
            if dst == "jellyfin":
                push_jellyfin(args.jellyfin_url, jkey, juid, jit["Id"], played, count, ms, ts)
            else:
                push_plex(args.plex_url, ptoken, p["key"], p["played"], played, ms)
        counts[dst] += 1

    print(f"plex->jf={counts['jellyfin']} jf->plex={counts['plex']} synced={counts['ok']} unmatched={counts['miss']}", flush=True)


if __name__ == "__main__":
    main()
