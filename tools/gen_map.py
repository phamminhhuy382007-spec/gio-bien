"""Generates data/map.json (GDD 4.1). Run: python tools/gen_map.py
32x32 tiles, 4 m each. Tile legend:
  .  grass        =  road        p  paving / plaza    ,  sand
  D  wooden pier  W  water       B  building          L  empty lot (walkable)
  T  tree (blocked)
Buildings: {id, kind, district, x, y, w, h, door:[x,y], floors, name:{vi,en}, ref:{type,id}}
"""
import json
import os

N = 32
grid = [["." for _ in range(N)] for _ in range(N)]


def fill(x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            grid[y][x] = ch


# Harbor: promenade, sand, water, pier
fill(0, 26, 31, 27, ",")
fill(0, 28, 31, 31, "W")
fill(4, 28, 5, 30, "D")
fill(16, 24, 23, 25, "p")  # festival ground
# Roads
for x in range(N):
    grid[10][x] = "="
    grid[16][x] = "="
    grid[23][x] = "="
for y in range(0, 24):
    grid[y][7] = "="
    grid[y][15] = "="
    grid[y][24] = "="
for y in range(23, 28):
    grid[y][15] = "="
# Old Market plaza
fill(16, 19, 23, 20, "p")

DISTRICTS = [
    {"id": "school", "rect": [0, 0, 14, 9]},
    {"id": "new_street", "rect": [15, 0, 31, 9]},
    {"id": "residential", "rect": [0, 10, 14, 22]},
    {"id": "old_market", "rect": [15, 10, 31, 22]},
    {"id": "harbor", "rect": [0, 23, 31, 31]},
]

buildings = []


def b(id_, kind, district, x, y, w, h, door, floors, vi, en, ref=None):
    buildings.append({"id": id_, "kind": kind, "district": district, "x": x, "y": y, "w": w, "h": h,
                      "door": list(door), "floors": floors, "name": {"vi": vi, "en": en},
                      "ref": ref or {"type": "none", "id": ""}})


# School Quarter
b("b_high_school", "school", "school", 1, 1, 5, 3, (3, 4), 2, "Trường cấp 3", "High school")
b("b_college", "school", "school", 9, 1, 5, 3, (11, 4), 3, "Trường cao đẳng", "College")
b("b_dorm", "house", "school", 1, 6, 4, 3, (2, 9), 3, "Ký túc xá", "Dormitory")
b("b_may", "rival", "school", 9, 7, 2, 2, (10, 9), 1, "Trà Sữa Mây", "Cloud Milk Tea", {"type": "competitor", "id": "may"})
b("b_house_s1", "house", "school", 12, 6, 2, 2, (12, 8), 1, "Nhà dân", "House")
# New Street
b("b_bank", "bank", "new_street", 17, 1, 3, 3, (18, 4), 2, "Ngân hàng", "Bank", {"type": "npc", "id": "anh_quang"})
b("b_hailong", "office", "new_street", 20, 1, 3, 3, (21, 4), 3, "Văn phòng Hải Long", "Hai Long office", {"type": "npc", "id": "ong_duc"})
b("b_consult", "office", "new_street", 17, 6, 2, 2, (17, 8), 2, "Văn phòng tư vấn thị trường", "Market research office", {"type": "service", "id": "report"})
b("b_corner", "rival", "new_street", 20, 6, 3, 3, (21, 9), 2, "The Corner", "The Corner", {"type": "competitor", "id": "corner"})
b("b_office_1", "office", "new_street", 26, 1, 5, 3, (28, 4), 4, "Tòa văn phòng", "Office tower")
b("b_office_2", "office", "new_street", 26, 6, 2, 3, (26, 9), 3, "Văn phòng", "Offices")
b("b_office_3", "office", "new_street", 29, 6, 2, 3, (29, 9), 2, "Văn phòng", "Offices")
# Residential
for i, (x, y) in enumerate([(1, 12), (4, 12), (12, 12), (1, 18), (4, 18), (1, 20), (4, 20)]):
    door = (x, y + 2) if y + 2 <= 22 else (x, y - 1)
    b("b_house_r%d" % (i + 1), "house", "residential", x, y, 2, 2, door, 1 + (i % 2), "Nhà dân", "House")
# the two lower rows of houses: one row faces the road above, the other the road below
for h in buildings:
    if h["id"] in ("b_house_r4", "b_house_r5"):
        h["y"] = 17
        h["door"] = [h["x"], 16]
    if h["id"] in ("b_house_r6", "b_house_r7"):
        h["door"] = [h["x"], 22]
# Old Market
b("b_town_hall", "civic", "old_market", 17, 11, 4, 3, (18, 14), 2, "Ủy ban thị trấn", "Town hall", {"type": "service", "id": "town_hall"})
b("b_tiem_banh", "vendor", "old_market", 25, 11, 2, 2, (25, 13), 1, "Tiệm bánh cô Ba", "Auntie Ba's Bakery", {"type": "shop", "id": "tiem_banh"})
b("b_tap_hoa", "vendor", "old_market", 28, 11, 3, 2, (29, 13), 1, "Tạp hóa bác Tư", "Uncle Tu's Grocery", {"type": "shop", "id": "tap_hoa"})
b("b_pho", "vendor", "old_market", 25, 14, 2, 2, (25, 13), 1, "Phở chú Lâm", "Uncle Lam's Phở", {"type": "shop", "id": "pho"})
b("b_hoa", "vendor", "old_market", 28, 14, 2, 2, (28, 13), 1, "Tiệm hoa chị Hồng", "Hong's Flowers", {"type": "shop", "id": "hoa"})
b("b_sua_xe", "vendor", "old_market", 30, 14, 2, 2, (30, 13), 1, "Sửa xe anh Phát", "Phat's Repairs", {"type": "shop", "id": "sua_xe"})
b("b_quan_gio", "player", "old_market", 16, 17, 3, 2, (17, 19), 1, "Quán Gió", "Quán Gió", {"type": "player", "id": "player"})
b("b_song", "rival", "old_market", 20, 17, 3, 2, (21, 19), 1, "Cà Phê Sóng", "Wave Coffee", {"type": "competitor", "id": "song"})
b("b_sach", "vendor", "old_market", 16, 21, 2, 2, (16, 20), 1, "Tiệm sách ông Thiện", "Mr Thien's Books", {"type": "shop", "id": "sach"})
b("b_may_tailor", "vendor", "old_market", 18, 21, 2, 2, (18, 20), 1, "Tiệm may cô Loan", "Loan's Tailor", {"type": "shop", "id": "may"})
b("b_do_bien", "vendor", "old_market", 20, 21, 2, 2, (20, 20), 1, "Đồ biển anh Hải", "Hai's Beach Shop", {"type": "shop", "id": "do_bien"})
b("b_ca", "vendor", "old_market", 22, 21, 2, 2, (22, 20), 1, "Sạp cá dì Mười", "Aunt Muoi's Fish Stall", {"type": "shop", "id": "ca"})
for i, (x, y) in enumerate([(25, 17), (28, 17), (25, 20), (28, 20)]):
    b("b_house_m%d" % (i + 1), "house", "old_market", x, y, 2 if i < 3 else 3, 2, (x, y - 1 if y == 17 else y + 2), 2,
      "Nhà phố", "Townhouse")
# Harbor
b("b_boat_shed", "shed", "harbor", 8, 24, 3, 2, (9, 26), 1, "Nhà thuyền", "Boat shed")
b("b_guesthouse", "guesthouse", "harbor", 25, 24, 3, 2, (26, 26), 2, "Nhà nghỉ", "Guesthouse")

for h in buildings:
    fill(h["x"], h["y"], h["x"] + h["w"] - 1, h["y"] + h["h"] - 1, "B")

# Empty lots (GDD 4.1: 3 lots)
lots = [
    {"id": "lot_market", "district": "old_market", "x": 22, "y": 11, "w": 2, "h": 2},
    {"id": "lot_residential", "district": "residential", "x": 9, "y": 12, "w": 2, "h": 2},
    {"id": "lot_harbor", "district": "harbor", "x": 12, "y": 24, "w": 2, "h": 2},
]
for l in lots:
    fill(l["x"], l["y"], l["x"] + l["w"] - 1, l["y"] + l["h"] - 1, "L")

# Park trees (residential), scattered trees
trees = [(9, 18), (13, 18), (9, 21), (13, 21), (11, 17), (2, 3), (12, 5), (6, 1), (31, 5), (0, 14), (6, 14),
         (3, 26), (10, 27), (21, 27), (30, 26), (19, 13), (31, 21)]
for x, y in trees:
    if grid[y][x] in ".,":
        grid[y][x] = "T"

observation_points = [
    {"id": "obs_school_1", "district": "school", "x": 4, "y": 5},
    {"id": "obs_school_2", "district": "school", "x": 13, "y": 9},
    {"id": "obs_new_1", "district": "new_street", "x": 19, "y": 5},
    {"id": "obs_new_2", "district": "new_street", "x": 28, "y": 5},
    {"id": "obs_res_1", "district": "residential", "x": 3, "y": 15},
    {"id": "obs_res_2", "district": "residential", "x": 11, "y": 20},
    {"id": "obs_market_1", "district": "old_market", "x": 21, "y": 15},
    {"id": "obs_market_2", "district": "old_market", "x": 27, "y": 19},
    {"id": "obs_harbor_1", "district": "harbor", "x": 2, "y": 25},
    {"id": "obs_harbor_2", "district": "harbor", "x": 29, "y": 25},
]
props = {
    "bulletin_board": [21, 14],
    "boats": [[8, 29], [14, 30], [20, 29], [27, 30]],
    "benches": [[10, 19], [12, 20], [18, 24], [22, 25]],
}
# Named NPC spots (stand near a door or a landmark)
npc_spots = {
    "chu_nam": [5, 27], "co_hanh": [21, 19], "tuan": [10, 9], "chi_vy": [21, 9], "ong_duc": [21, 4],
    "ong_bao": [18, 14], "ba_lan": [19, 14], "thay_minh": [3, 4], "chi_thu": [17, 26], "anh_khoi": [20, 14],
    "anh_quang": [18, 4], "co_ba": [26, 13], "bac_tu": [30, 13], "chu_lam": [24, 15], "chi_hong": [29, 13],
    "anh_phat": [31, 13], "ong_thien": [17, 20], "co_loan": [19, 20], "anh_hai": [20, 19], "di_muoi": [23, 20],
}
spawn = [17, 20]

tiles = ["".join(r) for r in grid]

# ---- validation ----
walkable = set(".=p,DL")
errors = []
for h in buildings:
    dx, dy = h["door"]
    if tiles[dy][dx] not in walkable:
        errors.append("%s door %s not walkable (%s)" % (h["id"], h["door"], tiles[dy][dx]))
    adj = False
    for x in range(h["x"], h["x"] + h["w"]):
        for y in range(h["y"], h["y"] + h["h"]):
            if abs(x - dx) + abs(y - dy) == 1:
                adj = True
    if not adj:
        errors.append("%s door %s not next to the building" % (h["id"], h["door"]))
for o in observation_points:
    if tiles[o["y"]][o["x"]] not in walkable:
        errors.append("obs %s not walkable" % o["id"])
for k, (x, y) in npc_spots.items():
    if tiles[y][x] not in walkable:
        errors.append("npc %s spot not walkable (%s)" % (k, tiles[y][x]))
# connectivity: all walkable tiles reachable from spawn
from collections import deque
seen = {tuple(spawn)}
q = deque([tuple(spawn)])
while q:
    x, y = q.popleft()
    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
        if 0 <= nx < N and 0 <= ny < N and (nx, ny) not in seen and tiles[ny][nx] in walkable:
            seen.add((nx, ny))
            q.append((nx, ny))
total = sum(1 for y in range(N) for x in range(N) if tiles[y][x] in walkable)
if len(seen) != total:
    errors.append("unreachable walkable tiles: %d" % (total - len(seen)))
if errors:
    raise SystemExit("\n".join(errors))

data = {
    "size": N, "tile_m": 4.0,
    "legend": {".": "grass", "=": "road", "p": "paving", ",": "sand", "D": "pier", "W": "water", "B": "building",
               "L": "lot", "T": "tree"},
    "walkable": sorted(walkable),
    "tiles": tiles,
    "districts": DISTRICTS,
    "buildings": buildings,
    "lots": lots,
    "observation_points": observation_points,
    "props": props,
    "npc_spots": npc_spots,
    "player_spawn": spawn,
}
out = os.path.join(os.path.dirname(__file__), "..", "data", "map.json")
with open(out, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=1)
print("\n".join(tiles))
print("buildings:", len(buildings), "walkable:", total)
