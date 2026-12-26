extends RefCounted
# Trades: the non-combat skills. Gather raw materials out in the world, then
# work them at a station in town into gear. Pure data, like sim/skills.gd.

const MAX_LEVEL: int = 20
const ORDER: Array = ["woodcutting", "mining", "skinning", "smithing", "leatherworking", "carving"]
const TRADES: Dictionary = {
	"woodcutting": {"name": "Woodcutting", "text": "Chop trees in the Hollow Grove for logs"},
	"mining": {"name": "Mining", "text": "Mine ore veins at the Old Quarry"},
	"skinning": {"name": "Skinning", "text": "Take hides from the cows of Greenfold Pasture"},
	"smithing": {"name": "Smithing", "text": "Smelt bars and forge arms at the forge"},
	"leatherworking": {"name": "Leatherworking", "text": "Tan hides and stitch armour at the tanning rack"},
	"carving": {"name": "Carving", "text": "Carve focuses and bows at the carving bench"},
}

const MAT_ORDER: Array = ["logs", "ore", "hide", "bar", "leather"]
const MATERIALS: Dictionary = {
	"logs": {"name": "Logs", "color": Color(0.72, 0.5, 0.28)},
	"ore": {"name": "Ore", "color": Color(0.85, 0.55, 0.35)},
	"hide": {"name": "Hide", "color": Color(0.8, 0.7, 0.55)},
	"bar": {"name": "Bars", "color": Color(0.75, 0.8, 0.9)},
	"leather": {"name": "Leather", "color": Color(0.62, 0.4, 0.22)},
}

# Places outside town where you gather. "node" is what grows there.
const SITES: Array = [
	{"id": "grove", "name": "Hollow Grove", "pos": Vector2(-2360.0, 0.0), "radius": 270.0, "node": "tree", "count": 11},
	{"id": "quarry", "name": "Old Quarry", "pos": Vector2(-468.6, 3061.3), "radius": 240.0, "node": "ore", "count": 8},
]
# What each kind of node gives, how many times before it is used up, and how
# long it takes to come back.
const NODES: Dictionary = {
	"tree": {"name": "Tree", "verb": "Chop", "trade": "woodcutting", "gives": "logs", "charges": 4, "respawn": 18.0, "radius": 20.0, "xp": 9},
	"ore": {"name": "Ore Vein", "verb": "Mine", "trade": "mining", "gives": "ore", "charges": 3, "respawn": 22.0, "radius": 34.0, "xp": 10},
}
const GATHER_TIME: float = 2.2
const GATHER_RANGE: float = 62.0
const SKIN_XP: int = 7

# Work stations in town. Stand next to one and press F.
const STATIONS: Array = [
	{"id": "forge", "name": "Forge", "trade": "smithing", "pos": Vector2(-552.0, 216.0), "radius": 34.0},
	{"id": "tannery", "name": "Tanning Rack", "trade": "leatherworking", "pos": Vector2(330.0, 560.0), "radius": 26.0},
	{"id": "bench", "name": "Carving Bench", "trade": "carving", "pos": Vector2(-96.0, 480.0), "radius": 28.0},
]
const STATION_RANGE: float = 105.0

# What each station can make. "makes" is a material; "slot" is a piece of gear
# whose quality depends on your level in that trade.
const RECIPES: Dictionary = {
	"forge": [
		{"name": "Smelt Bar", "needs": {"ore": 2}, "makes": "bar", "xp": 8},
		{"name": "Forge Weapon", "needs": {"bar": 3, "logs": 1}, "slot": "Weapon", "xp": 30},
		{"name": "Forge Plate Armour", "needs": {"bar": 4, "leather": 1}, "slot": "Armour", "xp": 36},
		{"name": "Forge Trinket", "needs": {"bar": 2}, "slot": "Trinket", "xp": 20},
	],
	"tannery": [
		{"name": "Tan Hide", "needs": {"hide": 1}, "makes": "leather", "xp": 6},
		{"name": "Stitch Leather Armour", "needs": {"leather": 4}, "slot": "Armour", "xp": 30},
	],
	"bench": [
		{"name": "Carve Focus", "needs": {"logs": 3}, "slot": "Focus", "xp": 24},
		{"name": "Carve Weapon", "needs": {"logs": 4, "leather": 1}, "slot": "Weapon", "xp": 30},
	],
}

# The north coast. New characters wash up on the shore; everything north of
# BEACH_Y is sand, and the sea starts at WATER_Y.
const SHORE: Dictionary = {"name": "Driftwood Shore", "pos": Vector2(-6425.4, -27904.4)}
const BEACH_Y: float = -27744.4
const WATER_Y: float = -27984.4
const WADE_DEPTH: float = 45.0
# Extra named points that roads can run between.
const PLACES: Dictionary = {"shore": Vector2(-6425.4, -27814.4), "north_fork": Vector2(216.5, -1183.6)}

# The Lantern River: rises at a spring south-east of town, fills the pond,
# runs up the east side of town past the watermill and out to the sea.
# Listed from source to mouth. You can only cross at the bridges.
const RIVER: Array = [
	Vector2(600, 470),
	Vector2(640, 300),
	Vector2(640, 60),
	Vector2(612, -60),
	Vector2(602, -120),
	Vector2(590, -200),
	Vector2(600, -420),
	Vector2(596, -503),
	Vector2(640.0, -900.0),
	Vector2(900.0, -1500.0),
	Vector2(1585.5, -2327.3),
	Vector2(2986.1, -5474.5),
	Vector2(5300.1, -10192.5),
	Vector2(6185.1, -14689.6),
	Vector2(7430.2, -26096.4),
	Vector2(7730.2, -29484.4),
]
const RIVER_HALF: float = 36.0
# Bridge centres, and the direction each one runs.
const BRIDGES: Array = [
	[Vector2(602.0, -120.0), Vector2(0.98, -0.196)],
	[Vector2(596.0, -503.0), Vector2(0.764, -0.645)],
]
const BRIDGE_GAP: float = 76.0

