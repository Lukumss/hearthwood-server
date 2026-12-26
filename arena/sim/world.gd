extends RefCounted
# Heartwood combat simulation.
#
# This file knows nothing about the screen, the keyboard or Godot nodes.
# It takes a command ("move this way, aim here, these buttons are down"),
# advances the fight by one tick, and records what happened in `events`.
# That is exactly what a game server does, so this file moves to the
# server later without a rewrite.

const Skills = preload("res://sim/skills.gd")
const Trades = preload("res://sim/trades.gd")
const Pets = preload("res://sim/pets.gd")

const TEAM_PLAYER: int = 0
const TEAM_ENEMY: int = 1

const DODGE_COOLDOWN: float = 0.9
const DODGE_TIME: float = 0.2
const DODGE_SPEED: float = 800.0
const DODGE_IFRAMES: float = 0.32
const CAST_MOVE_FACTOR: float = 0.7
const CRIT_CHANCE: float = 0.15
const CRIT_MULT: float = 1.8

# How close you get before a camp notices you, and how far it will chase.
const AGGRO_RANGE: float = 330.0
const BOSS_AGGRO_RANGE: float = 470.0
const LEASH_RANGE: float = 850.0
const RESPAWN_TIME: float = 25.0
const BOSS_RESPAWN_TIME: float = 90.0
const PLAYER_RESPAWN_TIME: float = 3.0
const TALK_RANGE: float = 110.0
const TOWN_REGEN: float = 0.15


class Entity:
	var id: int = 0
	var kind: String = ""
	var team: int = 0
	var pos: Vector2 = Vector2.ZERO
	var knock: Vector2 = Vector2.ZERO
	var facing: Vector2 = Vector2.RIGHT
	var radius: float = 16.0
	var hp: float = 100.0
	var max_hp: float = 100.0
	var speed: float = 200.0
	var alive: bool = true
	var is_boss: bool = false
	var cast_left: float = 0.0
	var cast_skill: String = ""
	var cast_seq: int = 0
	var cooldowns: Dictionary = {}
	var iframes: float = 0.0
	var dash_left: float = 0.0
	var dash_dir: Vector2 = Vector2.ZERO
	var flash: float = 0.0
	var damage_mult: float = 1.0
	var ai_timer: float = 0.0
	var ai_state: int = 0
	var ai_side: float = 1.0
	var enraged: bool = false
	var stun: float = 0.0
	# Open-world behaviour: where it lives, and whether it is chasing or going home.
	var home: Vector2 = Vector2.ZERO
	var camp: String = ""
	var aggro: bool = false
	var returning: bool = false
	var respawns: bool = true
	# Other adventurers ("ally"): who they are, what they wear and carry.
	var name: String = ""
	var ally_class: String = ""
	var gear: Dictionary = {}
	var bag: Array = []
	var purse: int = 0
	var downed: float = 0.0
	# A committed rush (a leap, lunge or dive): waits, then moves for a moment.
	var lunge_delay: float = 0.0
	var lunge_left: float = 0.0
	var lunge_vel: Vector2 = Vector2.ZERO


class Telegraph:
	var id: int = 0
	var skill: String = ""
	var shape: String = "circle"
	var team: int = 0
	var owner_id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var radius: float = 0.0
	var inner: float = 0.0
	var half_angle: float = 0.0
	var length: float = 0.0
	var width: float = 0.0
	var elapsed: float = 0.0
	var windup: float = 0.5
	var damage: float = 0.0
	var knockback: float = 0.0
	var stun: float = 0.0
	var leech: float = 0.0
	var fired: bool = false
	var fade: float = 0.0


class Loot:
	var id: int = 0
	var kind: String = "gold"
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var amount: int = 1
	var rarity: int = 0
	var name: String = ""


var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var entities: Array = []
var telegraphs: Array = []
var loot: Array = []
var events: Array = []
var player: Entity = null

var state: String = "playing"  # playing | dead
var time: float = 0.0
var gold: int = 0
var kills: int = 0
var respawn_left: float = 0.0

# Trees, rocks and houses you cannot walk through. Stored as parallel lists
# so collision checks stay fast.
# The world is far too big to check every tree each step, so obstacles are
# filed by map square (CELL units a side). Each square holds
# {pos, radius, kind, grown}; its forest is only grown when someone gets near.
const CELL: float = 1600.0
var _cells: Dictionary = {}
var _river_cells: Dictionary = {}
# Small places of interest scattered along the roads and through the wilds:
# {name, pos, kind, radius}. And fenced fields beside the roads: {a, b, depth}.
var landmarks: Array = []
var fields: Array = []
var respawn_queue: Array = []

# Quest progress. stage: 0 = talk to the NPC to accept, 1 = in progress,
# 2 = done, go back to hand in. quest_index past the end means no quests left.
var quest_index: int = 0
var quest_stage: int = 0
var quest_progress: int = 0

# Character: class, level and timed buffs. class_id is empty until one is chosen.
var class_id: String = ""
var level: int = 1
var xp: int = 0
var buffs: Array = []
# Totals worked out from gear and buffs by recalc_stats().
var haste: float = 0.0
var guard: float = 0.0
var regen: float = 0.0

# Bags and worn gear. Each item is {name, slot, rarity, stat, value}.
var inventory: Array = []
var equipment: Dictionary = {}
var shop_open: String = ""

# Trades: gathering nodes in the world, what you carry, and how good you are.
# Each node is {id, kind, pos, site, charges, left} where left counts down to regrowth.
var nodes: Array = []
var materials: Dictionary = {}
var trade_xp: Dictionary = {}
var trade_level: Dictionary = {}
var gather_node: int = 0
var gather_left: float = 0.0
var gather_total: float = 1.0
var craft_open: String = ""
# The Lantern River's centre line, as points about a metre apart.
var river: Array = []
# Every river, the Lantern first: [name, points].
var rivers: Array = []
# Every way over a river: [centre, direction you walk, "bridge" or "ford", slant].
# Slant is 1 for a crossing square to the water and more for a road that meets
# the river at an angle, where the bridge has to be longer.
var crossings: Array = []

# Other players: your party, an open trade, and the auction house.
var party: Array = []
var social_open: int = 0
var trade: Dictionary = {}
var auction_open: bool = false
var listings: Array = []
var ah_price_shift: int = 0
var ah_timer: float = 20.0

var _next_id: int = 1


# Set just before making a world to fix its dice, so a server can replay the
# same inputs and get the same result. 0 means roll fresh ones.
static var next_seed: int = 0


func _init() -> void:
	if next_seed != 0:
		rng.seed = next_seed
		rng.state = next_seed
	else:
		rng.randomize()
	_build_layout()
	_build_ridges()
	player = Entity.new()
	player.id = _new_id()
	player.kind = "player"
	player.team = TEAM_PLAYER
	player.radius = 16.0
	player.max_hp = 100.0
	player.hp = 100.0
	player.speed = 265.0
	# A new character washes up on the shore. Saved ones wake in town.
	player.pos = Trades.SHORE["pos"]
	player.facing = Vector2(0.3, 1.0).normalized()
	entities.append(player)
	_spawn_adventurers()
	for spot: Vector2 in DUMMIES:
		var dummy: Entity = _spawn_enemy("dummy", spot, "", false)
		dummy.facing = (Vector2.ZERO - spot).normalized()
	_wake_camps()


# ------------------------------------------------------------- layout

func town_spawn() -> Vector2:
	var town_pos: Vector2 = Skills.TOWN["pos"]
	return town_pos + Vector2(0.0, 90.0)


func in_town(pos: Vector2) -> bool:
	var town_pos: Vector2 = Skills.TOWN["pos"]
	var radius: float = Skills.TOWN["radius"]
	return pos.distance_to(town_pos) < radius


# The friendly stop this spot is inside, or an empty dictionary.
func hub_at(pos: Vector2) -> Dictionary:
	for hub: Dictionary in Skills.HUBS:
		var hub_pos: Vector2 = hub["pos"]
		if absf(hub_pos.x - pos.x) < 400.0 and pos.distance_to(hub_pos) < float(hub["radius"]):
			return hub
	return {}


# Where things stand in a stop, so the rules and the picture agree: "back" points
# away from the road, "a" and "b" are the two building plots, "gate" is where
# the path from the road arrives.
func hub_spots(hub: Dictionary) -> Dictionary:
	var centre: Vector2 = hub["pos"]
	var back: Vector2 = (centre - Vector2(hub["road"])).normalized()
	var side: Vector2 = back.orthogonal()
	var plot_a: Vector2 = centre + (back * 0.3624 - side * 0.932) * 260.0
	var plot_b: Vector2 = centre + (back * 0.3624 + side * 0.932) * 260.0
	# What you cannot walk through, by the sort of place it is.
	var solid: Array = []
	var kind: String = hub["kind"]
	if kind == "post":
		# The watchtower stands out on the wall line, clear of the yard.
		plot_a = centre + (plot_a - centre) * 1.2
	if kind == "inn":
		solid = [[plot_a, 112.0]]
	elif kind == "market":
		solid = [[plot_a, 100.0], [plot_b, 58.0]]
	elif kind == "post":
		solid = [[plot_a, 78.0]]
	elif kind == "hut":
		solid = [[plot_a, 92.0]]
	elif kind == "farm":
		solid = [[plot_a, 100.0], [plot_b, 92.0]]
	# The lodestone, where there is one, stands across the road from the gate.
	return {"back": back, "a": plot_a, "b": plot_b, "gate": centre - back * 290.0, "fire": centre - back * 110.0, "stone": Vector2(hub["road"]) - back * 200.0, "solid": solid}


# Town and the friendly stops along the roads: nothing attacks you there.
func is_safe(pos: Vector2) -> bool:
	return in_town(pos) or not hub_at(pos).is_empty()


func camp_by_id(id: String) -> Dictionary:
	for camp: Dictionary in Skills.CAMPS:
		if camp["id"] == id:
			return camp
	return {}


func place_pos(place: String) -> Vector2:
	if place == "town":
		return Skills.TOWN["pos"]
	if Trades.PLACES.has(place):
		return Trades.PLACES[place]
	for site: Dictionary in Trades.SITES:
		if site["id"] == place:
			return site["pos"]
	var camp: Dictionary = camp_by_id(place)
	return camp.get("pos", Vector2.ZERO)


func zone_name(pos: Vector2) -> String:
	if in_town(pos):
		return Skills.TOWN["name"]
	var stop: Dictionary = hub_at(pos)
	if not stop.is_empty():
		return stop["name"]
	if pos.y < Trades.BEACH_Y:
		return Trades.SHORE["name"]
	for camp: Dictionary in Skills.CAMPS:
		var camp_pos: Vector2 = camp["pos"]
		var radius: float = camp["radius"]
		if pos.distance_to(camp_pos) < radius + 60.0:
			return camp["name"]
	for site: Dictionary in Trades.SITES:
		var site_pos: Vector2 = site["pos"]
		var site_radius: float = site["radius"]
		if pos.distance_to(site_pos) < site_radius + 40.0:
			return site["name"]
	for pond: Array in Trades.PONDS:
		var pond_pos: Vector2 = pond[1]
		if pos.distance_to(pond_pos) < float(pond[2]) + 70.0:
			return pond[0]
	for mark: Dictionary in landmarks:
		var mark_pos: Vector2 = mark["pos"]
		# Close enough to have had a proper look at it from the road.
		if pos.distance_to(mark_pos) < float(mark["radius"]) + 270.0:
			return mark["name"]
	# The wider lands, each with its own look and its own creatures.
	if pos.y < -9000.0 and absf(pos.x) < -pos.y:
		return "Frostpine Reach"
	if pos.x > 9000.0 and absf(pos.y) <= pos.x:
		return "Amberfall"
	if pos.y > 9000.0 and absf(pos.x) < pos.y:
		return "The Bleached Sands"
	if pos.x < -9000.0:
		return "Deadwood Mire"
	return "Lanternhollow Forest"


func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# True on open ground that must stay walkable: the town, camps and roads.
# Is this spot in the river, or within `margin` of its banks?
func near_river(pos: Vector2, margin: float) -> bool:
	var reach: float = Trades.RIVER_HALF + margin
	var key: Vector2i = Vector2i(int(floor(pos.x / 400.0)), int(floor(pos.y / 400.0)))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var bucket: Array = _river_cells.get(key + Vector2i(dx, dy), [])
			for point: Vector2 in bucket:
				if point.distance_to(pos) < reach:
					return true
	return false


func is_clear_ground(pos: Vector2, margin: float) -> bool:
	if near_river(pos, 40.0 + margin):
		return true
	# Bridges and fords stand in the open, so you can see them coming.
	if _crossing_within(pos, 190.0 + margin):
		return true
	for mark: Dictionary in landmarks:
		var mark_pos: Vector2 = mark["pos"]
		if absf(mark_pos.x - pos.x) < 400.0 and mark_pos.distance_to(pos) < float(mark["radius"]) + margin:
			return true
	for stone: Dictionary in lodestones:
		var stone_pos: Vector2 = stone["pos"]
		if absf(stone_pos.x - pos.x) < 400.0 and stone_pos.distance_to(pos) < 170.0 + margin:
			return true
	for field: Dictionary in fields:
		var mid: Vector2 = field["mid"]
		if absf(mid.x - pos.x) < 900.0 and absf(mid.y - pos.y) < 900.0:
			var depth: Vector2 = field["depth"]
			if _distance_to_segment(pos, Vector2(field["a"]) + depth * 0.5, Vector2(field["b"]) + depth * 0.5) < depth.length() * 0.5 + 30.0 + margin:
				return true
	for hub: Dictionary in Skills.HUBS:
		var hub_pos: Vector2 = hub["pos"]
		if absf(hub_pos.x - pos.x) < 700.0 and pos.distance_to(hub_pos) < float(hub["radius"]) + 40.0 + margin:
			return true
	# The beach: no forest on the sand.
	if pos.y < Trades.BEACH_Y + margin:
		return true
	var town_pos: Vector2 = Skills.TOWN["pos"]
	var town_radius: float = Skills.TOWN["radius"]
	if pos.distance_to(town_pos) < town_radius + margin:
		return true
	for camp: Dictionary in Skills.CAMPS:
		var camp_pos: Vector2 = camp["pos"]
		var radius: float = camp["radius"]
		if pos.distance_to(camp_pos) < radius + margin:
			return true
	for site: Dictionary in Trades.SITES:
		var site_pos: Vector2 = site["pos"]
		var site_radius: float = site["radius"]
		if pos.distance_to(site_pos) < site_radius + margin:
			return true
	for pond: Array in Trades.PONDS:
		var pond_pos: Vector2 = pond[1]
		if pos.distance_to(pond_pos) < float(pond[2]) + 50.0 + margin:
			return true
	for road: Array in Skills.ROADS:
		var a: Vector2 = place_pos(road[0])
		var b: Vector2 = place_pos(road[1])
		if _distance_to_segment(pos, a, b) < Skills.ROAD_HALF_WIDTH + margin:
			return true
	return false


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / CELL)), int(floor(pos.y / CELL)))


# Every rock of every ridge, for the map: [position, radius].
var ridge_rocks: Array = []


# Where two straight lines meet, or null if they do not. Plain arithmetic, so
# it gives the same answer on every machine.
func _lines_meet(a: Vector2, b: Vector2, p: Vector2, q: Vector2):
	var d1: Vector2 = b - a
	var d2: Vector2 = q - p
	var den: float = d1.x * d2.y - d1.y * d2.x
	if absf(den) < 0.000001:
		return null
	var u: float = ((p.x - a.x) * d2.y - (p.y - a.y) * d2.x) / den
	var v: float = ((p.x - a.x) * d1.y - (p.y - a.y) * d1.x) / den
	if u < 0.0 or u > 1.0 or v < 0.0 or v >= 1.0:
		return null
	return a + d1 * u


func _crossing_within(at: Vector2, reach: float) -> bool:
	for crossing: Array in crossings:
		var crossing_pos: Vector2 = crossing[0]
		if absf(crossing_pos.x - at.x) < reach and crossing_pos.distance_to(at) < reach:
			return true
	return false


