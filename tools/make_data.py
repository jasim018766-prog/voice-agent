#!/usr/bin/env python3
"""Builds data/ from real sources. Run once; the outputs are committed.
   land:   Natural Earth 1:10m (public domain), npm package world-atlas@2 (land-10m.json)
   routes: searoute (Apache-2.0), a maritime network of real shipping lanes
Usage: python3 tools/make_data.py path/to/land-10m.json
"""
import json, math, struct, sys
import searoute
from PIL import Image, ImageDraw
from shapely.geometry import Polygon, Point, box
from shapely.ops import unary_union, nearest_points
from shapely.strtree import STRtree

topo = json.load(open(sys.argv[1]))
sc, tr = topo["transform"]["scale"], topo["transform"]["translate"]
arcs = []
for arc in topo["arcs"]:
    x = y = 0
    pts = []
    for dx, dy in arc:
        x += dx; y += dy
        pts.append((x * sc[0] + tr[0], y * sc[1] + tr[1]))
    arcs.append(pts)

def ring(ids):
    out = []
    for i in ids:
        a = arcs[i] if i >= 0 else arcs[~i][::-1]
        out.extend(a if not out else a[1:])
    return out

polys = []
for g in topo["objects"]["land"]["geometries"]:
    groups = g["arcs"] if g["type"] == "MultiPolygon" else [g["arcs"]]
    for rings in groups:
        polys.append([ring(r) for r in rings])

# --- vector coastline for the game (millidegrees) ---
rings = []
shapes = []
for p in polys:
    for k, r in enumerate(p):
        if len(r) < 4: continue
        s = Polygon(r).simplify(0.006)
        if s.is_empty or s.geom_type != "Polygon" or s.area < 2e-5: continue
        rings.append(list(s.exterior.coords))
        if k == 0: shapes.append(Polygon(r).buffer(0))
with open("data/land.bin", "wb") as f:
    f.write(struct.pack("<i", len(rings)))
    for r in rings:
        f.write(struct.pack("<i", len(r)))
        f.write(b"".join(struct.pack("<ii", round(x * 1000), round(y * 1000)) for x, y in r))
print("rings", len(rings), "points", sum(map(len, rings)))

# --- world chart image, equirectangular ---
W, H = 4096, 2048
img = Image.new("RGB", (W, H), (17, 48, 74))
d = ImageDraw.Draw(img)
px = lambda x, y: ((x + 180) / 360 * W, (90 - y) / 180 * H)
for lon in range(-180, 181, 15): d.line([px(lon, 90), px(lon, -90)], fill=(31, 66, 94))
for lat in range(-75, 90, 15): d.line([px(-180, lat), px(180, lat)], fill=(31, 66, 94))
for p in polys:
    d.polygon([px(*c) for c in p[0]], fill=(150, 139, 104), outline=(216, 204, 160))
    for hole in p[1:]: d.polygon([px(*c) for c in hole], fill=(17, 48, 74))
cd = json.load(open(sys.argv[1].replace("land-10m", "countries-50m")))
csc, ctr = cd["transform"]["scale"], cd["transform"]["translate"]
seen = {}
for g in cd["objects"]["countries"]["geometries"]:
    flat = []
    def walk(a):
        if isinstance(a, int): flat.append(a if a >= 0 else ~a)
        else:
            for b in a: walk(b)
    walk(g.get("arcs", []))
    for i in flat: seen[i] = seen.get(i, 0) + 1
for i, n in seen.items():
    if n < 2: continue  # shared arcs are land borders
    x = y = 0; pts = []
    for dx, dy in cd["arcs"][i]:
        x += dx; y += dy
        pts.append(px(x * csc[0] + ctr[0], y * csc[1] + ctr[1]))
    d.line(pts, fill=(112, 100, 74))
img.save("data/chart.png", optimize=True)

