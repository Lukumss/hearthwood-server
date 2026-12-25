extends SceneTree
# The referee. The Hearthwood server starts this with no graphics. For every
# hero signed in to the 3D game it keeps its own copy of the world and replays
# that player's inputs through the real rules. What a hero owns is whatever
# THIS copy says, never what the player's computer claims.

const SimWorld = preload("res://sim/world.gd")
const Wire = preload("res://sim/wire.gd")

var _link: StreamPeerTCP = StreamPeerTCP.new()
var _buffer: String = ""
var _sessions: Dictionary = {}
var _hello: bool = false
var _token: String = ""


func _initialize() -> void:
	var port: int = 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
		elif arg.begins_with("--token="):
			_token = arg.substr(8)
	if port <= 0 or _link.connect_to_host("127.0.0.1", port) != OK:
		print("SHADOW could not reach the server")
		quit()


func _send(message: Dictionary) -> void:
	_link.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


func _make(seed_value: int, save) -> SimWorld:
	SimWorld.next_seed = seed_value
	var world: SimWorld = SimWorld.new()
	SimWorld.next_seed = 0
	if save is Dictionary and not save.is_empty():
		world.load_save(save)
	return world


func _handle(message: Dictionary) -> void:
	var op: String = str(message.get("op", ""))
	var id: String = str(message.get("id", ""))
	if op == "open":
		_sessions[id] = {"world": _make(int(message.get("seed", 1)), message.get("save")), "n": 0, "e": int(message.get("e", 1)),
			"key": str(message.get("key", "")), "cheats": bool(message.get("cheats", false)), "sim": 0.0, "since": Time.get_ticks_msec()}
		return
	if not _sessions.has(id):
		return
	var session: Dictionary = _sessions[id]
	var world: SimWorld = session["world"]
	if op == "cmd":
		if int(message.get("e", 0)) != session["e"]:
			return
		var turns = JSON.parse_string(str(message.get("d", "")))
		if not (turns is Array):
			return
		for turn in turns.slice(0, 600):
			var pair: Array = Wire.unpack(turn)
			if pair.is_empty():
				continue
			# Nobody plays faster than the clock: turns beyond real time are dropped.
			var real: float = float(Time.get_ticks_msec() - int(session["since"])) / 1000.0
			if session["sim"] + pair[0] > real + 6.0:
				continue
			var cmd: Dictionary = pair[1]
			if not session["cheats"]:
				for key in Wire.CHEATS:
					cmd.erase(key)
			world.tick(pair[0], cmd)
			world.events.clear()
			session["sim"] += pair[0]
			session["n"] += 1
			if session["n"] % Wire.SYNC_EVERY == 0:
				_send({"op": "truth", "id": id, "key": session["key"], "e": session["e"], "n": session["n"], "h": world.progress_hash(), "save": world.to_save()})
	elif op == "reset":
		# The two copies disagreed. Start both again from the server's truth.
		var truth: Dictionary = JSON.parse_string(JSON.stringify(world.to_save()))
		var at: Vector2 = world.player.pos
		session["world"] = _make(int(message.get("seed", 1)), truth)
		session["world"].player.pos = at
		session["e"] = int(message.get("e", session["e"] + 1))
		session["n"] = 0
		_send({"op": "reset_ok", "id": id, "key": session["key"], "e": session["e"], "seed": int(message.get("seed", 1)), "save": truth, "x": at.x, "y": at.y})
	elif op == "close":
		_send({"op": "final", "id": id, "key": session["key"], "save": world.to_save()})
		_sessions.erase(id)


func _process(_delta: float) -> bool:
	_link.poll()
	var status: int = _link.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		return false
	if status != StreamPeerTCP.STATUS_CONNECTED:
		print("SHADOW link closed")
		return true
	if not _hello:
		_hello = true
		_link.set_no_delay(true)
		_send({"op": "ready", "token": _token})
	var waiting: int = _link.get_available_bytes()
	if waiting > 0:
		var got: Array = _link.get_data(waiting)
		if got[0] == OK:
			_buffer += got[1].get_string_from_utf8()
	while true:
		var cut: int = _buffer.find("\n")
		if cut < 0:
			break
		var line: String = _buffer.substr(0, cut)
		_buffer = _buffer.substr(cut + 1)
		var parsed = JSON.parse_string(line)
		if parsed is Dictionary:
			_handle(parsed)
	return false