func _in_pond(at: Vector2, margin: float) -> bool:
	for pond: Array in Trades.PONDS:
		var pond_pos: Vector2 = pond[1]
		if at.distance_to(pond_pos) < float(pond[2]) + margin:
			return true
	return false


# Ways over the rivers: the town's own bridges, a bridge wherever a road
# crosses, and stepping stones every so often in between.
func _place_crossings() -> void:
	crossings = []
	for bridge: Array in Trades.BRIDGES:
		crossings.append([bridge[0], Vector2(bridge[1]).normalized(), "bridge", 1.0])
	var town_pos: Vector2 = Skills.TOWN["pos"]
	var town_edge: float = float(Skills.TOWN["radius"]) + 500.0
	for entry: Array in rivers:
		var points: Array = entry[1]
		for road: Array in Skills.ROADS:
			var a: Vector2 = place_pos(road[0])
			var b: Vector2 = place_pos(road[1])
			var low_x: float = minf(a.x, b.x) - 40.0
			var high_x: float = maxf(a.x, b.x) + 40.0
			var low_y: float = minf(a.y, b.y) - 40.0
			var high_y: float = maxf(a.y, b.y) + 40.0
			for i in range(points.size() - 1):
				var p: Vector2 = points[i]
				if p.x < low_x or p.x > high_x or p.y < low_y or p.y > high_y:
					continue
				var q: Vector2 = points[i + 1]
				var hit = _lines_meet(a, b, p, q)
				if hit == null or _crossing_within(hit, 260.0) or _in_pond(hit, 60.0):
					continue
				# The bridge carries the road straight on, so it is longer where
				# the road meets the water at a slant.
				var road_dir: Vector2 = (b - a).normalized()
				var flow: Vector2 = (q - p).normalized()
				var square: float = maxf(0.3, absf(road_dir.x * flow.y - road_dir.y * flow.x))
				crossings.append([hit, road_dir, "bridge", 1.0 / square])
		var since: float = Trades.FORD_EVERY * 0.5
		for i in range(1, points.size() - 1):
			var at: Vector2 = points[i]
			since += at.distance_to(points[i - 1])
			if since < Trades.FORD_EVERY:
				continue
			if _crossing_within(at, 1100.0):
				since = 0.0
				continue
			if at.y < Trades.BEACH_Y + 400.0 or at.distance_to(town_pos) < town_edge or _in_pond(at, 300.0):
				continue
			crossings.append([at, (Vector2(points[i + 1]) - Vector2(points[i - 1])).normalized().orthogonal(), "ford", 1.0])
			since = 0.0


func _build_ridges() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 99173
	for ridge: Array in Trades.RIDGES:
		for i in range(ridge.size() - 1):
			var a: Vector2 = ridge[i]
			var b: Vector2 = ridge[i + 1]
			var steps: int = int(a.distance_to(b) / 170.0) + 1
			for step in range(steps):
				var spot: Vector2 = a.lerp(b, float(step) / float(steps)) + Vector2(dice.randf_range(-70.0, 70.0), dice.randf_range(-70.0, 70.0))
				var size: float = dice.randf_range(110.0, 155.0)
				if is_clear_ground(spot, 170.0):
					continue
				_add_obstacle(spot, size, "ridge")
				ridge_rocks.append([spot, size])


func _cell(key: Vector2i) -> Dictionary:
	if not _cells.has(key):
		_cells[key] = {"pos": [], "radius": [], "kind": [], "grown": false}
	return _cells[key]


func _add_obstacle(pos: Vector2, radius: float, kind: String) -> void:
	var cell: Dictionary = _cell(cell_of(pos))
	cell["pos"].append(pos)
	cell["radius"].append(radius)
	cell["kind"].append(kind)


# One map square with its forest in place. The trees come from the square's
# own fixed seed, so they are the same every time and the view can draw a tree
# exactly where the simulation has one.
func cell_data(key: Vector2i) -> Dictionary:
	var cell: Dictionary = _cell(key)
	if cell["grown"]:
		return cell
	cell["grown"] = true
	var grow: RandomNumberGenerator = RandomNumberGenerator.new()
	grow.seed = hash(key) + 20261225
	var corner: Vector2 = Vector2(key) * CELL
	var half: float = Skills.WORLD_HALF
	for i in range(58):
		var spot: Vector2 = corner + Vector2(grow.randf() * CELL, grow.randf() * CELL)
		var is_rock: bool = grow.randf() < 0.12
		if absf(spot.x) > half or absf(spot.y) > half or is_clear_ground(spot, 50.0):
			continue
		var crowded: bool = false
		for building: Dictionary in Skills.BUILDINGS:
			var building_pos: Vector2 = building["pos"]
			if spot.distance_to(building_pos) < float(building["radius"]) + 70.0:
				crowded = true
		if crowded:
			continue
		cell["pos"].append(spot)
		cell["radius"].append(42.0 if is_rock else 22.0)
		cell["kind"].append("rock" if is_rock else "tree")
	return cell


# Is anything solid within `margin` of this spot? Does not grow new forest.
func blocked(at: Vector2, margin: float) -> bool:
	var key: Vector2i = cell_of(at)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var cell: Dictionary = _cells.get(key + Vector2i(dx, dy), {})
			if cell.is_empty():
				continue
			var spots: Array = cell["pos"]
			var sizes: Array = cell["radius"]
			for i in range(spots.size()):
				var spot: Vector2 = spots[i]
				if at.distance_to(spot) < float(sizes[i]) + margin:
					return true
	return false


# The forest is generated from a fixed seed, so it is the same every run
# and the view can draw a tree exactly where the simulation has one.
func _build_layout() -> void:
	var layout: RandomNumberGenerator = RandomNumberGenerator.new()
	layout.seed = 20261225
	for building: Dictionary in Skills.BUILDINGS:
		_add_obstacle(building["pos"], building["radius"], "house")
	_place_lodestones()
	for hub: Dictionary in Skills.HUBS:
		# The main building of each stop is solid.
		for solid: Array in hub_spots(hub)["solid"]:
			_add_obstacle(solid[0], solid[1], "hub")
	for block: Array in Trades.TOWN_BLOCKS:
		_add_obstacle(block[0], block[1], "pen")
	for pond: Array in Trades.PONDS:
		_add_obstacle(pond[1], float(pond[2]) * 0.86, "pond")
	# The river blocks the way everywhere except at the bridges.
	river = Trades.river_points()
	rivers = [["Lantern River", river]]
	for extra: Array in Trades.MORE_RIVERS:
		rivers.append([extra[0], Trades.curve_points(extra[1])])
	for entry: Array in rivers:
		for point: Vector2 in entry[1]:
			var bucket_key: Vector2i = Vector2i(int(floor(point.x / 400.0)), int(floor(point.y / 400.0)))
			if not _river_cells.has(bucket_key):
				_river_cells[bucket_key] = []
			_river_cells[bucket_key].append(point)
	_place_crossings()
	_place_landmarks(layout)
	for entry: Array in rivers:
		for point: Vector2 in entry[1]:
			var open: bool = false
			for crossing: Array in crossings:
				var crossing_pos: Vector2 = crossing[0]
				var slant: float = crossing[3]
				# The gap in the water is as long as the bridge that spans it.
				var reach: float = 52.0 * sqrt(maxf(0.0, slant * slant - 1.0)) + 10.0
				if absf(crossing_pos.x - point.x) > Trades.BRIDGE_GAP + reach:
					continue
				var along: Vector2 = Vector2(crossing[1]) * reach
				if _distance_to_segment(point, crossing_pos - along, crossing_pos + along) < Trades.BRIDGE_GAP:
					open = true
			for pond: Array in Trades.PONDS:
				var pond_pos: Vector2 = pond[1]
				if point.distance_to(pond_pos) < float(pond[2]) * 0.86:
					open = true
			if not open:
				_add_obstacle(point, Trades.RIVER_HALF, "river")
	for station: Dictionary in Trades.STATIONS:
		_add_obstacle(station["pos"], station["radius"], "station")
	for id: String in Trades.ORDER:
		trade_level[id] = 1
		trade_xp[id] = 0
	for mat: String in Trades.MAT_ORDER:
		materials[mat] = 0
	# Trees to chop and ore to mine, in loose clumps around each site.
	for site: Dictionary in Trades.SITES:
		var node_def: Dictionary = Trades.NODES[site["node"]]
		var site_pos: Vector2 = site["pos"]
		var site_radius: float = site["radius"]
		var made: int = 0
		var tries: int = 0
		while made < int(site["count"]) and tries < 400:
			tries += 1
			var at: Vector2 = site_pos + Vector2.RIGHT.rotated(layout.randf() * TAU) * layout.randf_range(70.0, site_radius - 30.0)
			var free: bool = not blocked(at, 85.0)
			# Keep the path in from town open.
			if _distance_to_segment(at, Skills.TOWN["pos"], site_pos) < 75.0:
				free = false
			if not free:
				continue
			var node_radius: float = node_def["radius"]
			_add_obstacle(at, node_radius, "node")
			nodes.append({"id": _new_id(), "kind": site["node"], "pos": at, "site": site["id"], "charges": node_def["charges"], "left": 0.0})
			made += 1


func _camp_spot(camp: Dictionary) -> Vector2:
	var camp_pos: Vector2 = camp["pos"]
	return camp_pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(40.0, 170.0)


# Keep an entity inside the world and out of trees, rocks and houses.
func _collide(e: Entity) -> void:
	var limit: float = Skills.WORLD_HALF - e.radius
	e.pos.x = clampf(e.pos.x, -limit, limit)
	# The sea: you can wade in to your ankles and no further.
	e.pos.y = clampf(e.pos.y, maxf(-limit, Trades.WATER_Y - Trades.WADE_DEPTH), limit)
	var key: Vector2i = cell_of(e.pos)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var cell: Dictionary = cell_data(key + Vector2i(dx, dy))
			var spots: Array = cell["pos"]
			var sizes: Array = cell["radius"]
			for i in range(spots.size()):
				var spot: Vector2 = spots[i]
				var delta: Vector2 = e.pos - spot
				var min_dist: float = float(sizes[i]) + e.radius
				if absf(delta.x) > min_dist or absf(delta.y) > min_dist:
					continue
				var dist: float = delta.length()
				if dist < min_dist and dist > 0.01:
					e.pos += delta / dist * (min_dist - dist)


func _new_id() -> int:
	_next_id += 1
	return _next_id


func find_boss() -> Entity:
	for e: Entity in entities:
		if e.is_boss and e.alive and e.aggro:
			return e
	return null


# ---------------------------------------------------------------- tick

func tick(dt: float, cmd: Dictionary) -> void:
	events.clear()
	time += dt
	if state == "dead":
		respawn_left -= dt
		_tick_telegraphs(dt)
		_tick_loot(dt)
		if respawn_left <= 0.0:
			_respawn_player()
		return
	_tick_timers(dt)
	_tick_player(dt, cmd)
	_tick_enemies(dt)
	_tick_allies(dt)
	_tick_auction(dt)
	_separate_enemies()
	_tick_telegraphs(dt)
	_tick_pet(dt)
	_tick_loot(dt)
	_cleanup()
	_tick_dps(dt)
	_tick_explore(dt)
	_tick_respawns(dt)
	_tick_nodes(dt)


func _respawn_player() -> void:
	player.alive = true
	player.hp = player.max_hp
	player.pos = home_pos()
	travel = {}
	player.knock = Vector2.ZERO
	player.cast_left = 0.0
	player.dash_left = 0.0
	player.iframes = 1.5
	state = "playing"
	telegraphs.clear()
	for e: Entity in entities:
		if e.team == TEAM_ENEMY:
			e.aggro = false
			e.returning = true
	events.append({"type": "respawn", "pos": player.pos})


func _tick_timers(dt: float) -> void:
	for e: Entity in entities:
		e.cast_left = maxf(0.0, e.cast_left - dt)
		e.iframes = maxf(0.0, e.iframes - dt)
		e.flash = maxf(0.0, e.flash - dt)
		e.stun = maxf(0.0, e.stun - dt)
		for key in e.cooldowns.keys():
			var left: float = e.cooldowns[key]
			e.cooldowns[key] = maxf(0.0, left - dt)
		if e.knock.length() > 1.0:
			e.pos += e.knock * dt
			e.knock = e.knock.move_toward(Vector2.ZERO, 1400.0 * dt)
		else:
			e.knock = Vector2.ZERO
	var keep: Array = []
	for buff: Dictionary in buffs:
		buff["left"] -= dt
		if buff["left"] > 0.0:
			keep.append(buff)
	if keep.size() != buffs.size():
		buffs = keep
		recalc_stats()


# ----------------------------------------------------- class and stats

func class_def() -> Dictionary:
	if class_id == "":
		return {}
	return Skills.CLASSES[class_id]


func class_skills() -> Array:
	var def: Dictionary = class_def()
	if def.is_empty():
		return []
	return def["skills"]


func slot_unlocked(slot_index: int) -> bool:
	var needed: int = Skills.SLOT_UNLOCK[slot_index]
	return level >= needed


func choose_class(id: String) -> void:
	if not Skills.CLASSES.has(id):
		return
	class_id = id
	player.cooldowns.clear()
	player.cast_left = 0.0
	if not equipment.has("Weapon"):
		# Nobody starts empty-handed.
		equipment["Weapon"] = {"name": "Starter Arms", "slot": "Weapon", "rarity": 0, "stat": "damage", "value": 0.0}
	recalc_stats()
	player.hp = player.max_hp
	events.append({"type": "class_chosen", "name": Skills.CLASSES[id]["name"], "pos": player.pos})


func xp_needed() -> int:
	return 25 + 35 * (level - 1)


func add_xp(amount: int) -> void:
	if level >= Skills.MAX_LEVEL:
		return
	xp += amount
	while level < Skills.MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		recalc_stats()
		player.hp = player.max_hp
		var unlocked: String = ""
		var skills: Array = class_skills()
		for i in range(skills.size()):
			if Skills.SLOT_UNLOCK[i] == level:
				unlocked = Skills.DEFS[skills[i]]["name"]
		events.append({"type": "level_up", "level": level, "skill": unlocked, "pos": player.pos})
	if level >= Skills.MAX_LEVEL:
		xp = 0


# Work out the player's totals from class, level, worn gear and active buffs.
func recalc_stats() -> void:
	var def: Dictionary = class_def()
	var base_hp: float = def.get("hp", 100.0)
	var base_speed: float = def.get("speed", 265.0)
	var damage: float = 1.0
	var hp: float = base_hp + Skills.HP_PER_LEVEL * float(level - 1)
	var speed: float = 1.0
	haste = 0.0
	guard = 0.0
	regen = 0.0
	armor = 0.0
	for slot in equipment.keys():
		var item: Dictionary = equipment[slot]
		var value: float = item["value"]
		if item["stat"] == "damage":
			damage += value
		elif item["stat"] == "hp":
			hp += value
		elif item["stat"] == "haste":
			haste += value
		elif item["stat"] == "armor":
			armor += value
		armor += float(item.get("armor", 0.0))
		var bonus: float = item.get("bonus", 0.0)
		var bonus_stat: String = item.get("bonus_stat", "")
		if bonus_stat == "damage":
			damage += bonus
		elif bonus_stat == "hp":
			hp += bonus
		elif bonus_stat == "haste":
			haste += bonus
		elif bonus_stat == "guard":
			guard += bonus
	for buff: Dictionary in buffs:
		var amount: float = buff["value"]
		if buff["stat"] == "damage":
			damage += amount
		elif buff["stat"] == "haste":
			haste += amount
		elif buff["stat"] == "guard":
			guard += amount
		elif buff["stat"] == "speed":
			speed += amount
		elif buff["stat"] == "regen":
			regen += amount
	haste = minf(haste, 0.6)
	# Armour rating turns into protection with diminishing returns.
	armor_guard = armor / (armor + Skills.ARMOR_HALF)
	guard = minf(1.0 - (1.0 - guard) * (1.0 - armor_guard), 0.8)
	player.damage_mult = damage
	player.speed = base_speed * speed
	player.max_hp = hp
	player.hp = minf(player.hp, player.max_hp)
	est_dps = estimate_dps()


