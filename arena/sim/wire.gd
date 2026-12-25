extends RefCounted
# How a turn of player input travels between the game and the server.
#
# The game packs each turn's inputs into a line of text, then plays the turn
# from that same text. The server replays the identical text through the same
# rules, so both arrive at the same result, and only the server's is saved.

# Both sides compare notes every this many turns.
const SYNC_EVERY: int = 600
const CHEATS: Array = ["cheat_item", "cheat_level", "cheat_pet"]


static func pack(dt: float, cmd: Dictionary) -> String:
	var out: Dictionary = {}
	for key in cmd.keys():
		var value = cmd[key]
		if value is bool and not value:
			continue
		if value is Vector2:
			out[key] = {"v": [snappedf(value.x, 0.01), snappedf(value.y, 0.01)]}
		else:
			out[key] = value
	return JSON.stringify([snappedf(clampf(dt, 0.0, 1.0 / 30.0), 0.0001), out])


static func _plain(value):
	if value is float and value == floorf(value) and absf(value) < 1000000000.0:
		return int(value)
	if value is Dictionary:
		if value.size() == 1 and value.has("v") and value["v"] is Array and value["v"].size() == 2:
			return Vector2(float(value["v"][0]), float(value["v"][1]))
		var out: Dictionary = {}
		for key in value.keys():
			out[key] = _plain(value[key])
		return out
	if value is Array:
		var list: Array = []
		for item in value:
			list.append(_plain(item))
		return list
	return value


# One packed turn (already parsed from text) back into [dt, cmd], or [].
static func unpack(turn) -> Array:
	if not (turn is Array) or turn.size() != 2 or not (turn[1] is Dictionary):
		return []
	if not (turn[0] is float or turn[0] is int):
		return []
	var dt: float = clampf(float(turn[0]), 0.0, 1.0 / 30.0)
	var cmd = _plain(turn[1])
	if not (cmd.get("move", Vector2.ZERO) is Vector2) or not (cmd.get("aim", Vector2.ZERO) is Vector2):
		return []
	return [dt, cmd]
