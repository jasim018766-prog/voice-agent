#!/usr/bin/env python3
"""Builds data/dhaka.json from OpenStreetMap (Overpass API).

Corridor: Mohakhali -> Farmgate -> Karwan Bazar -> Shahbag (Dhaka).
Output (metres, local plane; x = east, z = south so north is -z in Godot):
  route   [[x,z],...]               the bus route along real roads
  stops   [{name, s, x, z}]         bus stops, s = distance along the route
  roads   [{k, w, m, n, p}]         k class p/s/t/r/v, w width, m marking mode, p polyline
  bld     [{h, p}]                  building footprints with height
Map data (c) OpenStreetMap contributors, ODbL.
"""
import heapq
import json
import math
import os
import sys
import time
import urllib.parse
import urllib.request

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/dhaka.json"
MIRRORS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]
WAYPOINTS = [  # name, lat, lon (approximate; snapped to the nearest road node)
    ("মহাখালী", 23.7783, 90.4052),
    ("ফার্মগেট", 23.7588, 90.3891),
    ("কারওয়ান বাজার", 23.7510, 90.3932),
    ("শাহবাগ", 23.7386, 90.3958),
]
S, W, N, E = 23.728, 90.376, 23.786, 90.416
LAT0 = (S + N) / 2
LON0 = (W + E) / 2
KX = 111320.0 * math.cos(math.radians(LAT0))
KZ = 110574.0


def proj(lat, lon):
    return ((lon - LON0) * KX, -(lat - LAT0) * KZ)


def overpass(q):
    last = None
    for attempt in range(3):
        for m in MIRRORS:
            try:
                req = urllib.request.Request(
                    m,
                    data=urllib.parse.urlencode({"data": q}).encode(),
                    headers={"User-Agent": "bd-bus-sim-build/1.0"},
                )
                with urllib.request.urlopen(req, timeout=300) as r:
                    d = json.load(r)
                print("overpass ok", m, len(d.get("elements", [])), "elements", flush=True)
                return d["elements"]
            except Exception as e:  # noqa: BLE001
                last = e
                print("overpass fail", m, e, file=sys.stderr, flush=True)
                time.sleep(8)
    raise SystemExit("overpass failed: %s" % last)


def way_pts(w):
    return [proj(g["lat"], g["lon"]) for g in w.get("geometry", [])]