func cooldown_left(e: Entity, key: String) -> float:
	var left: float = e.cooldowns.get(key, 0.0)
	return left


# -------------------------------------------------------------- player

func _tick_player(dt: float, cmd: Dictionary) -> void:
	var p: Entity = player
	if not p.alive:
		return
	var pick: String = cmd.get("choose_class", "")
	if pick != "":
		choose_class(pick)
	var cheat_level: bool = cmd.get("cheat_level", false)
	if cheat_level and level < Skills.MAX_LEVEL:
		add_xp(xp_needed() - xp)
	var cheat_item: bool = cmd.get("cheat_item", false)
	if cheat_item:
		# Testing shortcut: a random piece of gear and some gold.
		var slots: Array = Skills.GEAR_SLOTS
		var gift: Dictionary = make_item(slots[rng.randi_range(0, slots.size() - 1)], rng.randi_range(0, 3))
		gold += 100
		for mat: String in Trades.MAT_ORDER:
			materials[mat] += 4
		var rune_camps: Array = rune_zones()
		_give_rune(rune_camps[rng.randi_range(0, rune_camps.size() - 1)]["id"])
		var outcome: String = give_item(gift)
		events.append({
			"type": "pickup", "pos": p.pos, "kind": "item", "amount": 0,
			"rarity": gift["rarity"], "name": gift["name"], "result": outcome,
		})
	var equip_index: int = cmd.get("equip", -1)
	if equip_index >= 0:
		equip_from_bag(equip_index)
	var salvage_index: int = cmd.get("salvage", -1)
	if salvage_index >= 0:
		salvage(salvage_index)
	var unequip_slot: String = cmd.get("unequip", "")
	if unequip_slot != "":
		unequip(unequip_slot)

	var move: Vector2 = cmd.get("move", Vector2.ZERO)
	move = move.limit_length(1.0)
	var aim: Vector2 = cmd.get("aim", p.pos + p.facing)
	var to_aim: Vector2 = aim - p.pos
	if to_aim.length() > 1.0:
		p.facing = to_aim.normalized()

	var wants_dodge: bool = cmd.get("dodge", false)
	if wants_dodge and p.dash_left <= 0.0 and cooldown_left(p, "dodge") <= 0.0:
		p.dash_dir = move.normalized() if move.length() > 0.1 else p.facing
		p.dash_left = DODGE_TIME
		p.iframes = DODGE_IFRAMES
		p.cast_left = 0.0
		p.cooldowns["dodge"] = DODGE_COOLDOWN
		events.append({"type": "dash", "pos": p.pos})

	if not travel.is_empty() and (move.length() > 0.1 or p.dash_left > 0.0):
		travel = {}
	if gather_node != 0 and (move.length() > 0.1 or p.dash_left > 0.0 or p.cast_left > 0.0):
		gather_node = 0

	if p.dash_left > 0.0:
		p.pos += p.dash_dir * DODGE_SPEED * dt
		p.dash_left -= dt
	else:
		var factor: float = CAST_MOVE_FACTOR if p.cast_left > 0.0 else 1.0
		p.pos += move * p.speed * factor * dt
		var blocked: bool = cmd.get("ui_open", false)
		if p.cast_left <= 0.0 and shop_open == "" and craft_open == "" and gather_node == 0 and travel.is_empty() and not ui_busy() and not blocked:
			var skills: Array = class_skills()
			for i in range(skills.size()):
				var held: bool = cmd.get("s" + str(i), false)
				var skill_id: String = skills[i]
				if held and slot_unlocked(i) and cooldown_left(p, skill_id) <= 0.0:
					cast(p, skill_id, aim, 1.0, 0.0)
					break
	_collide(p)
	var healing: float = regen
	if is_safe(p.pos):
		healing += TOWN_REGEN
	if healing > 0.0 and p.hp < p.max_hp:
		p.hp = minf(p.max_hp, p.hp + p.max_hp * healing * dt)
	var npc: Dictionary = nearest_npc()
	if shop_open != "" and (npc.is_empty() or str(npc.get("shop", npc["id"])) != shop_open):
		shop_open = ""
	var station: Dictionary = nearest_station()
	if craft_open != "" and (station.is_empty() or station["id"] != craft_open):
		craft_open = ""
	var wants_talk: bool = cmd.get("interact", false)
	var other: Entity = nearest_adventurer()
	if wants_talk and ui_busy():
		social_open = 0
		trade = {}
		auction_open = false
	elif wants_talk and not npc.is_empty():
		if npc["role"] == "quest":
			_talk()
		elif npc["role"] == "bounty":
			_talk_bounty(npc)
		elif npc["role"] == "auction":
			auction_open = true
		elif shop_open == str(npc.get("shop", npc["id"])):
			shop_open = ""
		else:
			shop_open = str(npc.get("shop", npc["id"]))
	elif wants_talk and not nearest_lodestone().is_empty():
		_bind(nearest_lodestone())
	elif wants_talk and other != null:
		social_open = other.id
	elif wants_talk and not station.is_empty():
		craft_open = "" if craft_open == station["id"] else str(station["id"])
	elif wants_talk:
		var found: Dictionary = nearest_node()
		if gather_node != 0:
			gather_node = 0
		elif not found.is_empty():
			_start_gather(found)
	var craft_pick: int = cmd.get("craft", 0)
	if craft_pick > 0 and craft_open != "":
		_craft(craft_pick - 1)
	_tick_gather(dt)
	_tick_social(cmd)
	var travel_pick: int = cmd.get("travel", 0)
	if travel_pick > 0:
		_start_travel(travel_pick)
	_tick_travel(dt)
	var pet_pick: String = cmd.get("pet_toggle", "")
	if pet_pick != "" and pets_owned.has(pet_pick):
		pet_active = "" if pet_active == pet_pick else pet_pick
		pet_pos = player.pos - player.facing * 50.0
		events.append({"type": "pet_out", "pos": player.pos, "name": Pets.PETS[pet_pick]["name"], "out": pet_active != ""})
	var cheat_pet: bool = cmd.get("cheat_pet", false)
	if cheat_pet:
		for id: String in Pets.all_ids():
			if not pets_owned.has(id):
				_grant_pet(id)
				break
	var buy: int = cmd.get("buy", 0)
	if buy > 0 and shop_open != "":
		_buy(buy - 1)


# ------------------------------------------------------------- casting

# Start a skill: puts a telegraph on the ground and locks the caster briefly.
func cast(caster: Entity, skill_id: String, target: Vector2, windup_scale: float, windup_add: float) -> Telegraph:
	var def: Dictionary = Skills.DEFS[skill_id]
	var to_target: Vector2 = target - caster.pos
	var dir: Vector2 = caster.facing
	if to_target.length() > 1.0:
		dir = to_target.normalized()
	var cast_range: float = def.get("cast_range", 300.0)

	# Teleport first, so anything else this skill does happens where you land.
	var blink: bool = def.get("blink", false)
	if blink:
		var from: Vector2 = caster.pos
		caster.pos = caster.pos + to_target.limit_length(cast_range)
		_collide(caster)
		caster.iframes = maxf(caster.iframes, 0.25)
		events.append({"type": "blink", "from": from, "pos": caster.pos})
		to_target = target - caster.pos

	var heal: float = def.get("heal", 0.0)
	if heal > 0.0:
		var amount: float = caster.max_hp * heal
		caster.hp = minf(caster.max_hp, caster.hp + amount)
		events.append({"type": "heal", "pos": caster.pos, "amount": amount})
	if def.has("buff") and caster == player:
		var buff: Dictionary = def["buff"]
		buffs.append({"name": def["name"], "stat": buff["stat"], "value": buff["value"], "left": buff["time"], "time": buff["time"]})
		recalc_stats()
		events.append({"type": "buff", "pos": caster.pos, "name": def["name"]})

	var last: Telegraph = null
	var longest: float = 0.0
	var shape: String = def.get("shape", "circle")
	if shape != "none":
		var origin: Vector2 = caster.pos
		var at_target: bool = def.get("at_target", false)
		if at_target:
			origin = caster.pos + to_target.limit_length(cast_range)
		if def.has("fan"):
			# Several copies spread evenly across an arc.
			var fan: Dictionary = def["fan"]
			var count: int = fan["count"]
			var spread: float = fan["spread"]
			for i in range(count):
				var offset: float = 0.0
				if count > 1:
					offset = -spread * 0.5 + spread * float(i) / float(count - 1)
				last = spawn_telegraph(caster, skill_id, origin, dir.rotated(offset), windup_scale, windup_add)
		elif def.has("scatter"):
			# One on the target, the rest landing around it a beat apart.
			var scatter: Dictionary = def["scatter"]
			var copies: int = scatter["count"]
			var area: float = scatter["radius"]
			for i in range(copies):
				var spot: Vector2 = origin
				if i > 0:
					spot = origin + Vector2.RIGHT.rotated(rng.randf() * TAU) * sqrt(rng.randf()) * area
				last = spawn_telegraph(caster, skill_id, spot, dir, windup_scale, windup_add + 0.14 * float(i))
				longest = maxf(longest, 0.0)
		else:
			last = spawn_telegraph(caster, skill_id, origin, dir, windup_scale, windup_add)

	var recover: float = def.get("recover", 0.0)
	var cooldown: float = def.get("cooldown", 0.0)
	if caster == player:
		cooldown *= 1.0 - haste
	var base_windup: float = def.get("windup", 0.0)
	var lock: float = base_windup * windup_scale + windup_add + recover
	if shape == "none":
		lock = 0.25
	caster.cast_left = maxf(caster.cast_left, lock)
	caster.cooldowns[skill_id] = cooldown
	# The view uses these to pick and restart the right attack animation.
	caster.cast_skill = skill_id
	caster.cast_seq += 1
	return last


func spawn_telegraph(caster: Entity, skill_id: String, origin: Vector2, dir: Vector2, windup_scale: float, windup_add: float) -> Telegraph:
	var def: Dictionary = Skills.DEFS[skill_id]
	var t: Telegraph = Telegraph.new()
	t.id = _new_id()
	t.skill = skill_id
	t.shape = def.get("shape", "circle")
	t.team = caster.team
	t.owner_id = caster.id
	t.pos = origin
	t.dir = dir
	t.radius = def.get("radius", 0.0)
	t.inner = def.get("inner", 0.0)
	t.half_angle = def.get("half_angle", 0.0)
	t.length = def.get("length", 0.0)
	t.width = def.get("width", 0.0)
	var base_windup: float = def.get("windup", 0.5)
	t.windup = base_windup * windup_scale + windup_add
	var base_damage: float = def.get("damage", 0.0)
	t.damage = base_damage * caster.damage_mult
	t.knockback = def.get("knockback", 0.0)
	t.stun = def.get("stun", 0.0)
	t.leech = def.get("leech", 0.0)
	telegraphs.append(t)
	return t


func _tick_telegraphs(dt: float) -> void:
	var keep: Array = []
	for t: Telegraph in telegraphs:
		if t.fired:
			t.fade -= dt
			if t.fade > 0.0:
				keep.append(t)
			continue
		# An enemy that dies mid-cast loses its attack. Killing it is a valid dodge.
		if t.team == TEAM_ENEMY and _find(t.owner_id) == null:
			continue
		t.elapsed += dt
		if t.elapsed >= t.windup:
			_fire(t)
			t.fired = true
			t.fade = 0.25
		keep.append(t)
	telegraphs = keep


func _fire(t: Telegraph) -> void:
	events.append({"type": "fire", "team": t.team, "pos": t.pos, "shape": t.shape})
	_hit_skill = t.skill if t.owner_id == player.id else ""
	var dealt: float = 0.0
	for e: Entity in entities:
		if not e.alive or e.team == t.team:
			continue
		if not hits(t, e):
			continue
		if e.iframes > 0.0:
			events.append({"type": "dodged", "pos": e.pos})
			continue
		var amount: float = t.damage
		var crit: bool = false
		if t.team == TEAM_PLAYER and rng.randf() < CRIT_CHANCE:
			crit = true
			amount *= CRIT_MULT
		if e == player:
			amount *= 1.0 - guard
		var source: Vector2 = t.pos
		if t.shape == "line":
			source = e.pos - t.dir
		if t.stun > 0.0 and not e.is_boss:
			e.stun = maxf(e.stun, t.stun)
			e.cast_left = 0.0
		dealt += amount
		_damage(e, amount, source, t.knockback, crit)
	if t.leech > 0.0 and dealt > 0.0 and t.team == TEAM_PLAYER and player.alive:
		var healed: float = dealt * t.leech
		player.hp = minf(player.max_hp, player.hp + healed)
		events.append({"type": "heal", "pos": player.pos, "amount": healed})


# Is this entity standing inside this telegraph's shape?
func hits(t: Telegraph, target: Entity) -> bool:
	var pad: float = target.radius * 0.6
	var rel: Vector2 = target.pos - t.pos
	var dist: float = rel.length()
	if t.shape == "circle":
		return dist <= t.radius + pad
	if t.shape == "ring":
		return dist >= t.inner and dist <= t.radius + pad
	if t.shape == "cone":
		if dist > t.radius + pad:
			return false
		if dist < 1.0:
			return true
		return absf(t.dir.angle_to(rel)) <= t.half_angle + 0.12
	if t.shape == "line":
		var along: float = rel.dot(t.dir)
		var side: float = absf(rel.dot(t.dir.orthogonal()))
		return along >= -pad and along <= t.length + pad and side <= t.width * 0.5 + pad
	return false


func _damage(e: Entity, amount: float, source: Vector2, knockback: float, crit: bool) -> void:
	if e == player and not travel.is_empty():
		# Being hit breaks the spell.
		travel = {}
		events.append({"type": "shop_msg", "text": "Your travel was interrupted"})
	if e.kind == "dummy":
		# Training dummies soak everything and never fall over.
		e.flash = 0.12
		_dps_hit(amount, crit)
		events.append({"type": "hit", "pos": e.pos, "amount": amount, "crit": crit, "victim_team": e.team, "victim": e.kind})
		return
	e.hp -= amount
	e.flash = 0.12
	var passive: bool = Skills.ENEMIES.get(e.kind, {}).get("passive", false)
	if passive:
		# Startled: bolt away from whatever hit it.
		e.ai_timer = 1.6
		e.ai_state = 1
		var flee: Vector2 = e.pos - source
		e.facing = flee.normalized() if flee.length() > 0.5 else Vector2.RIGHT
	elif e.team == TEAM_ENEMY and not e.aggro and not e.returning:
		_alert_camp(e)
	if knockback > 0.0 and not e.is_boss:
		var away: Vector2 = e.pos - source
		if away.length() < 0.5:
			away = Vector2.RIGHT
		e.knock += away.normalized() * knockback
	events.append({
		"type": "hit", "pos": e.pos, "amount": amount, "crit": crit,
		"victim_team": e.team, "victim": e.kind,
	})
	if e.hp <= 0.0:
		e.hp = 0.0
		e.alive = false
		events.append({
			"type": "death", "pos": e.pos, "kind": e.kind, "radius": e.radius,
			"is_boss": e.is_boss,
		})
		if e.team == TEAM_ENEMY:
			kills += 1
			_roll_pet(e.kind)
			_roll_rune(e)
			_drop_loot(e)
			_quest_kill(e.kind)
			var xp_gain: int = Skills.ENEMIES[e.kind].get("xp", 5)
			_share_kill(e, xp_gain)
			if e.respawns:
				var wait: float = BOSS_RESPAWN_TIME if e.is_boss else RESPAWN_TIME
				respawn_queue.append({"kind": e.kind, "camp": e.camp, "left": wait})
		elif e != player:
			# A party member went down. They get back up after a rest.
			e.downed = 12.0
			events.append({"type": "party", "text": str(e.name) + " is down", "pos": e.pos})
		else:
			state = "dead"
			respawn_left = PLAYER_RESPAWN_TIME
			events.append({"type": "player_dead"})


func _find(id: int) -> Entity:
	for e: Entity in entities:
		if e.id == id and e.alive:
			return e
	return null