# --- ports: real coordinates, then moved to the nearest open water ---
PORTS = [
 ("chattogram", "Chattogram", "চট্টগ্রাম", "BD", 91.75, 22.20),
 ("mongla", "Mongla / Payra", "মোংলা / পায়রা", "BD", 89.55, 21.75),
 ("colombo", "Colombo", "কলম্বো", "LK", 79.84, 6.95),
 ("mumbai", "Mumbai", "মুম্বাই", "IN", 72.82, 18.93),
 ("jebelali", "Jebel Ali (Dubai)", "জেবেল আলী (দুবাই)", "AE", 55.02, 25.02),
 ("jeddah", "Jeddah", "জেদ্দা", "SA", 39.15, 21.47),
 ("singapore", "Singapore", "সিঙ্গাপুর", "SG", 103.84, 1.23),
 ("hongkong", "Hong Kong", "হংকং", "HK", 114.15, 22.28),
 ("shanghai", "Shanghai", "সাংহাই", "CN", 122.05, 31.00),
 ("busan", "Busan", "বুসান", "KR", 129.07, 35.08),
 ("yokohama", "Yokohama", "ইয়োকোহামা", "JP", 139.70, 35.43),
 ("piraeus", "Piraeus", "পিরেউস", "GR", 23.62, 37.93),
 ("rotterdam", "Rotterdam", "রটারডাম", "NL", 4.00, 51.97),
 ("hamburg", "Hamburg (Elbe)", "হামবুর্গ (এলবে)", "DE", 8.70, 53.90),
 ("newyork", "New York", "নিউ ইয়র্ক", "US", -74.03, 40.60),
 ("losangeles", "Los Angeles", "লস অ্যাঞ্জেলেস", "US", -118.24, 33.72),
 ("santos", "Santos", "সান্তোস", "BR", -46.31, -24.00),
 ("durban", "Durban", "ডারবান", "ZA", 31.05, -29.87),
 ("sydney", "Sydney", "সিডনি", "AU", 151.28, -33.84),
]
tree = STRtree(shapes)
ports = []
for pid, en, bn, cc, lon, lat in PORTS:
    area = box(lon - 0.5, lat - 0.5, lon + 0.5, lat + 0.5)
    land = unary_union([shapes[i].intersection(area) for i in tree.query(area)])
    CLEAR = 0.016  # about 1.7 km from any coast
    water = area.buffer(-0.05).difference(land.buffer(CLEAR))
    parts = list(getattr(water, "geoms", [water]))
    biggest = max(g.area for g in parts)
    water = unary_union([g for g in parts if g.area > biggest * 0.25])
    p = Point(lon, lat)
    q = p if water.contains(p) else nearest_points(water, p)[0]
    ports.append(dict(id=pid, en=en, bn=bn, cc=cc, lon=round(q.x, 4), lat=round(q.y, 4)))
    print(pid, round(q.x, 3), round(q.y, 3), "moved %.0f km" % (p.distance(q) * 111))

# --- routes between every pair ---
def nm(a, b):
    la1, la2 = math.radians(a[1]), math.radians(b[1])
    dl = math.radians((b[0] - a[0] + 540) % 360 - 180)
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin(dl / 2) ** 2
    return 2 * 3440.065 * math.asin(math.sqrt(h))

routes = {}
for i, a in enumerate(ports):
    for b in ports[i + 1:]:
        r = searoute.searoute([a["lon"], a["lat"]], [b["lon"], b["lat"]])
        pts = [[a["lon"], a["lat"]]]
        for c in r.geometry["coordinates"]:
            c = [round((c[0] + 540) % 360 - 180, 4), round(c[1], 4)]
            if nm(pts[-1], c) > 0.3: pts.append(c)
        end = [b["lon"], b["lat"]]
        # drop lane nodes that overshoot the berth
        while len(pts) > 2 and nm(pts[-1], end) < 1.5: pts.pop()
        pts.append(end)
        routes[a["id"] + ">" + b["id"]] = pts
json.dump(dict(ports=ports, routes=routes), open("data/ports.json", "w"), ensure_ascii=False, separators=(",", ":"))
for k in ("chattogram>rotterdam", "chattogram>singapore", "chattogram>colombo", "shanghai>losangeles"):
    k2 = k if k in routes else ">".join(k.split(">")[::-1])
    p = routes[k2]
    print(k, len(p), round(sum(map(nm, p, p[1:]))), "NM")