def plen(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


MAIN = "motorway|trunk|primary|secondary|tertiary|motorway_link|trunk_link|primary_link|secondary_link|tertiary_link"
KIND = {
    "motorway": "p", "trunk": "p", "primary": "p", "motorway_link": "p", "trunk_link": "p", "primary_link": "p",
    "secondary": "s", "secondary_link": "s",
    "tertiary": "t", "tertiary_link": "t",
    "residential": "r", "unclassified": "r", "living_street": "r", "road": "r",
    "service": "v",
}
BASE_W = {"p": 14.0, "s": 11.0, "t": 8.5, "r": 6.0, "v": 4.0}
COST = {"p": 1.0, "s": 1.1, "t": 1.35}


def too_high(tags, length):
    """Long flyovers and tunnels cannot be drawn on a flat ground plane."""
    if tags.get("tunnel") in ("yes", "building_passage", "culvert"):
        return True
    if tags.get("bridge") and tags.get("bridge") != "no" and length > 120:
        return True
    try:
        if float(tags.get("layer", "0")) >= 1 and length > 120:
            return True
    except ValueError:
        pass
    return False


def road_width(tags, kind):
    oneway = tags.get("oneway") in ("yes", "true", "1", "-1") or tags.get("junction") == "roundabout"
    try:
        lanes = int(float(tags.get("lanes", "0")))
    except ValueError:
        lanes = 0
    if lanes > 0:
        w = lanes * 3.3 + (0 if oneway else 0.6)
    elif oneway:
        w = BASE_W[kind] * 0.6
    else:
        w = BASE_W[kind]
    return max(3.2, min(w, 24.0))


def mark_mode(kind, w, tags):
    if kind == "p" and tags.get("oneway") not in ("yes", "true", "1", "-1"):
        return 3
    if kind in ("p", "s", "t"):
        return 2
    return 0 if kind == "v" else 1 if w >= 6.5 else 0


# --- 1. main roads in the corridor (graph for routing) -------------------------------
q1 = '[out:json][timeout:240];way["highway"~"^(%s)$"](%f,%f,%f,%f);out geom tags;' % (MAIN, S, W, N, E)
ways = overpass(q1)

nodes = {}
adj = {}


def add_edge(a, b, w):
    adj.setdefault(a, []).append((b, w))


for oneway_mode in (True, False):  # second pass ignores one-way rules if no route was found
    nodes.clear()
    adj.clear()
    for w in ways:
        tags = w.get("tags", {})
        kind = KIND.get(tags.get("highway", ""))
        pts = way_pts(w)
        # Shared nodes have identical coordinates, so the rounded position serves as the node id.
        ids = [(round(g["lat"], 7), round(g["lon"], 7)) for g in w.get("geometry", [])]
        if not kind or kind not in COST or len(ids) != len(pts) or len(ids) < 2:
            continue
        if too_high(tags, plen(pts)):
            continue
        ow = 0
        if oneway_mode:
            v = tags.get("oneway", "")
            if v in ("yes", "true", "1") or tags.get("junction") == "roundabout":
                ow = 1
            elif v == "-1":
                ow = -1
        for i in range(len(ids) - 1):
            a, b = ids[i], ids[i + 1]
            nodes[a] = pts[i]
            nodes[b] = pts[i + 1]
            d = math.dist(pts[i], pts[i + 1]) * COST[kind]
            if ow >= 0:
                add_edge(a, b, d)
            if ow <= 0:
                add_edge(b, a, d)

    def nearest(p):
        best, bid = 1e18, None
        for nid, q in nodes.items():
            if nid not in adj:
                continue
            d = (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2
            if d < best:
                best, bid = d, nid
        return bid

    def dijkstra(a, b):
        dist = {a: 0.0}
        prev = {}
        pq = [(0.0, a)]
        while pq:
            d, u = heapq.heappop(pq)
            if u == b:
                break
            if d > dist.get(u, 1e18):
                continue
            for v, w in adj.get(u, []):
                nd = d + w
                if nd < dist.get(v, 1e18):
                    dist[v] = nd
                    prev[v] = u
                    heapq.heappush(pq, (nd, v))
        if b not in dist:
            return None
        path = [b]
        while path[-1] != a:
            path.append(prev[path[-1]])
        return path[::-1]

    print("graph: %d nodes, %d with edges (oneway=%s)" % (len(nodes), len(adj), oneway_mode))
    snapped = [nearest(proj(la, lo)) for _, la, lo in WAYPOINTS]
    if None in snapped:
        raise SystemExit("no road graph could be built from the Overpass answer")
    full, stop_at = [], []
    ok = True
    for i in range(len(snapped) - 1):
        p = dijkstra(snapped[i], snapped[i + 1])
        if not p:
            print("no path %s -> %s (oneway=%s)" % (WAYPOINTS[i][0], WAYPOINTS[i + 1][0], oneway_mode))
            ok = False
            break
        if full:
            p = p[1:]
        full += p
        stop_at.append(len(full) - 1)
    if ok:
        break
if not ok:
    raise SystemExit("could not route between the waypoints")

route = [nodes[n] for n in full]
# stop 0 is the first node
stop_idx = [0] + stop_at
dedup, idx_map = [], {}
for i, p in enumerate(route):
    if not dedup or math.dist(dedup[-1], p) > 0.5:
        dedup.append(p)
    idx_map[i] = len(dedup) - 1
route = dedup
cum = [0.0]
for i in range(1, len(route)):
    cum.append(cum[-1] + math.dist(route[i - 1], route[i]))
stops = []
for (name, _, _), si in zip(WAYPOINTS, stop_idx):
    j = idx_map[si]
    stops.append({"name": name, "s": round(cum[j], 1), "x": round(route[j][0], 1), "z": round(route[j][1], 1)})
print("route %.0f m, %d points, stops %s" % (cum[-1], len(route), [(s["name"], s["s"]) for s in stops]))

# --- 2. helpers: distance to the route ----------------------------------------------
CELL = 100.0
grid = {}
step = 25.0
samples = []
for i in range(len(route) - 1):
    a, b = route[i], route[i + 1]
    n = max(1, int(math.dist(a, b) / step))
    for k in range(n):
        t = k / n
        samples.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
samples.append(route[-1])
for p in samples:
    grid.setdefault((int(p[0] // CELL), int(p[1] // CELL)), []).append(p)


def route_dist(p, limit):
    r = int(limit // CELL) + 1
    cx, cz = int(p[0] // CELL), int(p[1] // CELL)
    best = 1e18
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            for q in grid.get((cx + dx, cz + dz), ()):
                d = (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2
                if d < best:
                    best = d
    return math.sqrt(best)


def r1(p):
    return [round(p[0], 1), round(p[1], 1)]


roads = []


def add_road(w, limit):
    tags = w.get("tags", {})
    kind = KIND.get(tags.get("highway", ""))
    pts = way_pts(w)
    if not kind or len(pts) < 2 or too_high(tags, plen(pts)):
        return
    if min(route_dist(p, limit) for p in pts[:: max(1, len(pts) // 6)] + [pts[-1]]) > limit:
        return
    wd = road_width(tags, kind)
    roads.append({"k": kind, "w": round(wd, 1), "m": mark_mode(kind, wd, tags),
                  "n": tags.get("name:bn") or tags.get("name", ""), "p": [r1(p) for p in pts]})


for w in ways:
    add_road(w, 320.0)

# --- 3. minor roads and buildings near the route ----------------------------------------
poly = []
for p in samples[:: 3]:
    lat = LAT0 - p[1] / KZ
    lon = LON0 + p[0] / KX
    poly.append("%.5f,%.5f" % (lat, lon))
around = ",".join(poly)
q2 = '[out:json][timeout:240];way["highway"~"^(unclassified|residential|service|living_street|road)$"](around:230,%s);out geom tags;' % around
for w in overpass(q2):
    add_road(w, 230.0)

q3 = '[out:json][timeout:240];way["building"](around:105,%s);out geom tags;' % around
bld = []
for w in overpass(q3):
    pts = way_pts(w)
    if len(pts) < 4:
        continue
    if pts[0] == pts[-1]:
        pts = pts[:-1]
    area = 0.0
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        area += a[0] * b[1] - b[0] * a[1]
    area = abs(area) / 2
    if area < 6:
        continue
    tags = w.get("tags", {})
    h = 0.0
    try:
        h = float(str(tags.get("height", "")).replace("m", "").strip())
    except ValueError:
        pass
    if h <= 0:
        try:
            h = float(tags.get("building:levels", "0")) * 3.2 + 1.0
        except ValueError:
            h = 0.0
    if h <= 0:
        seed = abs(math.sin(pts[0][0] * 12.9898 + pts[0][1] * 78.233) * 43758.5453) % 1.0
        if area < 45:
            h = 3.0 + seed * 1.5  # tin-roof sheds
        elif area > 900:
            h = 14.0 + seed * 26.0
        else:
            h = 8.0 + seed * seed * 28.0
    bld.append((route_dist(pts[0], 200), {"h": round(min(h, 90.0), 1), "p": [r1(p) for p in pts]}))
bld.sort(key=lambda t: t[0])
bld = [b for _, b in bld[:11000]]

os.makedirs(os.path.dirname(OUT) or ".", exist_ok=True)
with open(OUT, "w") as f:
    json.dump({"origin": [LAT0, LON0], "len": round(cum[-1], 1),
               "route": [r1(p) for p in route], "stops": stops, "roads": roads, "bld": bld,
               "credit": "Map data (c) OpenStreetMap contributors, ODbL"},
              f, separators=(",", ":"), ensure_ascii=False)
print("wrote %s: %d roads, %d buildings, %.1f MB" % (OUT, len(roads), len(bld), os.path.getsize(OUT) / 1e6))