func _cleanup() -> void:
	var keep: Array = []
	for e: Entity in entities:
		if e.alive or e == player or e.kind == "ally":
			keep.append(e)
	entities = keep


# ------------------------------------------------------------- enemies

func _alert_camp(source: Entity) -> void:
	for e: Entity in entities:
		if e.team == TEAM_ENEMY and e.alive and e.camp == source.camp and not e.returning:
			if not e.aggro:
				e.aggro = true
				e.ai_timer = rng.randf_range(0.3, 1.0)
	if source.is_boss:
		events.append({"type": "boss_engaged", "pos": source.pos})


func _tick_enemies(dt: float) -> void:
	var player_ok: bool = player.alive and not is_safe(player.pos)
	# Copy the list: the boss can summon new enemies while we loop.
	var current: Array = entities.duplicate()
	for e: Entity in current:
		if e.team != TEAM_ENEMY or not e.alive:
			continue
		var to_player: Vector2 = player.pos - e.pos
		var dist: float = to_player.length()
		var dir: Vector2 = Vector2.RIGHT
		if dist > 0.5:
			dir = to_player / dist
		# Creatures far from the hero and not in a fight stand idle, which keeps
		# a full world cheap to run.
		if dist > 1900.0 and not e.aggro and e.cast_left <= 0.0:
			continue
		var home_dist: float = e.pos.distance_to(e.home)
		var passive: bool = Skills.ENEMIES[e.kind].get("passive", false)
		if e.kind == "dummy":
			continue
		if passive:
			_ai_grazer(e, home_dist, dt)
			_collide(e)
			continue

		if e.returning:
			# Walk home and heal up. It ignores you until it gets there.
			var to_home: Vector2 = e.home - e.pos
			if home_dist < 24.0:
				e.returning = false
				e.hp = e.max_hp
				e.enraged = false
			else:
				e.facing = to_home / home_dist
				e.pos += e.facing * e.speed * 1.7 * dt
				e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.4 * dt)
				_collide(e)
			continue

		if not e.aggro:
			var notice: float = BOSS_AGGRO_RANGE if e.is_boss else AGGRO_RANGE
			if player_ok and dist < notice:
				_alert_camp(e)
			elif e.camp.begins_with("wild:"):
				# Creatures of the wilds roam about until something catches their eye.
				_ai_grazer(e, home_dist, dt)
				_collide(e)
			continue

		if not player_ok or home_dist > LEASH_RANGE:
			e.aggro = false
			e.returning = true
			if not e.respawns:
				# Summoned adds do not go home: they just leave.
				e.alive = false
			continue

		if e.lunge_left > 0.0:
			if e.stun > 0.0:
				e.lunge_left = 0.0
			elif e.lunge_delay > 0.0:
				e.lunge_delay -= dt
			else:
				e.lunge_left -= dt
				e.pos += e.lunge_vel * dt
				_collide(e)
		if e.cast_left > 0.0 or e.stun > 0.0:
			continue
		e.facing = dir
		# Many creatures share a way of fighting: "ai" names whose they use.
		var brain: String = Skills.ENEMIES[e.kind].get("ai", e.kind)
		if brain == "mage":
			_ai_mage(e, dir, dist, dt)
		elif brain == "stalker":
			_ai_stalker(e, dir, dist, dt)
		elif brain == "slime":
			_ai_slime(e, dir, dist, dt)
		elif brain == "wolf":
			_ai_wolf(e, dir, dist, dt)
		elif brain == "wisp":
			_ai_wisp(e, dir, dist, dt)
		elif brain == "brute":
			_ai_brute(e, dir, dist, dt)
		elif brain == "boss":
			_ai_boss(e, dir, dist, dt)
		_collide(e)


# Cows and the like: amble about near home, stand and graze, run if hit.
func _ai_grazer(e: Entity, home_dist: float, dt: float) -> void:
	e.ai_timer -= dt
	if e.ai_timer <= 0.0:
		if e.ai_state == 0 and rng.randf() < 0.6:
			e.ai_state = 2
			e.ai_timer = rng.randf_range(1.5, 4.0)
			var heading: Vector2 = Vector2.RIGHT.rotated(rng.randf() * TAU)
			if home_dist > 150.0:
				heading = (e.home - e.pos).normalized()
			e.facing = heading
		else:
			e.ai_state = 0
			e.ai_timer = rng.randf_range(2.0, 6.0)
	if e.stun > 0.0:
		return
	if e.ai_state == 1:
		e.pos += e.facing * e.speed * 3.2 * dt
	elif e.ai_state == 2:
		e.pos += e.facing * e.speed * dt


# Commit an enemy to rushing at a point: it waits `delay`, then covers the
# distance in `time`. Used with a telegraph so the rush is readable.
func _lunge(e: Entity, target: Vector2, delay: float, time: float) -> void:
	e.lunge_delay = delay
	e.lunge_left = time
	e.lunge_vel = (target - e.pos) / maxf(0.05, time)


