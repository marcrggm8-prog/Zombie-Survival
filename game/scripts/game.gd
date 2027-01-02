extends Node
## Autoload. Settings, controls, sounds and the network connection.

signal joined
signal join_failed(reason: String)
signal host_lost
signal hosts_changed

var player_name := "Survivor"
var mouse_sens := 0.25
var volume := 0.8
var fullscreen := false
var show_blood := true
var last_ip := ""
## Chosen by the host on the setup screen.
var options := {"death": "respawn", "needs": "light"}

var solo := true
var save_slot := 0            # where the host's game is kept; 0 = not saved
var loading := {}             # a save being picked up again
var land_seed := 0            # which outback this is; 0 = pick a new one
var hosts := {}               # LAN games found: ip -> {name, players, seen}
var _sounds := {}
var _announce: PacketPeerUDP
var _listen: PacketPeerUDP
var _timer := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	# the host says which country it is before a friend starts building it
	multiplayer.peer_connected.connect(func(id: int):
		patience(id, true)
		if multiplayer.is_server():
			_welcome.rpc_id(id, land_seed))
	multiplayer.connection_failed.connect(func():
		leave()
		join_failed.emit("Could not reach that game. Check the address, and that the host allowed the game through Windows Firewall."))
	multiplayer.server_disconnected.connect(func():
		leave()
		host_lost.emit())

func _setup_input() -> void:
	var keys := {
		"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT,
		"crouch": KEY_CTRL, "interact": KEY_E, "reload": KEY_R, "build": KEY_B, "craft": KEY_TAB, "torch": KEY_F,
		"throw": KEY_Q, "bomb": KEY_C, "map": KEY_M, "upgrade": KEY_G, "dismantle": KEY_X, "menu": KEY_ESCAPE, "help": KEY_F1,
		"slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "bandage": KEY_5, "eat": KEY_6, "drink": KEY_7, "slot5": KEY_8, "mode": KEY_T,
	}
	for a in keys:
		InputMap.add_action(a)
		var e := InputEventKey.new()
		e.physical_keycode = keys[a]
		InputMap.action_add_event(a, e)
	for m in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["wheel_up", MOUSE_BUTTON_WHEEL_UP], ["wheel_down", MOUSE_BUTTON_WHEEL_DOWN]]:
		InputMap.add_action(m[0])
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		InputMap.action_add_event(m[0], e)

# --- settings -----------------------------------------------------------

func load_settings() -> void:
	var f := ConfigFile.new()
	if f.load("user://settings.cfg") == OK:
		for k in ["player_name", "mouse_sens", "volume", "fullscreen", "show_blood", "last_ip"]:
			set(k, f.get_value("s", k, get(k)))
	apply_settings()

func save_settings() -> void:
	var f := ConfigFile.new()
	for k in ["player_name", "mouse_sens", "volume", "fullscreen", "show_blood", "last_ip"]:
		f.set_value("s", k, get(k))
	f.save("user://settings.cfg")

func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != fullscreen:
			DisplayServer.window_set_mode(want)

# --- sound --------------------------------------------------------------

func stream(id: String) -> AudioStream:
	if not _sounds.has(id):
		_sounds[id] = load("res://sounds/%s.wav" % id)
	return _sounds[id]

func play(id: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(id)
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func play_at(parent: Node, id: String, pos: Vector3, db := 0.0, reach := 45.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(id)
	p.volume_db = db
	p.max_distance = reach
	p.unit_size = 7.0
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

# --- network ------------------------------------------------------------

func start_solo() -> void:
	leave()
	solo = true

func start_host() -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(Data.PORT, Data.MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	solo = false
	_announce = PacketPeerUDP.new()
	_announce.set_broadcast_enabled(true)
	_announce.set_dest_address("255.255.255.255", Data.DISCOVERY_PORT)
	return OK

## Building the country keeps a PC quiet for a while. Without this the other end takes
## that for a lost connection. Once somebody is in, it goes back to normal.
func patience(id: int, long: bool) -> void:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var link: ENetPacketPeer = net.get_peer(id) if net else null
	if link:
		link.set_timeout(64 if long else 32, 90000 if long else 12000, 150000 if long else 30000)

@rpc("authority", "reliable")
func _welcome(number: int) -> void:
	land_seed = clampi(number, 1, 2000000)
	joined.emit()

func start_join(ip: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, Data.PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	solo = false
	last_ip = ip
	save_settings()
	return OK

func leave() -> void:
	land_seed = 0
	_announce = null
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func listen_for_hosts(on: bool) -> void:
	if on and _listen == null:
		_listen = PacketPeerUDP.new()
		if _listen.bind(Data.DISCOVERY_PORT) != OK:
			_listen = null
	elif not on and _listen:
		_listen.close()
		_listen = null
	hosts.clear()

func _process(delta: float) -> void:
	if _listen:
		while _listen.get_available_packet_count() > 0:
			var raw := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var msg = JSON.parse_string(raw.get_string_from_utf8())
			if msg is Dictionary and msg.get("game") == "zombie-survival":
				hosts[ip] = {"name": str(msg.get("name", "?")).left(20), "players": int(msg.get("players", 1)), "seen": Time.get_ticks_msec()}
				hosts_changed.emit()
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	for ip in hosts.keys():
		if Time.get_ticks_msec() - hosts[ip].seen > 5000:
			hosts.erase(ip)
			hosts_changed.emit()
	if _announce:
		_announce.put_packet(JSON.stringify({"game": "zombie-survival", "name": player_name, "players": multiplayer.get_peers().size() + 1}).to_utf8_buffer())

func lan_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.begins_with("192.168."):
			return a
		if a.begins_with("127.") or a.begins_with("169.254.") or a.contains(":"):
			continue
		if a.begins_with("10.") or best == "":
			best = a
	return best if best != "" else "127.0.0.1"