# More rivers out in the wilds: [name, points from source to mouth]. They end
# in the sea, in a lake, or in the Lantern River. Every road gets a bridge where
# it crosses one, and there are stepping-stone fords in between (world.gd works
# both out), so a river is something to find a way over, never a wall.
const MORE_RIVERS: Array = [
	["Greywater", [Vector2(-12800.0, 4200.0), Vector2(-12200.0, 1500.0), Vector2(-11700.0, -1500.0), Vector2(-11900.0, -4500.0), Vector2(-12300.0, -8700.0), Vector2(-12900.0, -12500.0), Vector2(-11800.0, -16500.0), Vector2(-10300.0, -20500.0), Vector2(-9400.0, -24500.0), Vector2(-9200.0, -27000.0), Vector2(-9100.0, -29484.0)]],
	["Amberrun", [Vector2(22500.0, -12800.0), Vector2(19500.0, -11800.0), Vector2(16800.0, -12300.0), Vector2(14000.0, -11600.0), Vector2(11500.0, -12100.0), Vector2(9000.0, -11300.0), Vector2(7000.0, -11500.0), Vector2(5638.1, -11260.2)]],
	["Mirewater", [Vector2(16500.0, 21500.0), Vector2(13000.0, 19300.0), Vector2(9800.0, 19000.0), Vector2(6800.0, 17300.0), Vector2(3400.0, 17400.0), Vector2(600.0, 16400.0), Vector2(-2400.0, 17300.0), Vector2(-5000.0, 17600.0)]],
]
# How far apart the fords are along a river.
const FORD_EVERY: float = 2600.0

# Ponds: water you cannot walk on. [name, centre, radius].
const PONDS: Array = [
	["Lantern Pond", Vector2(640.0, 180.0), 135.0],
	["Stillmere", Vector2(-5000.0, 17600.0), 430.0],
	["Mirror Tarn", Vector2(-1500.0, -18500.0), 300.0],
	["Blackwater Pools", Vector2(-22500.0, -3500.0), 230.0],
	["Blackwater Pools", Vector2(-21900.0, -2850.0), 150.0],
	["Blackwater Pools", Vector2(-23150.0, -2950.0), 170.0],
]

# Fenced-off bits of town you cannot walk through: [centre, radius].
const TOWN_BLOCKS: Array = [
	[Vector2(470.0, 40.0), 78.0],
]


static func xp_needed(level: int) -> int:
	return 20 + 14 * (level - 1)


# Crafted gear gets better as the trade levels: Worn, Fine, Runed, Heartwood.
static func craft_rarity(level: int) -> int:
	return clampi(int(level / 4.0), 0, 3)


static func gather_time(level: int) -> float:
	return GATHER_TIME / (1.0 + 0.06 * float(level - 1))


static func needs_text(needs: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key in needs.keys():
		parts.append(str(needs[key]) + " " + str(MATERIALS[key]["name"]))
	return ",  ".join(parts)


# The river as evenly spaced points along a smooth curve through RIVER.
static func river_points() -> Array:
	return curve_points(RIVER)


# Any listed line as evenly spaced points along a smooth curve through it.
static func curve_points(line: Array) -> Array:
	var out: Array = []
	var count: int = line.size()
	for i in range(count - 1):
		var p0: Vector2 = line[maxi(0, i - 1)]
		var p1: Vector2 = line[i]
		var p2: Vector2 = line[i + 1]
		var p3: Vector2 = line[mini(count - 1, i + 2)]
		var steps: int = maxi(1, int(p1.distance_to(p2) / 30.0))
		for j in range(steps):
			var t: float = float(j) / float(steps)
			# Catmull-Rom: passes through every listed point with no corners.
			var a: Vector2 = p1 * 2.0
			var b: Vector2 = (p2 - p0) * t
			var c: Vector2 = (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * t * t
			var d: Vector2 = (p1 * 3.0 - p0 - p2 * 3.0 + p3) * t * t * t
			out.append((a + b + c + d) * 0.5)
	out.append(line[count - 1])
	return out


# Mountain ridges: lines of rock you cannot walk through. Roads, rivers, camps
# and landmarks cut passes through them, so crossing means finding the way.
const RIDGES: Array = [
	[Vector2(-14000.0, -6000.0), Vector2(-9000.0, -11000.0), Vector2(-3000.0, -13500.0), Vector2(3500.0, -12500.0)],
	[Vector2(12000.0, -14000.0), Vector2(15500.0, -7000.0), Vector2(14000.0, 1000.0)],
	[Vector2(9000.0, 9000.0), Vector2(15000.0, 13000.0), Vector2(20000.0, 11000.0)],
	[Vector2(-6000.0, 9000.0), Vector2(-12000.0, 14000.0), Vector2(-10000.0, 21000.0)],
	[Vector2(-17000.0, -3000.0), Vector2(-20000.0, 4000.0), Vector2(-16500.0, 9500.0)],
	[Vector2(15000.0, -20000.0), Vector2(19000.0, -16000.0), Vector2(24000.0, -16500.0)],
	[Vector2(-3000.0, 4200.0), Vector2(1500.0, 5600.0), Vector2(5200.0, 4300.0)],
]