# Skeleton minion: snaps at you up close, and lunges through you from range.
func _ai_wolf(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	if dist < 80.0 and cooldown_left(e, "wolf_bite") <= 0.0:
		cast(e, "wolf_bite", player.pos, 1.0, 0.0)
		return
	if dist > 130.0 and dist < 270.0 and cooldown_left(e, "wolf_lunge") <= 0.0:
		cast(e, "wolf_lunge", player.pos, 1.0, 0.0)
		_lunge(e, e.pos + dir * 240.0, 0.7, 0.18)
		return
	if dist > 55.0:
		# Circle in slightly rather than running dead straight.
		var approach: Vector2 = (dir + dir.orthogonal() * 0.35 * e.ai_side).normalized()
		e.pos += approach * e.speed * dt


# Slime: splashes when you are on top of it, and leaps at you from a distance.
func _ai_slime(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	if dist < 70.0 and cooldown_left(e, "slime_splash") <= 0.0:
		cast(e, "slime_splash", player.pos, 1.0, 0.0)
		return
	if dist > 120.0 and dist < 300.0 and cooldown_left(e, "slime_leap") <= 0.0:
		cast(e, "slime_leap", player.pos, 1.0, 0.0)
		_lunge(e, player.pos, 0.25, 0.6)
		return
	if dist > 45.0:
		e.pos += dir * e.speed * dt


# Bat: keeps its distance and cycles a screech, a spit, and a dive through you.
func _ai_wisp(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	e.ai_timer -= dt
	if e.ai_timer <= 0.0:
		e.ai_timer = rng.randf_range(1.5, 3.0)
		e.ai_side = -e.ai_side
	var move: Vector2 = dir.orthogonal() * e.ai_side
	if dist > 340.0:
		move = dir
	elif dist < 210.0:
		move = -dir
	e.pos += move * e.speed * dt
	if dist < 470.0 and cooldown_left(e, "wisp_bolt") <= 0.0 and cooldown_left(e, "wisp_orb") <= 0.0 and cooldown_left(e, "wisp_dive") <= 0.0:
		var pick: int = e.ai_state % 3
		e.ai_state += 1
		if pick == 0:
			cast(e, "wisp_bolt", player.pos, 1.0, 0.0)
		elif pick == 1:
			cast(e, "wisp_orb", player.pos, 1.0, 0.0)
		else:
			cast(e, "wisp_dive", player.pos, 1.0, 0.0)
			_lunge(e, e.pos + dir * 400.0, 0.9, 0.3)


# Bone Warden: a slam up close, a wide sweep at mid range, and once it is
# below half health a quake that is only safe right next to it.
func _ai_brute(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	if e.hp < e.max_hp * 0.5 and dist < 320.0 and cooldown_left(e, "brute_quake") <= 0.0:
		cast(e, "brute_quake", e.pos + dir, 1.0, 0.0)
		return
	if dist < 115.0 and cooldown_left(e, "brute_slam") <= 0.0:
		cast(e, "brute_slam", player.pos, 1.0, 0.0)
		return
	if dist < 190.0 and cooldown_left(e, "brute_sweep") <= 0.0:
		cast(e, "brute_sweep", player.pos, 1.0, 0.0)
		return
	if dist > 70.0:
		e.pos += dir * e.speed * dt


# Bone Caller: hangs back and drops bolts on you, every third cast a wall of
# three, and blasts the ground around itself if you get close.
func _ai_mage(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	if dist < 170.0 and cooldown_left(e, "mage_nova") <= 0.0:
		cast(e, "mage_nova", e.pos + dir, 1.0, 0.0)
		return
	if dist < 560.0 and cooldown_left(e, "mage_bolt") <= 0.0:
		if e.ai_state % 3 == 2:
			for i in range(3):
				cast(e, "mage_bolt", player.pos + dir.orthogonal() * float(i - 1) * 150.0, 1.0, 0.0)
		else:
			cast(e, "mage_bolt", player.pos, 1.0, 0.0)
		e.ai_state += 1
		return
	if dist > 420.0:
		e.pos += dir * e.speed * dt
	elif dist < 280.0:
		e.pos -= dir * e.speed * dt


# Grave Stalker: steps out of the shadows behind you, throws knives from
# range, and stabs fast up close.
func _ai_stalker(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	e.ai_timer -= dt
	if dist > 170.0 and dist < 600.0 and e.ai_timer <= 0.0:
		e.ai_timer = 6.0
		var from: Vector2 = e.pos
		e.pos = player.pos - player.facing * 70.0
		_collide(e)
		events.append({"type": "blink", "from": from, "pos": e.pos})
		e.facing = (player.pos - e.pos).normalized()
		cast(e, "stalker_stab", player.pos, 1.0, 0.3)
		return
	if dist < 85.0 and cooldown_left(e, "stalker_stab") <= 0.0:
		cast(e, "stalker_stab", player.pos, 1.0, 0.0)
		return
	if dist > 200.0 and dist < 420.0 and cooldown_left(e, "stalker_knife") <= 0.0:
		for i in range(3):
			cast(e, "stalker_knife", e.pos + dir.rotated(0.3 * float(i - 1)) * 100.0, 1.0, 0.0)
		return
	if dist > 60.0:
		var approach: Vector2 = (dir + dir.orthogonal() * 0.5 * e.ai_side).normalized()
		e.pos += approach * e.speed * dt


func _ai_boss(e: Entity, dir: Vector2, dist: float, dt: float) -> void:
	if not e.enraged and e.hp < e.max_hp * 0.4:
		e.enraged = true
		events.append({"type": "enrage", "pos": e.pos})
		for i in range(2):
			var add: Entity = _spawn_enemy("wolf", e.pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * 260.0, e.camp, false)
			add.aggro = true
	var scale: float = 0.72 if e.enraged else 1.0
	e.ai_timer -= dt
	if e.ai_timer > 0.0:
		if dist > 170.0:
			e.pos += dir * e.speed * dt
		return

	var pattern: int = e.ai_state % 6
	e.ai_state += 1
	if pattern == 0:
		# Three embers: one on you, two where you might run.
		cast(e, "boss_circle", player.pos, scale, 0.0)
		for i in range(2):
			var offset: Vector2 = Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(120.0, 220.0)
			cast(e, "boss_circle", player.pos + offset, scale, 0.35 * float(i + 1))
	elif pattern == 1:
		# A cross of lines, then the diagonals.
		var base: float = dir.angle()
		for i in range(4):
			var d1: Vector2 = Vector2.RIGHT.rotated(base + float(i) * PI * 0.5)
			cast(e, "boss_line", e.pos + d1 * 100.0, scale, 0.0)
		for i in range(4):
			var d2: Vector2 = Vector2.RIGHT.rotated(base + PI * 0.25 + float(i) * PI * 0.5)
			cast(e, "boss_line", e.pos + d2 * 100.0, scale, 0.7)
	elif pattern == 2:
		# Everything is dangerous except right next to the boss.
		cast(e, "boss_ring", e.pos + dir, scale, 0.0)
	elif pattern == 4:
		# Breath: a line of fire marching out from the wyrm through where you stand.
		for i in range(6):
			cast(e, "boss_breath", e.pos + dir * (140.0 + 110.0 * float(i)), scale, 0.16 * float(i))
	elif pattern == 5:
		# Both wings at once, then straight ahead: stand in front, then move.
		cast(e, "boss_cone", e.pos + dir.orthogonal() * 100.0, scale, 0.0)
		cast(e, "boss_cone", e.pos - dir.orthogonal() * 100.0, scale, 0.0)
		cast(e, "boss_cone", player.pos, scale, 0.9)
	else:
		# A wide sweep at you, then one behind.
		cast(e, "boss_cone", player.pos, scale, 0.0)
		if e.enraged:
			cast(e, "boss_cone", e.pos - dir * 100.0, scale, 0.6)
	e.ai_timer = e.cast_left + 0.9 * scale


func _separate_enemies() -> void:
	var count: int = entities.size()
	for i in range(count):
		var a: Entity = entities[i]
		if a.team != TEAM_ENEMY or not a.alive:
			continue
		for j in range(i + 1, count):
			var b: Entity = entities[j]
			if b.team != TEAM_ENEMY or not b.alive:
				continue
			var delta: Vector2 = b.pos - a.pos
			var min_dist: float = a.radius + b.radius
			var dist: float = delta.length()
			if dist < min_dist and dist > 0.01:
				var push: Vector2 = delta / dist * (min_dist - dist) * 0.5
				if not a.is_boss:
					a.pos -= push
				if not b.is_boss:
					b.pos += push


# ------------------------------------------------------------ spawning

func _spawn_enemy(kind: String, spot: Vector2, camp_id: String, respawns: bool) -> Entity:
	var def: Dictionary = Skills.ENEMIES[kind]
	var e: Entity = Entity.new()
	e.id = _new_id()
	e.kind = kind
	e.team = TEAM_ENEMY
	e.max_hp = def.get("hp", 50.0)
	e.hp = e.max_hp
	e.speed = def.get("speed", 100.0)
	e.radius = def.get("radius", 16.0)
	e.is_boss = def.get("ai", kind) == "boss"
	e.ai_side = 1.0 if rng.randf() < 0.5 else -1.0
	e.ai_timer = rng.randf_range(0.6, 1.6)
	e.pos = spot
	e.home = spot
	e.camp = camp_id
	e.respawns = respawns
	e.facing = Vector2.RIGHT.rotated(rng.randf() * TAU)
	if e.is_boss:
		var camp: Dictionary = camp_by_id(camp_id)
		e.pos = camp.get("pos", spot)
		e.home = e.pos
	entities.append(e)
	events.append({"type": "spawn", "pos": e.pos, "kind": kind})
	return e


# Only the camps near the hero are populated. A camp fills when you come within
# reach and empties again once you are far away and nothing there is fighting,
# so a world full of creatures costs no more than the part you are in.
const CAMP_WAKE: float = 5200.0
const CAMP_SLEEP: float = 8200.0
var live_camps: Dictionary = {}
var _camp_check: int = 0


func _wake_camps() -> void:
	for camp: Dictionary in Skills.CAMPS:
		var id: String = camp["id"]
		var away: float = player.pos.distance_to(camp["pos"]) if player != null else INF
		if not live_camps.has(id):
			if away < CAMP_WAKE:
				live_camps[id] = true
				var spawns: Dictionary = camp["spawns"]
				for kind: String in spawns.keys():
					for i in range(int(spawns[kind])):
						_spawn_enemy(kind, _camp_spot(camp), id, true)
		elif away > CAMP_SLEEP:
			var busy: bool = false
			for e: Entity in entities:
				if e.camp == id and e.team == TEAM_ENEMY and e.alive and e.aggro:
					busy = true
					break
			if busy:
				continue
			var kept: Array = []
			for e: Entity in entities:
				if not (e.camp == id and e.team == TEAM_ENEMY):
					kept.append(e)
			entities = kept
			var waiting: Array = []
			for entry: Dictionary in respawn_queue:
				if entry["camp"] != id:
					waiting.append(entry)
			respawn_queue = waiting
			live_camps.erase(id)


# ------------------------------------------------------------ the wilds
# Away from the camps the land is not empty. The country is divided into
# squares; the ones around the hero hold small packs of whatever lives in that
# part of the world, and are emptied again once the hero has moved on.
const WILD_CELL: float = 2300.0
var wild_cells: Dictionary = {}
const WILD_NEAR_TOWN: Array = ["deer", "bunny", "chicken", "pig", "sheep", "frog", "rat"]
const WILD_BEACH: Array = ["crab", "crab", "rat"]
const WILD_MIDDLE: Array = ["frog", "snake", "mushnub", "wasp", "greywolf", "slime", "deer", "bunny", "horse", "wolf", "spider"]
const WILD_NORTH: Array = ["greywolf", "greywolf", "deer", "yeti", "wisp", "rat", "bunny"]
const WILD_EAST: Array = ["orc", "wasp", "horse", "cyclops", "snake", "wolf", "pig"]
const WILD_SOUTH: Array = ["cactoro", "snake", "skullghost", "ghost", "stalker", "frog", "sheep"]
const WILD_WEST: Array = ["spider", "bear", "mushnub", "treant", "greywolf", "deer", "mage"]
# Big creatures walk alone; the rest come in packs.
const WILD_LONERS: Array = ["yeti", "cyclops", "bear", "treant", "horse"]


func _wild_table(spot: Vector2) -> Array:
	if spot.y < Trades.BEACH_Y + 1400.0:
		return WILD_BEACH
	if spot.length() < 4200.0:
		return WILD_NEAR_TOWN
	if spot.y < -9000.0 and absf(spot.x) < -spot.y:
		return WILD_NORTH
	if spot.x > 9000.0 and absf(spot.y) <= spot.x:
		return WILD_EAST
	if spot.y > 9000.0 and absf(spot.x) < spot.y:
		return WILD_SOUTH
	if spot.x < -9000.0:
		return WILD_WEST
	return WILD_MIDDLE


func _tick_wild() -> void:
	var here: Vector2i = Vector2i(int(floor(player.pos.x / WILD_CELL)), int(floor(player.pos.y / WILD_CELL)))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var key: Vector2i = here + Vector2i(dx, dy)
			if wild_cells.has(key):
				continue
			wild_cells[key] = true
			var dice: RandomNumberGenerator = RandomNumberGenerator.new()
			dice.seed = hash(key) + 5150
			var tag: String = "wild:" + str(key.x) + ":" + str(key.y)
			for pack in range(dice.randi_range(1, 3)):
				var centre: Vector2 = (Vector2(key) + Vector2(dice.randf_range(0.12, 0.88), dice.randf_range(0.12, 0.88))) * WILD_CELL
				# Not in town, camps, water, the sea or on top of the hero.
				if absf(centre.x) > Skills.WORLD_HALF - 300.0 or absf(centre.y) > Skills.WORLD_HALF - 300.0:
					continue
				if centre.y < Trades.WATER_Y + 150.0 or centre.distance_to(player.pos) < 520.0:
					continue
				if centre.distance_to(Skills.TOWN["pos"]) < float(Skills.TOWN["radius"]) + 500.0 or near_river(centre, 120.0) or _in_pond(centre, 120.0):
					continue
				var crowded: bool = false
				for camp: Dictionary in Skills.CAMPS:
					if centre.distance_to(camp["pos"]) < float(camp["radius"]) + 450.0:
						crowded = true
						break
				for hub: Dictionary in Skills.HUBS:
					if centre.distance_to(hub["pos"]) < float(hub["radius"]) + 650.0:
						crowded = true
						break
				if crowded:
					continue
				var table: Array = _wild_table(centre)
				var kind: String = table[dice.randi_range(0, table.size() - 1)]
				var many: int = 1 if kind in WILD_LONERS else dice.randi_range(2, 3)
				for i in range(many):
					var spot: Vector2 = centre + Vector2(dice.randf_range(-130.0, 130.0), dice.randf_range(-130.0, 130.0))
					var beast: Entity = _spawn_enemy(kind, spot, tag + ":" + str(pack), false)
					beast.home = spot
					_collide(beast)
	# Empty the squares the hero has left behind, unless something there is mid-fight.
	for key: Vector2i in wild_cells.keys():
		if absi(key.x - here.x) <= 2 and absi(key.y - here.y) <= 2:
			continue
		var prefix: String = "wild:" + str(key.x) + ":" + str(key.y) + ":"
		var fighting: bool = false
		for e: Entity in entities:
			if e.aggro and e.alive and e.camp.begins_with(prefix):
				fighting = true
				break
		if fighting:
			continue
		var kept: Array = []
		for e: Entity in entities:
			if not e.camp.begins_with(prefix):
				kept.append(e)
		entities = kept
		wild_cells.erase(key)


func _tick_respawns(dt: float) -> void:
	_camp_check += 1
	if _camp_check % 20 == 0:
		_wake_camps()
		_tick_wild()
	var keep: Array = []
	for entry: Dictionary in respawn_queue:
		entry["left"] -= dt
		if entry["left"] > 0.0:
			keep.append(entry)
			continue
		var camp: Dictionary = camp_by_id(entry["camp"])
		if camp.is_empty() or not live_camps.has(entry["camp"]):
			continue
		_spawn_enemy(entry["kind"], _camp_spot(camp), entry["camp"], true)
	respawn_queue = keep


# -------------------------------------------------------------- quests

func current_quest() -> Dictionary:
	if quest_index >= Skills.QUESTS.size():
		return {}
	return Skills.QUESTS[quest_index]


# The closest person in town within talking distance, or an empty dictionary.
func nearest_npc() -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = TALK_RANGE
	if not player.alive:
		return best
	for npc: Dictionary in Skills.NPCS:
		var npc_pos: Vector2 = npc["pos"]
		var dist: float = player.pos.distance_to(npc_pos)
		if dist < best_dist:
			best_dist = dist
			best = npc
	return best


# The stat value of what is worn in a slot, or 0 if the slot is empty.
func equipped_value(slot: String) -> float:
	if slot == "Ring":
		# Two ring fingers: a new ring is an upgrade if it beats the weaker one.
		if not equipment.has("Ring") or not equipment.has("Ring 2"):
			return 0.0
		return minf(equipment["Ring"]["value"], equipment["Ring 2"]["value"])
	if not equipment.has(slot):
		return 0.0
	return equipment[slot]["value"]


# Where an item would be worn. Rings fill an empty finger first, then replace
# whichever ring is weaker.
func wear_slot(item: Dictionary) -> String:
	var slot: String = item["slot"]
	if slot != "Ring":
		return slot
	if not equipment.has("Ring"):
		return "Ring"
	if not equipment.has("Ring 2"):
		return "Ring 2"
	return "Ring" if float(equipment["Ring"]["value"]) <= float(equipment["Ring 2"]["value"]) else "Ring 2"


func make_item(slot: String, rarity: int) -> Dictionary:
	var table: Dictionary = Skills.ITEM_STATS[slot]
	var values: Array = table["values"]
	var base: float = values[rarity]
	var value: float = base * rng.randf_range(0.85, 1.2)
	if table["stat"] == "hp":
		value = round(value)
	else:
		value = snappedf(value, 0.01)
	var names: Array = Skills.ITEM_NAMES[slot]
	var noun: String = names[rng.randi_range(0, names.size() - 1)]
	if slot == "Weapon" and class_id != "":
		# Weapons are named for the class holding them: a Paladin finds swords.
		noun = Skills.CLASSES[class_id]["weapon"]
	var item_name: String = str(Skills.RARITY_PREFIX[rarity]) + " " + noun
	return Skills.add_bonus({"name": item_name, "slot": slot, "rarity": rarity, "stat": table["stat"], "value": value})


# Put an item in the bags. If it beats what is worn, wear it straight away.
# With full bags it is salvaged for gold instead. Returns what happened.
func give_item(item: Dictionary) -> String:
	var better: bool = item["value"] > equipped_value(item["slot"]) and item["stat"] == Skills.ITEM_STATS[item["slot"]]["stat"]
	var slot: String = wear_slot(item)
	if better:
		if equipment.has(slot):
			if inventory.size() < Skills.INVENTORY_SIZE:
				inventory.append(equipment[slot])
			else:
				gold += Skills.SALVAGE_GOLD[equipment[slot]["rarity"]]
		equipment[slot] = item
		recalc_stats()
		return "equipped"
	if inventory.size() >= Skills.INVENTORY_SIZE:
		gold += Skills.SALVAGE_GOLD[item["rarity"]]
		return "salvaged"
	inventory.append(item)
	return "bagged"


func equip_from_bag(index: int) -> void:
	if index < 0 or index >= inventory.size():
		return
	var item: Dictionary = inventory[index]
	var slot: String = wear_slot(item)
	inventory.remove_at(index)
	if equipment.has(slot):
		inventory.append(equipment[slot])
	equipment[slot] = item
	var ratio: float = player.hp / maxf(1.0, player.max_hp)
	recalc_stats()
	player.hp = minf(player.max_hp, maxf(player.hp, player.max_hp * ratio))
	events.append({"type": "equipped", "name": item["name"], "rarity": item["rarity"], "slot": slot, "pos": player.pos})


func unequip(slot: String) -> void:
	if not equipment.has(slot) or inventory.size() >= Skills.INVENTORY_SIZE:
		return
	inventory.append(equipment[slot])
	equipment.erase(slot)
	recalc_stats()


func salvage(index: int) -> void:
	if index < 0 or index >= inventory.size():
		return
	var item: Dictionary = inventory[index]
	var value: int = Skills.SALVAGE_GOLD[item["rarity"]]
	inventory.remove_at(index)
	gold += value
	events.append({"type": "salvaged", "name": item["name"], "gold": value, "pos": player.pos})


func _buy(index: int) -> void:
	var shop: Dictionary = Skills.SHOPS[shop_open]
	var stock: Array = shop["stock"]
	if index < 0 or index >= stock.size():
		return
	var entry: Dictionary = stock[index]
	var slot: String = shop["slot"]
	var cost: int = entry["cost"]
	var value: float = entry["value"]
	if value <= equipped_value(slot):
		events.append({"type": "shop_msg", "text": "You already have that or better"})
		return
	if gold < cost:
		events.append({"type": "shop_msg", "text": "Not enough gold. You need " + str(cost - gold) + " more"})
		return
	gold -= cost
	var item: Dictionary = Skills.add_bonus({"name": entry["name"], "slot": slot, "rarity": entry["rarity"], "stat": shop["stat"], "value": value})
	give_item(item)
	events.append({"type": "bought", "name": entry["name"], "text": Skills.stat_text(shop["stat"], value), "pos": player.pos})


# Where the player should head next: the NPC, or the camp for the active quest.
func objective_pos() -> Vector2:
	var quest: Dictionary = current_quest()
	if quest.is_empty() or quest_stage != 1:
		return Skills.NPC["pos"]
	return place_pos(quest["camp"])


func _talk() -> void:
	var quest: Dictionary = current_quest()
	if quest.is_empty():
		events.append({"type": "talk", "text": "That is all the work I have. For now."})
		return
	if quest_stage == 0:
		quest_stage = 1
		quest_progress = 0
		events.append({"type": "quest_accept", "title": quest["title"], "text": quest["text"]})
	elif quest_stage == 1:
		events.append({"type": "talk", "text": quest["text"]})
	else:
		var reward: int = quest["gold"]
		var rarity: int = quest["rarity"]
		var slots: Array = Skills.GEAR_SLOTS
		var item: Dictionary = make_item(slots[rng.randi_range(0, slots.size() - 1)], rarity)
		gold += reward
		give_item(item)
		events.append({
			"type": "quest_done", "title": quest["title"], "gold": reward,
			"rarity": rarity, "name": item["name"], "pos": player.pos,
		})
		var xp_reward: int = quest.get("xp", 0)
		add_xp(xp_reward)
		quest_index += 1
		quest_stage = 0
		quest_progress = 0


# ------------------------------------------------------------ bounties
# Work offered at the friendly stops. Each can be taken alongside the main
# quest and done again and again; the gear reward comes the first time only.
# By the id of the person offering it: {stage (0 not taken, 1 hunting, 2 done), done, times}
var bounties: Dictionary = {}


func bounty_state(npc_id: String) -> Dictionary:
	return bounties.get(npc_id, {"stage": 0, "done": 0, "times": 0})


func _talk_bounty(npc: Dictionary) -> void:
	var job: Dictionary = npc["bounty"]
	var state: Dictionary = bounty_state(npc["id"])
	if int(state["stage"]) == 0:
		state["stage"] = 1
		state["done"] = 0
		bounties[npc["id"]] = state
		events.append({"type": "quest_accept", "title": job["title"], "text": job["text"]})
	elif int(state["stage"]) == 1:
		events.append({"type": "talk", "text": str(job["text"]) + "  (" + str(int(state["done"])) + " / " + str(int(job["count"])) + ")"})
	else:
		var reward: int = job["gold"]
		gold += reward
		var item_name: String = ""
		var rarity: int = job["rarity"]
		if int(state["times"]) == 0:
			var slots: Array = Skills.GEAR_SLOTS
			var item: Dictionary = make_item(slots[rng.randi_range(0, slots.size() - 1)], rarity)
			give_item(item)
			item_name = item["name"]
		events.append({"type": "quest_done", "title": job["title"], "gold": reward, "rarity": rarity, "name": item_name, "pos": player.pos})
		add_xp(int(job["xp"]))
		state["stage"] = 0
		state["done"] = 0
		state["times"] = int(state["times"]) + 1
		bounties[npc["id"]] = state


func _bounty_kill(kind: String) -> void:
	for npc: Dictionary in Skills.NPCS:
		if npc["role"] != "bounty" or not bounties.has(npc["id"]):
			continue
		var state: Dictionary = bounties[npc["id"]]
		var job: Dictionary = npc["bounty"]
		if int(state["stage"]) != 1 or job["kind"] != kind:
			continue
		state["done"] = int(state["done"]) + 1
		if int(state["done"]) >= int(job["count"]):
			state["done"] = int(job["count"])
			state["stage"] = 2
			events.append({"type": "quest_ready", "title": job["title"]})
		else:
			events.append({"type": "quest_progress", "pos": player.pos, "done": int(state["done"]), "needed": int(job["count"])})


func _quest_kill(kind: String) -> void:
	_bounty_kill(kind)
	var quest: Dictionary = current_quest()
	if quest.is_empty() or quest_stage != 1 or quest["kind"] != kind:
		return
	quest_progress += 1
	var needed: int = quest["count"]
	if quest_progress >= needed:
		quest_progress = needed
		quest_stage = 2
		events.append({"type": "quest_ready", "title": quest["title"]})
	else:
		events.append({"type": "quest_progress", "pos": player.pos, "done": quest_progress, "needed": needed})


# ---------------------------------------------------------------- loot

func _drop_loot(e: Entity) -> void:
	if e.kind != "dummy" and Skills.ENEMIES[e.kind].get("passive", false):
		for i in range(rng.randi_range(1, 2)):
			var hide: Loot = _new_loot(e.pos)
			hide.kind = "mat"
			hide.name = "hide"
			loot.append(hide)
		return
	var orbs: int = rng.randi_range(2, 4)
	if e.is_boss:
		orbs = 18
	elif Skills.ENEMIES[e.kind].get("ai", e.kind) == "brute":
		orbs = rng.randi_range(4, 7)
	for i in range(orbs):
		var g: Loot = _new_loot(e.pos)
		g.kind = "gold"
		g.amount = rng.randi_range(1, 5)
		loot.append(g)
	var chance: float = Skills.ITEM_CHANCE.get(e.kind, 0.2)
	var drops: int = 3 if e.is_boss else 1
	for i in range(drops):
		if rng.randf() > chance:
			continue
		var item: Loot = _new_loot(e.pos)
		item.kind = "item"
		item.rarity = _roll_rarity(e.is_boss)
		loot.append(item)


func _new_loot(origin: Vector2) -> Loot:
	var l: Loot = Loot.new()
	l.id = _new_id()
	l.pos = origin
	l.vel = Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(160.0, 380.0)
	return l


func _roll_rarity(boss_drop: bool) -> int:
	var roll: float = rng.randf()
	if boss_drop:
		return 3 if roll < 0.35 else 2
	if roll < 0.03:
		return 3
	if roll < 0.13:
		return 2
	if roll < 0.40:
		return 1
	return 0


func _tick_loot(dt: float) -> void:
	var keep: Array = []
	for l: Loot in loot:
		l.age += dt
		var to_player: Vector2 = player.pos - l.pos
		var dist: float = to_player.length()
		if l.age > 0.45 and dist < 150.0 and player.alive:
			# Magnet: loot flies to you once you are close.
			l.vel = l.vel.move_toward(to_player.normalized() * 720.0, 3200.0 * dt)
		else:
			l.vel = l.vel.move_toward(Vector2.ZERO, 700.0 * dt)
		l.pos += l.vel * dt
		var fetched: bool = pet_active != "" and l.age > 0.45 and l.pos.distance_to(pet_pos) < 34.0
		if (fetched or (l.age > 0.45 and dist < 26.0)) and player.alive:
			_pickup(l)
		else:
			keep.append(l)
	loot = keep


func _pickup(l: Loot) -> void:
	var item_name: String = ""
	var result: String = ""
	if l.kind == "mat":
		materials[l.name] += l.amount
		events.append({"type": "material", "pos": player.pos, "mat": l.name, "amount": l.amount})
		add_trade_xp("skinning", Trades.SKIN_XP)
		_roll_pet("skinning")
		return
	if l.kind == "gold":
		gold += l.amount
	else:
		var slots: Array = Skills.GEAR_SLOTS
		var item: Dictionary = make_item(slots[rng.randi_range(0, slots.size() - 1)], l.rarity)
		item_name = item["name"]
		result = give_item(item)
	events.append({
		"type": "pickup", "pos": player.pos, "kind": l.kind, "amount": l.amount,
		"rarity": l.rarity, "name": item_name, "result": result,
	})

# -------------------------------------------------------------- trades

func add_trade_xp(trade: String, amount: int) -> void:
	if trade_level[trade] >= Trades.MAX_LEVEL:
		return
	trade_xp[trade] += amount
	while trade_level[trade] < Trades.MAX_LEVEL and trade_xp[trade] >= Trades.xp_needed(trade_level[trade]):
		trade_xp[trade] -= Trades.xp_needed(trade_level[trade])
		trade_level[trade] += 1
		events.append({"type": "trade_level", "trade": trade, "name": Trades.TRADES[trade]["name"], "level": trade_level[trade], "pos": player.pos})


func find_node(id: int) -> Dictionary:
	for node: Dictionary in nodes:
		if node["id"] == id:
			return node
	return {}


# The closest tree or ore vein in reach that still has something to give.
func nearest_node() -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = 100000.0
	if not player.alive:
		return best
	for node: Dictionary in nodes:
		if int(node["charges"]) <= 0:
			continue
		var node_pos: Vector2 = node["pos"]
		var reach: float = Trades.GATHER_RANGE + float(Trades.NODES[node["kind"]]["radius"])
		var dist: float = player.pos.distance_to(node_pos)
		if dist < reach and dist < best_dist:
			best_dist = dist
			best = node
	return best


func nearest_station() -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = Trades.STATION_RANGE
	if not player.alive:
		return best
	for station: Dictionary in Trades.STATIONS:
		var station_pos: Vector2 = station["pos"]
		var dist: float = player.pos.distance_to(station_pos)
		if dist < best_dist:
			best_dist = dist
			best = station
	return best


func _start_gather(node: Dictionary) -> void:
	var def: Dictionary = Trades.NODES[node["kind"]]
	gather_node = node["id"]
	gather_total = Trades.gather_time(trade_level[def["trade"]])
	gather_left = gather_total
	shop_open = ""
	craft_open = ""
	events.append({"type": "gather_start", "pos": node["pos"], "kind": node["kind"]})


# Keep swinging at the node until it runs out or the player walks off.
func _tick_gather(dt: float) -> void:
	if gather_node == 0:
		return
	var node: Dictionary = find_node(gather_node)
	if node.is_empty() or int(node["charges"]) <= 0 or not player.alive:
		gather_node = 0
		return
	var node_pos: Vector2 = node["pos"]
	var def: Dictionary = Trades.NODES[node["kind"]]
	var to_node: Vector2 = node_pos - player.pos
	if to_node.length() > Trades.GATHER_RANGE + float(def["radius"]) + 20.0:
		gather_node = 0
		return
	if to_node.length() > 1.0:
		player.facing = to_node.normalized()
	var before: float = gather_left
	gather_left -= dt
	# A visible chop or strike roughly every 0.7 seconds.
	if int(before / 0.7) != int(gather_left / 0.7):
		events.append({"type": "gather_hit", "pos": node_pos, "kind": node["kind"], "id": node["id"]})
	if gather_left > 0.0:
		return
	var mat: String = def["gives"]
	materials[mat] += 1
	node["charges"] = int(node["charges"]) - 1
	events.append({"type": "material", "pos": player.pos, "mat": mat, "amount": 1})
	add_trade_xp(def["trade"], def["xp"])
	_roll_pet(def["trade"])
	if int(node["charges"]) <= 0:
		node["left"] = def["respawn"]
		gather_node = 0
		events.append({"type": "node_spent", "pos": node_pos, "kind": node["kind"]})
	else:
		gather_total = Trades.gather_time(trade_level[def["trade"]])
		gather_left = gather_total


func _tick_nodes(dt: float) -> void:
	for node: Dictionary in nodes:
		if int(node["charges"]) > 0:
			continue
		node["left"] = float(node["left"]) - dt
		if float(node["left"]) <= 0.0:
			node["charges"] = Trades.NODES[node["kind"]]["charges"]
			events.append({"type": "node_back", "pos": node["pos"], "kind": node["kind"]})


func can_craft(recipe: Dictionary) -> bool:
	var needs: Dictionary = recipe["needs"]
	for key in needs.keys():
		if int(materials.get(key, 0)) < int(needs[key]):
			return false
	return true


func _craft(index: int) -> void:
	var recipes: Array = Trades.RECIPES[craft_open]
	if index < 0 or index >= recipes.size():
		return
	var recipe: Dictionary = recipes[index]
	if not can_craft(recipe):
		events.append({"type": "shop_msg", "text": "You need " + Trades.needs_text(recipe["needs"])})
		return
	var station: Dictionary = nearest_station()
	var trade: String = station["trade"]
	var needs: Dictionary = recipe["needs"]
	for key in needs.keys():
		materials[key] -= int(needs[key])
	if recipe.has("makes"):
		var made: String = recipe["makes"]
		materials[made] += 1
		events.append({"type": "material", "pos": player.pos, "mat": made, "amount": 1})
	else:
		# Crafted gear always lands at the top of its tier, so a trained
		# crafter out-makes what the shops sell.
		var rarity: int = Trades.craft_rarity(trade_level[trade])
		var item: Dictionary = make_item(recipe["slot"], rarity)
		var base: float = Skills.ITEM_STATS[item["slot"]]["values"][rarity]
		item["value"] = base * 1.25
		if item["stat"] == "hp":
			item["value"] = round(item["value"])
		var outcome: String = give_item(item)
		events.append({"type": "crafted", "pos": player.pos, "name": item["name"], "rarity": rarity, "result": outcome})
	add_trade_xp(trade, recipe["xp"])
	_roll_pet(trade)


# ------------------------------------------------------- other players
# Party, trading and the auction house. Until the game is online the other
# "players" are simulated adventurers who stand in town, but every action goes
# through the same commands a real second player would send, so these rules
# move to the server unchanged.

const ADVENTURERS: Array = [
	{"name": "Kira", "class": "ranger", "pos": Vector2(368.0, -64.0)},
	{"name": "Tobren", "class": "paladin", "pos": Vector2(-240.0, 176.0)},
	{"name": "Sable", "class": "assassin", "pos": Vector2(320.0, 96.0)},
	{"name": "Wynn", "class": "priest", "pos": Vector2(48.0, -304.0)},
]
const PARTY_MAX: int = 3
const SHARE_RANGE: float = 1000.0
const AH_FAIR: Array = [20, 60, 160, 420]
const AH_CUT: float = 0.05
const AH_MY_MAX: int = 6
const AH_SELLERS: Array = ["Brask", "Ilsa", "Quillon", "Merrow", "Dax", "Oriel", "Fenn", "Thessaly"]


func _item_for(cls: String, slot: String, rarity: int) -> Dictionary:
	var keep: String = class_id
	class_id = cls
	var item: Dictionary = make_item(slot, rarity)
	class_id = keep
	return item


func _spawn_adventurers() -> void:
	for def: Dictionary in ADVENTURERS:
		var a: Entity = Entity.new()
		a.id = _new_id()
		a.kind = "ally"
		a.team = TEAM_PLAYER
		a.name = def["name"]
		a.ally_class = def["class"]
		var cls: Dictionary = Skills.CLASSES[a.ally_class]
		a.max_hp = cls.get("hp", 100.0)
		a.hp = a.max_hp
		a.speed = cls.get("speed", 265.0)
		a.pos = def["pos"]
		a.home = a.pos
		a.damage_mult = 0.6
		a.facing = (Vector2(0.0, 60.0) - a.pos).normalized()
		a.purse = rng.randi_range(120, 400)
		a.gear["Weapon"] = _item_for(a.ally_class, "Weapon", 0)
		for i in range(3):
			var slots: Array = Skills.GEAR_SLOTS
			a.bag.append(_item_for(a.ally_class, slots[rng.randi_range(0, slots.size() - 1)], rng.randi_range(0, 2)))
		entities.append(a)
	for i in range(8):
		_ah_add_listing()


func find_ally(id: int) -> Entity:
	for e: Entity in entities:
		if e.id == id and e.kind == "ally":
			return e
	return null


func in_party(id: int) -> bool:
	return party.has(id)


func party_members() -> Array:
	var out: Array = []
	for id in party:
		var a: Entity = find_ally(id)
		if a != null:
			out.append(a)
	return out


func nearest_adventurer() -> Entity:
	var best: Entity = null
	var best_dist: float = TALK_RANGE
	if not player.alive:
		return best
	for e: Entity in entities:
		if e.kind != "ally" or not e.alive:
			continue
		var dist: float = player.pos.distance_to(e.pos)
		if dist < best_dist:
			best_dist = dist
			best = e
	return best


func ui_busy() -> bool:
	return social_open != 0 or not trade.is_empty() or auction_open


# Everything the player asked for this tick to do with other players.
func _tick_social(cmd: Dictionary) -> void:
	var close: bool = cmd.get("close_ui", false)
	if close:
		social_open = 0
		trade = {}
		auction_open = false
	if social_open != 0:
		var who: Entity = find_ally(social_open)
		if who == null or not who.alive or who.pos.distance_to(player.pos) > TALK_RANGE + 40.0:
			social_open = 0
		else:
			var pick: int = cmd.get("social", 0)
			if pick == 1:
				_toggle_party(who)
				social_open = 0
			elif pick == 2:
				_open_trade(who)
				social_open = 0
	if not trade.is_empty():
		var partner: Entity = find_ally(trade["with"])
		if partner == null or not partner.alive or partner.pos.distance_to(player.pos) > TALK_RANGE + 60.0:
			trade = {}
		else:
			var toggle: int = cmd.get("trade_toggle", -1)
			if toggle >= 0 and toggle < inventory.size():
				var mine: Array = trade["mine"]
				if mine.has(toggle):
					mine.erase(toggle)
				else:
					mine.append(toggle)
				_trade_changed(partner)
			var shift: int = cmd.get("adjust", 0)
			if shift != 0:
				trade["my_gold"] = clampi(int(trade["my_gold"]) + shift * 10, 0, gold)
				_trade_changed(partner)
			var accept: bool = cmd.get("trade_accept", false)
			if accept:
				trade["my_ok"] = true
				if trade["their_ok"]:
					_finish_trade(partner)
	if auction_open:
		var keeper: Dictionary = nearest_npc()
		if keeper.is_empty() or keeper["role"] != "auction":
			auction_open = false
		else:
			var step: int = cmd.get("adjust", 0)
			ah_price_shift = clampi(ah_price_shift + step, -5, 20)
			var buy_id: int = cmd.get("ah_buy", 0)
			if buy_id > 0:
				_ah_click(buy_id)
			var list_index: int = cmd.get("ah_list", -1)
			if list_index >= 0:
				_ah_list(list_index)


func _toggle_party(a: Entity) -> void:
	if party.has(a.id):
		party.erase(a.id)
		events.append({"type": "party", "text": str(a.name) + " left your party", "pos": a.pos})
		return
	if party.size() >= PARTY_MAX:
		events.append({"type": "shop_msg", "text": "Your party is full"})
		return
	party.append(a.id)
	a.max_hp = float(Skills.CLASSES[a.ally_class].get("hp", 100.0)) + Skills.HP_PER_LEVEL * float(level - 1)
	a.hp = a.max_hp
	events.append({"type": "party", "text": str(a.name) + " joined your party", "pos": a.pos})


# ------------------------------------------------------------- trading
# Both sides put up items and gold. Changing anything clears both ticks, and
# nothing moves until both have accepted the same offer.

func trade_value(item: Dictionary) -> int:
	return int(AH_FAIR[item["rarity"]])


func _open_trade(a: Entity) -> void:
	var theirs: Array = []
	for i in range(mini(2, a.bag.size())):
		theirs.append(a.bag[i])
	trade = {"with": a.id, "mine": [], "my_gold": 0, "theirs": theirs, "their_gold": 0, "my_ok": false, "their_ok": false, "note": ""}
	_trade_changed(a)


func _trade_changed(a: Entity) -> void:
	trade["my_ok"] = false
	var mine_value: int = trade["my_gold"]
	for index in trade["mine"]:
		mine_value += trade_value(inventory[index])
	var their_value: int = trade["their_gold"]
	for item in trade["theirs"]:
		their_value += trade_value(item)
	# The simulated player accepts anything close to fair.
	var wanted: int = int(ceil(float(their_value) * 0.8))
	trade["their_ok"] = mine_value >= wanted and mine_value + their_value > 0
	if trade["their_ok"]:
		trade["note"] = str(a.name) + " accepts this trade"
	elif mine_value + their_value <= 0:
		trade["note"] = "Nothing offered yet"
	else:
		trade["note"] = str(a.name) + " wants about " + str(wanted - mine_value) + " more gold of value"


func _finish_trade(a: Entity) -> void:
	var mine: Array = trade["mine"]
	var theirs: Array = trade["theirs"]
	if inventory.size() - mine.size() + theirs.size() > Skills.INVENTORY_SIZE:
		trade["my_ok"] = false
		trade["note"] = "Your bags are too full for this trade"
		return
	var sorted: Array = mine.duplicate()
	sorted.sort()
	sorted.reverse()
	for index in sorted:
		a.bag.append(inventory[index])
		inventory.remove_at(index)
	for item in theirs:
		a.bag.erase(item)
		inventory.append(item)
	var paid: int = trade["my_gold"]
	gold -= paid
	a.purse += paid
	events.append({"type": "trade_done", "name": a.name, "gave": mine.size(), "got": theirs.size(), "gold": paid, "pos": player.pos})
	trade = {}


# -------------------------------------------------------- auction house
# Listings are {id, item, price, seller, left, mine}. Other sellers and buyers
# are simulated: stock turns over, and your listings sell faster the closer
# the price is to fair.

func ah_fair(item: Dictionary) -> int:
	return int(AH_FAIR[item["rarity"]])


func ah_list_price(item: Dictionary) -> int:
	return maxi(1, int(round(float(ah_fair(item)) * (1.0 + 0.1 * float(ah_price_shift)))))


func _ah_add_listing() -> void:
	var slots: Array = Skills.GEAR_SLOTS
	var classes: Array = Skills.CLASS_ORDER
	var roll: float = rng.randf()
	var rarity: int = 0
	if roll < 0.08:
		rarity = 3
	elif roll < 0.3:
		rarity = 2
	elif roll < 0.65:
		rarity = 1
	var item: Dictionary = _item_for(classes[rng.randi_range(0, classes.size() - 1)], slots[rng.randi_range(0, slots.size() - 1)], rarity)
	var price: int = int(round(float(ah_fair(item)) * rng.randf_range(0.8, 1.5)))
	listings.append({"id": _new_id(), "item": item, "price": price, "seller": AH_SELLERS[rng.randi_range(0, AH_SELLERS.size() - 1)], "left": rng.randf_range(90.0, 300.0), "mine": false})


func my_listing_count() -> int:
	var count: int = 0
	for l: Dictionary in listings:
		if l["mine"]:
			count += 1
	return count


func _tick_auction(dt: float) -> void:
	ah_timer -= dt
	if ah_timer <= 0.0:
		ah_timer = rng.randf_range(15.0, 35.0)
		if listings.size() - my_listing_count() < 10:
			_ah_add_listing()
	var keep: Array = []
	for l: Dictionary in listings:
		l["left"] = float(l["left"]) - dt
		if l["mine"]:
			var keenness: float = clampf(float(ah_fair(l["item"])) / maxf(1.0, float(l["price"])), 0.15, 2.0)
			if rng.randf() < 0.035 * keenness * keenness * dt:
				var earned: int = int(round(float(l["price"]) * (1.0 - AH_CUT)))
				gold += earned
				events.append({"type": "ah_sold", "name": l["item"]["name"], "gold": earned, "pos": player.pos})
				continue
			if float(l["left"]) <= 0.0:
				if inventory.size() < Skills.INVENTORY_SIZE:
					inventory.append(l["item"])
					events.append({"type": "shop_msg", "text": str(l["item"]["name"]) + " did not sell and is back in your bags"})
					continue
				l["left"] = 30.0
		elif float(l["left"]) <= 0.0:
			continue
		keep.append(l)
	listings = keep


# Clicking a listing buys it, or takes it down if it is yours.
func _ah_click(id: int) -> void:
	for l: Dictionary in listings:
		if l["id"] != id:
			continue
		if inventory.size() >= Skills.INVENTORY_SIZE:
			events.append({"type": "shop_msg", "text": "Your bags are full"})
			return
		if l["mine"]:
			listings.erase(l)
			inventory.append(l["item"])
			events.append({"type": "shop_msg", "text": "Listing taken down"})
			return
		var price: int = l["price"]
		if gold < price:
			events.append({"type": "shop_msg", "text": "Not enough gold. You need " + str(price - gold) + " more"})
			return
		gold -= price
		listings.erase(l)
		inventory.append(l["item"])
		events.append({"type": "ah_bought", "name": l["item"]["name"], "rarity": l["item"]["rarity"], "gold": price, "pos": player.pos})
		return


func _ah_list(index: int) -> void:
	if index < 0 or index >= inventory.size():
		return
	if my_listing_count() >= AH_MY_MAX:
		events.append({"type": "shop_msg", "text": "You can have " + str(AH_MY_MAX) + " listings at once"})
		return
	var item: Dictionary = inventory[index]
	var price: int = ah_list_price(item)
	inventory.remove_at(index)
	listings.append({"id": _new_id(), "item": item, "price": price, "seller": "You", "left": 240.0, "mine": true})
	events.append({"type": "shop_msg", "text": "Listed " + str(item["name"]) + " for " + str(price) + " gold"})


# ---------------------------------------------------------------- party

func _skill_reach(def: Dictionary) -> float:
	var at_target: bool = def.get("at_target", false)
	if at_target:
		return def.get("cast_range", 300.0)
	var reach: float = maxf(def.get("length", 0.0), def.get("radius", 0.0))
	return maxf(reach, 60.0)


func _tick_allies(dt: float) -> void:
	var current: Array = entities.duplicate()
	for a: Entity in current:
		if a.kind != "ally":
			continue
		var grouped: bool = party.has(a.id)
		if not a.alive:
			# Downed: back on their feet after a rest.
			a.downed -= dt
			if a.downed <= 0.0:
				a.alive = true
				a.hp = a.max_hp * 0.5
				a.pos = player.pos + Vector2(40.0, 0.0) if grouped else a.home
				events.append({"type": "party", "text": str(a.name) + " is back up", "pos": a.pos})
			continue
		if not grouped:
			# Not with you: head back to their spot in town.
			var to_home: Vector2 = a.home - a.pos
			if to_home.length() > 20.0:
				a.facing = to_home.normalized()
				a.pos += a.facing * a.speed * dt
				_collide(a)
			a.hp = minf(a.max_hp, a.hp + a.max_hp * 0.2 * dt)
			continue
		if a.cast_left > 0.0 or a.stun > 0.0:
			continue
		var target: Entity = null
		var best: float = 520.0
		for e: Entity in entities:
			if e.team != TEAM_ENEMY or not e.alive or not e.aggro:
				continue
			var d: float = a.pos.distance_to(e.pos)
			if d < best:
				best = d
				target = e
		if target != null:
			var to_target: Vector2 = target.pos - a.pos
			a.facing = to_target.normalized() if best > 1.0 else a.facing
			var skills: Array = Skills.CLASSES[a.ally_class]["skills"]
			var used: bool = false
			var shortest: float = 400.0
			for i in range(mini(3, skills.size())):
				var def: Dictionary = Skills.DEFS[skills[i]]
				var damage: float = def.get("damage", 0.0)
				if damage <= 0.0:
					continue
				var reach: float = _skill_reach(def)
				shortest = minf(shortest, reach)
				if best <= reach * 0.9 and cooldown_left(a, skills[i]) <= 0.0:
					cast(a, skills[i], target.pos, 1.0, 0.0)
					used = true
					break
			if not used and best > shortest * 0.75:
				a.pos += a.facing * a.speed * 0.85 * dt
		else:
			var to_player: Vector2 = player.pos - a.pos
			var gap: float = to_player.length()
			if gap > 1100.0:
				a.pos = player.pos + Vector2(50.0, 0.0).rotated(float(a.id))
			elif gap > 110.0 + 30.0 * float(party.find(a.id)):
				a.facing = to_player / gap
				a.pos += a.facing * minf(a.speed, player.speed * 1.05) * dt
			a.hp = minf(a.max_hp, a.hp + a.max_hp * 0.06 * dt)
		_collide(a)


# A kill is shared by everyone in the party who is close enough. Experience is
# split with a bonus for grouping, and every member gets their own roll for
# loot: nobody takes anyone else's drop. Solo, it is all yours.
func _share_kill(e: Entity, xp_gain: int) -> void:
	var near: Array = []
	for a: Entity in party_members():
		if a.alive and a.pos.distance_to(e.pos) < SHARE_RANGE:
			near.append(a)
	var count: int = 1 + near.size()
	add_xp(int(ceil(float(xp_gain) * (1.0 + 0.2 * float(count - 1)) / float(count))))
	if Skills.ENEMIES[e.kind].get("passive", false):
		return
	var chance: float = Skills.ITEM_CHANCE.get(e.kind, 0.2)
	for a: Entity in near:
		a.purse += rng.randi_range(4, 14)
		if rng.randf() > chance:
			continue
		var slots: Array = Skills.GEAR_SLOTS
		var item: Dictionary = _item_for(a.ally_class, slots[rng.randi_range(0, slots.size() - 1)], _roll_rarity(e.is_boss))
		var slot: String = item["slot"]
		var worn: bool = not a.gear.has(slot) or float(item["value"]) > float(a.gear[slot]["value"])
		if worn:
			a.gear[slot] = item
			a.damage_mult = 0.6 + 0.1 * float(a.gear.get("Weapon", {}).get("rarity", 0))
		elif a.bag.size() < 8:
			a.bag.append(item)
		events.append({"type": "party_loot", "who": a.name, "name": item["name"], "rarity": item["rarity"], "pos": a.pos})


# ---------------------------------------------------------------- saving
# The character as plain data, for the server to store. Positions are left
# out: you always wake in town.

static func _coarse(value):
	if value is float:
		return snappedf(value, 0.001)
	if value is Dictionary:
		var out: Dictionary = {}
		for key in value.keys():
			out[str(key)] = _coarse(value[key])
		return out
	if value is Array:
		var list: Array = []
		for item in value:
			list.append(_coarse(item))
		return list
	return value


# A short fingerprint of everything this hero has earned, used to check that
# the player's copy of the game and the server's still agree.
func progress_hash() -> String:
	return str(JSON.stringify(_coarse(to_save())).hash())


func to_save() -> Dictionary:
	return {
		"v": 1, "class": class_id, "level": level, "xp": xp, "gold": gold, "kills": kills,
		"inventory": inventory, "equipment": equipment, "materials": materials,
		"trade_level": trade_level, "trade_xp": trade_xp,
		"quest": [quest_index, quest_stage, quest_progress], "bounties": bounties,
		"pets": pets_owned.keys(), "pet": pet_active, "seen": discovered.keys(),
		"bound": bound, "recall_left": recall_left, "runes": runes,
	}


# Saved files turn whole numbers into decimals, so put the types back.
func _fix_item(raw: Dictionary) -> Dictionary:
	var item: Dictionary = {
		"name": str(raw.get("name", "Item")), "slot": str(raw.get("slot", "Trinket")),
		"rarity": clampi(int(raw.get("rarity", 0)), 0, 3), "stat": str(raw.get("stat", "damage")),
		"value": float(raw.get("value", 0.0)),
	}
	if raw.has("armor"):
		item["armor"] = float(raw["armor"])
	if raw.has("bonus_stat"):
		item["bonus_stat"] = str(raw["bonus_stat"])
		item["bonus"] = float(raw.get("bonus", 0.0))
	return item


func load_save(data: Dictionary) -> bool:
	var saved_class: String = str(data.get("class", ""))
	if saved_class == "" or not Skills.CLASSES.has(saved_class):
		return false
	class_id = saved_class
	level = clampi(int(data.get("level", 1)), 1, Skills.MAX_LEVEL)
	xp = int(data.get("xp", 0))
	gold = int(data.get("gold", 0))
	kills = int(data.get("kills", 0))
	inventory = []
	var bag = data.get("inventory", [])
	if bag is Array:
		for raw in bag:
			if raw is Dictionary and inventory.size() < Skills.INVENTORY_SIZE and Skills.GEAR_SLOTS.has(str(raw.get("slot", ""))):
				inventory.append(_fix_item(raw))
	equipment = {}
	var worn = data.get("equipment", {})
	if worn is Dictionary:
		for slot in worn.keys():
			if Skills.EQUIP_SLOTS.has(str(slot)) and worn[slot] is Dictionary:
				equipment[str(slot)] = _fix_item(worn[slot])
				equipment[str(slot)]["slot"] = "Ring" if str(slot) == "Ring 2" else str(slot)
	for table in [["materials", materials], ["trade_xp", trade_xp]]:
		var stored = data.get(table[0], {})
		if stored is Dictionary:
			for key in table[1].keys():
				table[1][key] = maxi(0, int(stored.get(key, 0)))
	var levels = data.get("trade_level", {})
	if levels is Dictionary:
		for key in trade_level.keys():
			trade_level[key] = clampi(int(levels.get(key, 1)), 1, Trades.MAX_LEVEL)
	bounties = {}
	var jobs = data.get("bounties", {})
	if jobs is Dictionary:
		for npc: Dictionary in Skills.NPCS:
			if npc["role"] == "bounty" and jobs.get(npc["id"]) is Dictionary:
				var kept_job: Dictionary = jobs[npc["id"]]
				bounties[npc["id"]] = {"stage": clampi(int(kept_job.get("stage", 0)), 0, 2), "done": maxi(0, int(kept_job.get("done", 0))), "times": maxi(0, int(kept_job.get("times", 0)))}
	var quest = data.get("quest", [])
	if quest is Array and quest.size() == 3:
		quest_index = clampi(int(quest[0]), 0, Skills.QUESTS.size())
		quest_stage = clampi(int(quest[1]), 0, 2)
		quest_progress = int(quest[2])
	pets_owned = {}
	var kept = data.get("pets", [])
	if kept is Array:
		for id in kept:
			if Pets.PETS.has(str(id)):
				pets_owned[str(id)] = true
	bound = str(data.get("bound", ""))
	if find_lodestone(bound).is_empty():
		bound = ""
	recall_left = clampf(float(data.get("recall_left", 0.0)), 0.0, RECALL_COOLDOWN)
	runes = {}
	var kept_runes = data.get("runes", {})
	if kept_runes is Dictionary:
		for id in kept_runes.keys():
			if not camp_by_id(str(id)).is_empty() and int(kept_runes[id]) > 0:
				runes[str(id)] = int(kept_runes[id])
	discovered = {}
	var seen = data.get("seen", [])
	if seen is Array:
		for place in seen:
			discovered[str(place)] = true
	pet_active = str(data.get("pet", ""))
	if not pets_owned.has(pet_active):
		pet_active = ""
	recalc_stats()
	player.hp = player.max_hp
	player.pos = home_pos()
	pet_pos = player.pos
	return true



# ------------------------------------------------------ training dummies
# Hit a dummy and a 60 second test starts. Every skill of yours that lands on
# a dummy in that window is totalled, so you can see what each one is worth.

const DUMMIES: Array = [Vector2(160.0, -608.0), Vector2(264.0, -560.0), Vector2(368.0, -515.2)]
const DPS_WINDOW: float = 60.0

# {active, left, total, skills: {skill id: {damage, hits, crits, best}}}
var dps: Dictionary = {}
var _hit_skill: String = ""


func _dps_hit(amount: float, crit: bool) -> void:
	if _hit_skill == "":
		return
	if dps.is_empty() or not dps["active"]:
		dps = {"active": true, "left": DPS_WINDOW, "total": 0.0, "skills": {}}
		events.append({"type": "dps_start", "pos": player.pos})
	var skills: Dictionary = dps["skills"]
	if not skills.has(_hit_skill):
		skills[_hit_skill] = {"damage": 0.0, "hits": 0, "crits": 0, "best": 0.0}
	var rec: Dictionary = skills[_hit_skill]
	rec["damage"] = float(rec["damage"]) + amount
	rec["hits"] = int(rec["hits"]) + 1
	if crit:
		rec["crits"] = int(rec["crits"]) + 1
	rec["best"] = maxf(float(rec["best"]), amount)
	dps["total"] = float(dps["total"]) + amount


func dps_elapsed() -> float:
	if dps.is_empty():
		return 0.0
	return DPS_WINDOW - float(dps["left"])


# Every skill used in the test, biggest damage first.
func dps_rows() -> Array:
	var rows: Array = []
	if dps.is_empty():
		return rows
	var seconds: float = maxf(1.0, dps_elapsed())
	var total: float = maxf(1.0, float(dps["total"]))
	var skills: Dictionary = dps["skills"]
	for id in skills.keys():
		var rec: Dictionary = skills[id]
		rows.append({
			"id": id, "name": Skills.DEFS[id]["name"], "damage": rec["damage"], "hits": rec["hits"],
			"crits": rec["crits"], "best": rec["best"], "dps": float(rec["damage"]) / seconds,
			"share": float(rec["damage"]) / total,
		})
	rows.sort_custom(func(a, b): return float(a["damage"]) > float(b["damage"]))
	return rows


func _tick_dps(dt: float) -> void:
	if dps.is_empty() or not dps["active"]:
		return
	dps["left"] = float(dps["left"]) - dt
	if float(dps["left"]) > 0.0:
		return
	dps["left"] = 0.0
	dps["active"] = false
	var rows: Array = dps_rows()
	var top: String = ""
	var top_dps: float = 0.0
	if not rows.is_empty():
		top = rows[0]["name"]
		top_dps = rows[0]["dps"]
	best_dps = maxf(best_dps, float(dps["total"]) / DPS_WINDOW)
	events.append({"type": "dps_done", "pos": player.pos, "dps": float(dps["total"]) / DPS_WINDOW, "top": top, "top_dps": top_dps, "skills": rows.size()})



# ------------------------------------------------------------------ pets

var pets_owned: Dictionary = {}
var pet_active: String = ""
var pet_pos: Vector2 = Vector2.ZERO
var pet_moving: bool = false
var pet_facing: Vector2 = Vector2.RIGHT


# Each kill and each skilling action gets one roll at the pet tied to it.
func _roll_pet(source: String) -> void:
	for id: String in Pets.all_ids():
		if Pets.PETS[id]["from"] == source and not pets_owned.has(id) and rng.randf() < Pets.CHANCE:
			_grant_pet(id)


func _grant_pet(id: String) -> void:
	pets_owned[id] = true
	events.append({"type": "pet_found", "pos": player.pos, "id": id, "name": Pets.PETS[id]["name"]})
	if pet_active == "":
		pet_active = id
		pet_pos = player.pos - player.facing * 50.0


# The pet trots at your heel, and runs to anything lying on the ground nearby.
func _tick_pet(dt: float) -> void:
	pet_moving = false
	if pet_active == "":
		return
	var goal: Vector2 = player.pos - player.facing * 55.0 + player.facing.orthogonal() * 38.0
	var nearest: float = 520.0
	for l: Loot in loot:
		if l.age < 0.45:
			continue
		var from_player: float = l.pos.distance_to(player.pos)
		if from_player < nearest:
			nearest = from_player
			goal = l.pos
	var to_goal: Vector2 = goal - pet_pos
	var dist: float = to_goal.length()
	if dist > 1000.0:
		pet_pos = player.pos - player.facing * 50.0
	elif dist > 14.0:
		pet_facing = to_goal / dist
		pet_pos += pet_facing * minf(dist, 400.0 * dt)
		pet_moving = true



# ------------------------------------------------------------ exploring
# Places only get a name on your map once you have been there.

var discovered: Dictionary = {}
var _explore_in: float = 0.0


func _tick_explore(dt: float) -> void:
	_explore_in -= dt
	if _explore_in > 0.0:
		return
	_explore_in = 0.4
	# Lodestones are found by walking up to them.
	for stone: Dictionary in lodestones:
		var stone_pos: Vector2 = stone["pos"]
		var label: String = str(stone["name"]) + " Lodestone"
		if not discovered.has(label) and player.pos.distance_to(stone_pos) < 420.0:
			discovered[label] = true
			events.append({"type": "discovered", "name": label, "pos": player.pos})
			add_xp(15)
	var here: String = zone_name(player.pos)
	if here == "Lanternhollow Forest" or discovered.has(here):
		return
	var first: bool = discovered.is_empty()
	discovered[here] = true
	if not first:
		events.append({"type": "discovered", "name": here, "pos": player.pos})
		add_xp(15)



# ------------------------------------------------------------ landmarks
# What makes a long road worth walking: every so often there is something to
# find. Fixed seed, so the same things are always in the same places.

const LANDMARK_KINDS: Array = ["shrine", "cart", "camp", "stones", "tower", "well", "oak", "ring"]
const LANDMARK_NOUNS: Dictionary = {
	"shrine": "Shrine", "cart": "Cart", "camp": "Camp", "stones": "Stones", "tower": "Watch", "well": "Well", "oak": "Oak", "ring": "Faerie Ring",
}
const LANDMARK_ADJ: Array = ["Mossy", "Lonely", "Crooked", "Sunken", "Whispering", "Old", "Forgotten", "Gilded", "Ashen", "Weeping", "Hollow", "Silent"]
const LANDMARK_SOLID: Dictionary = {"tower": 80.0, "well": 50.0, "oak": 34.0, "shrine": 26.0}


func _landmark_ok(at: Vector2, spacing: float) -> bool:
	var half: float = Skills.WORLD_HALF
	if absf(at.x) > half - 600.0 or absf(at.y) > half - 600.0 or at.y < Trades.BEACH_Y + 500.0:
		return false
	if at.length() < float(Skills.TOWN["radius"]) + 500.0 or near_river(at, 260.0):
		return false
	for camp: Dictionary in Skills.CAMPS:
		var camp_pos: Vector2 = camp["pos"]
		if at.distance_to(camp_pos) < float(camp["radius"]) + 450.0:
			return false
	for site: Dictionary in Trades.SITES:
		var site_pos: Vector2 = site["pos"]
		if at.distance_to(site_pos) < float(site["radius"]) + 350.0:
			return false
	for building: Dictionary in Skills.BUILDINGS:
		var building_pos: Vector2 = building["pos"]
		if at.distance_to(building_pos) < float(building["radius"]) + 300.0:
			return false
	if _in_pond(at, 320.0) or _crossing_within(at, 300.0):
		return false
	for hub: Dictionary in Skills.HUBS:
		# Nothing else is laid out on top of a friendly stop or its lodestone.
		var hub_pos: Vector2 = hub["pos"]
		if absf(hub_pos.x - at.x) < 1700.0 and (at.distance_to(hub_pos) < float(hub["radius"]) + 540.0 or at.distance_to(hub_spots(hub)["stone"]) < 560.0):
			return false
	for mark: Dictionary in landmarks:
		var mark_pos: Vector2 = mark["pos"]
		if at.distance_to(mark_pos) < spacing:
			return false
	return true


func _add_landmark(at: Vector2, layout: RandomNumberGenerator) -> void:
	var kind: String = LANDMARK_KINDS[layout.randi_range(0, LANDMARK_KINDS.size() - 1)]
	var same: int = 0
	for mark: Dictionary in landmarks:
		if mark["kind"] == kind:
			same += 1
	var adjective: String = LANDMARK_ADJ[(same * 5 + LANDMARK_KINDS.find(kind)) % LANDMARK_ADJ.size()]
	landmarks.append({"name": adjective + " " + str(LANDMARK_NOUNS[kind]), "pos": at, "kind": kind, "radius": 150.0})
	if LANDMARK_SOLID.has(kind):
		_add_obstacle(at, LANDMARK_SOLID[kind], "landmark")


func _place_landmarks(layout: RandomNumberGenerator) -> void:
	# Along every road: a landmark set back from the verge every few hundred
	# paces, and fenced fields in between.
	for road: Array in Skills.ROADS:
		var a: Vector2 = place_pos(road[0])
		var b: Vector2 = place_pos(road[1])
		var length: float = a.distance_to(b)
		var dir: Vector2 = (b - a) / maxf(1.0, length)
		var side: Vector2 = dir.orthogonal()
		var travelled: float = layout.randf_range(1500.0, 2400.0)
		var flip: float = 1.0
		var turn: int = 0
		while travelled < length - 900.0:
			var on_road: Vector2 = a + dir * travelled
			if turn % 2 == 0:
				var at: Vector2 = on_road + side * flip * layout.randf_range(230.0, 380.0)
				if _landmark_ok(at, 1300.0):
					_add_landmark(at, layout)
			else:
				var span: float = layout.randf_range(520.0, 860.0)
				var start: Vector2 = on_road + side * flip * 100.0
				var end: Vector2 = start + dir * span
				var depth: Vector2 = side * flip * layout.randf_range(240.0, 340.0)
				var mid: Vector2 = (start + end) * 0.5 + depth * 0.5
				if _landmark_ok(mid, 700.0) and _landmark_ok(start + depth, 400.0) and _landmark_ok(end + depth, 400.0) and _landmark_ok(start, 400.0) and _landmark_ok(end, 400.0):
					fields.append({"a": start, "b": end, "depth": depth, "mid": mid, "crop": layout.randi_range(0, 2)})
			flip = -flip
			turn += 1
			travelled += layout.randf_range(1500.0, 2300.0)
	# And a scattering out in the deep forest, for people who leave the road.
	var half: float = Skills.WORLD_HALF
	var made: int = 0
	var tries: int = 0
	while made < 26 and tries < 900:
		tries += 1
		var spot: Vector2 = Vector2(layout.randf_range(-half, half), layout.randf_range(-half, half))
		if is_clear_ground(spot, 300.0) or not _landmark_ok(spot, 3200.0):
			continue
		_add_landmark(spot, layout)
		made += 1



# ------------------------------------------------------------ fast travel
# Lodestones: tall pillars a minute or two apart. Bind yourself to one and you
# can recall to it from anywhere, once every fifteen minutes; it is also where
# you wake after dying. Runes: rare drops from enemies that take you, once, to
# the zone they dropped in. You only ever find the rune of where you are
# fighting, so far-off zones have to be reached on foot first.

const RECALL_COOLDOWN: float = 900.0
const TRAVEL_CAST: float = 3.5
const RUNE_CHANCE: float = 0.04
const LODESTONE_ZONES: Array = ["east_road", "wisp_glade", "thorn_hollow", "south_ruin", "stag_lair"]

# {id, name, pos}
var lodestones: Array = []
var bound: String = ""
var recall_left: float = 0.0
# Rune counts by the id of the camp they lead to.
var runes: Dictionary = {}
# A journey being cast: {left, total, to, name, rune}
var travel: Dictionary = {}


func _place_lodestones() -> void:
	var town_pos: Vector2 = Skills.TOWN["pos"]
	lodestones.append({"id": "town", "name": str(Skills.TOWN["name"]), "pos": town_pos + Vector2(-112.0, -144.0)})
	lodestones.append({"id": "shore", "name": str(Trades.SHORE["name"]), "pos": Vector2(Trades.SHORE["pos"]) + Vector2(220.0, 90.0)})
	for id: String in LODESTONE_ZONES:
		var camp: Dictionary = camp_by_id(id)
		if camp.is_empty():
			continue
		lodestones.append({"id": id, "name": str(camp["name"]), "pos": camp_arrival(camp) + (town_pos - Vector2(camp["pos"])).normalized().orthogonal() * 130.0})
	for hub: Dictionary in Skills.HUBS:
		if hub["stone"]:
			lodestones.append({"id": "hub_" + str(hub["id"]), "name": str(hub["name"]), "pos": hub_spots(hub)["stone"]})
	for stone: Dictionary in lodestones:
		_add_obstacle(stone["pos"], 36.0, "lodestone")


# The safe spot on the town side of a camp, where travellers arrive.
func camp_arrival(camp: Dictionary) -> Vector2:
	var camp_pos: Vector2 = camp["pos"]
	var town_pos: Vector2 = Skills.TOWN["pos"]
	return camp_pos + (town_pos - camp_pos).normalized() * (float(camp["radius"]) + 420.0)


func find_lodestone(id: String) -> Dictionary:
	for stone: Dictionary in lodestones:
		if stone["id"] == id:
			return stone
	return {}


func nearest_lodestone() -> Dictionary:
	if not player.alive:
		return {}
	for stone: Dictionary in lodestones:
		var stone_pos: Vector2 = stone["pos"]
		if player.pos.distance_to(stone_pos) < 135.0:
			return stone
	return {}


# Where you wake up: your lodestone if you have one, otherwise the town.
func home_pos() -> Vector2:
	var stone: Dictionary = find_lodestone(bound)
	if stone.is_empty():
		return town_spawn()
	return Vector2(stone["pos"]) + Vector2(0.0, 75.0)


func _bind(stone: Dictionary) -> void:
	if bound == stone["id"]:
		events.append({"type": "shop_msg", "text": "You are already bound to this lodestone"})
		return
	bound = stone["id"]
	events.append({"type": "bound", "name": stone["name"], "pos": stone["pos"]})


# Enemy camps a rune can lead to.
func rune_zones() -> Array:
	var out: Array = []
	for camp: Dictionary in Skills.CAMPS:
		var peaceful: bool = camp.get("peaceful", false)
		if not peaceful:
			out.append(camp)
	return out


func _give_rune(camp_id: String) -> void:
	runes[camp_id] = int(runes.get(camp_id, 0)) + 1
	events.append({"type": "rune_found", "name": camp_by_id(camp_id)["name"], "pos": player.pos})


# A kill can drop the rune of the camp that enemy belonged to, and no other.
func _roll_rune(e: Entity) -> void:
	var camp: Dictionary = camp_by_id(e.camp)
	if camp.is_empty() or camp.get("peaceful", false) or rng.randf() >= RUNE_CHANCE:
		return
	_give_rune(e.camp)


# What the travel window lists, in order: recall first, then each rune held.
func travel_options() -> Array:
	var out: Array = []
	var stone: Dictionary = find_lodestone(bound)
	out.append({"kind": "recall", "name": "Not bound to a lodestone yet" if stone.is_empty() else "Recall to " + str(stone["name"]) + " Lodestone", "ready": not stone.is_empty() and recall_left <= 0.0, "wait": recall_left, "bound": not stone.is_empty()})
	for camp: Dictionary in rune_zones():
		var count: int = runes.get(camp["id"], 0)
		if count > 0:
			out.append({"kind": "rune", "id": camp["id"], "name": "Rune of " + str(camp["name"]), "count": count, "ready": true})
	return out


func _start_travel(pick: int) -> void:
	var options: Array = travel_options()
	if pick < 1 or pick > options.size() or not travel.is_empty():
		return
	var option: Dictionary = options[pick - 1]
	if option["kind"] == "recall":
		var stone: Dictionary = find_lodestone(bound)
		if stone.is_empty():
			events.append({"type": "shop_msg", "text": "Find a lodestone and press F to bind yourself to it first"})
			return
		if recall_left > 0.0:
			events.append({"type": "shop_msg", "text": "Recall is ready again in " + str(int(ceil(recall_left / 60.0))) + " minutes"})
			return
		travel = {"left": TRAVEL_CAST, "total": TRAVEL_CAST, "to": home_pos(), "name": str(stone["name"]) + " Lodestone", "rune": ""}
	else:
		var camp: Dictionary = camp_by_id(option["id"])
		travel = {"left": TRAVEL_CAST, "total": TRAVEL_CAST, "to": camp_arrival(camp), "name": str(camp["name"]), "rune": option["id"]}
	gather_node = 0
	shop_open = ""
	craft_open = ""
	events.append({"type": "travel_start", "pos": player.pos, "name": travel["name"]})


func _tick_travel(dt: float) -> void:
	recall_left = maxf(0.0, recall_left - dt)
	if travel.is_empty():
		return
	travel["left"] = float(travel["left"]) - dt
	if float(travel["left"]) > 0.0:
		return
	var from: Vector2 = player.pos
	var rune_id: String = travel["rune"]
	if rune_id == "":
		recall_left = RECALL_COOLDOWN
	else:
		# The rune is spent.
		runes[rune_id] = int(runes.get(rune_id, 1)) - 1
		if int(runes[rune_id]) <= 0:
			runes.erase(rune_id)
	player.pos = travel["to"]
	_collide(player)
	player.iframes = 1.0
	pet_pos = player.pos
	events.append({"type": "blink", "from": from, "pos": player.pos})
	events.append({"type": "arrived", "name": travel["name"], "pos": player.pos})
	travel = {}



# ------------------------------------------------------- character sheet

# Totals shown on the character sheet, worked out in recalc_stats().
var armor: float = 0.0
var armor_guard: float = 0.0
var est_dps: float = 0.0


# What this character could do to one target in a minute if every skill was
# used the moment it was ready, best first: gear, level, haste and average
# critical hits included. Timed buffs are left out.
func estimate_dps() -> float:
	var skills: Array = class_skills()
	if skills.is_empty():
		return 0.0
	var ready_at: Array = []
	for i in range(skills.size()):
		ready_at.append(0.0)
	var crit_factor: float = 1.0 + CRIT_CHANCE * (CRIT_MULT - 1.0)
	var now: float = 0.0
	var total: float = 0.0
	var window: float = 60.0
	for step in range(400):
		if now >= window:
			break
		var best: int = -1
		var best_damage: float = 0.0
		var soonest: float = window + 1.0
		for i in range(skills.size()):
			if not slot_unlocked(i):
				continue
			var def: Dictionary = Skills.DEFS[skills[i]]
			var damage: float = def.get("damage", 0.0)
			if damage <= 0.0:
				continue
			soonest = minf(soonest, ready_at[i])
			if float(ready_at[i]) <= now and damage > best_damage:
				best_damage = damage
				best = i
		if best < 0:
			if soonest > window:
				break
			now = maxf(now + 0.05, soonest)
			continue
		var picked: Dictionary = Skills.DEFS[skills[best]]
		var windup: float = picked.get("windup", 0.0)
		var recover: float = picked.get("recover", 0.0)
		var cooldown: float = picked.get("cooldown", 0.0)
		if now + windup <= window:
			total += best_damage * player.damage_mult * crit_factor
		ready_at[best] = now + cooldown * (1.0 - haste)
		now += maxf(0.2, windup + recover)
	return total / window


# Your best real result at the training dummies this session.
var best_dps: float = 0.0
