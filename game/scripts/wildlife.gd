class_name Wildlife
extends Node
## Keeps the country stocked with animals, wherever anybody is. The host runs it;
## its own messages go straight to the same node on the other PCs.

const MOST := 30
const FAR := 175.0                     # further than this from everyone and they are taken away
var world: Node
var beasts := {}                       # id (below zero) -> Beast
var bodies := {}                       # id -> Beast, lying where it fell
var off := false                       # tests like peace and quiet
var _next := -1
var _t := 1.0
var _send := 0.0
var _night := false
var _seen := {}                        # kinds this player has been told about

func _ready() -> void:
	name = "Wildlife"

func _all(method: String, args := []) -> void:
	callv(method, args)
	for id in world.ready_peers:
		callv("rpc_id", [id, method] + args)

func _process(delta: float) -> void:
	if world.backdrop:
		return
	var night := Data.is_night(world.clock)
	if night != _night:
		_night = night
		for b in beasts.values():
			b.body.night(night)
	if world.me:
		_first_sight()
	if not world.is_host():
		return
	_send += delta
	if _send > 0.1 and world.ready_peers:
		_send = 0.0
		var buf := PackedFloat32Array()
		for b in beasts.values():
			var p: Vector3 = b.global_position
			buf.append_array([b.zid, p.x, p.y, p.z, b.rotation.y, b.state])
		if buf:
			for id in world.ready_peers:
				rpc_id(id, "b_states", buf)
	_t -= delta
	if _t <= 0.0:
		_t = 2.0
		_tidy()
		if not off:
			_stock()

# === who lives where ======================================================

func _tidy() -> void:
	for id in beasts.keys():
		var b: Beast = beasts[id]
		var far: float = world.nearest_dist(b.global_position)
		if far > FAR or b.kind == "dropbear" and not Data.is_night(world.clock) and far > 30.0:
			_all("b_gone", [id])

func _stock() -> void:
	var who: Array = world.players.values().filter(func(p): return p.alive())
	if who.is_empty():
		return
	var p: Player = who.pick_random()
	var at := p.global_position
	var near := beasts.values().filter(func(b): return b.global_position.distance_to(at) < FAR)
	var wild := _in_the_wild(at)
	_crocs(at)
	if beasts.size() >= MOST or near.size() >= (15 if wild else 8):
		return
	var spot: Vector3 = world._spawn_spot(48.0 if wild else 26.0, 125.0 if wild else 80.0)
	if spot.distance_to(at) > 140.0:
		return
	var k := pick(spot)
	if k != "":
		release(k, spot)

func _in_the_wild(p: Vector3) -> bool:
	return Land.town_at(p, 4.0).is_empty() and (not Land.in_core(p.x, p.z) or maxf(absf(p.x), absf(p.z)) > 70.0)

## Draws a kind that could be there at this hour.
func pick(p: Vector3) -> String:
	var wild := _in_the_wild(p)
	var table: Dictionary = Data.BUSH if wild else Data.STREETS
	var now := 1 if Data.is_night(world.clock) else 0
	var odds := {}
	var sum := 0.0
	for k in table:
		var w: float = table[k][now]
		if Land.in_core(p.x, p.z) and world.day < Data.BEASTS[k].get("from", 1):
			w = 0.0
		if k == "cassowary":                     # only where the trees stand close
			w *= 1.0 if Land.wood.get_noise_2d(p.x, p.z) > 0.15 else 0.0
		if k in ["boomer", "cassowary", "magpie", "dropbear", "dingo", "boar"] and beasts.values().any(func(b): return b.kind == k and b.global_position.distance_to(p) < 90.0):
			w = 0.0
		odds[k] = w
		sum += w
	var roll := randf() * sum
	for k in odds:
		roll -= odds[k]
		if roll < 0.0:
			return k
	return ""

## A whole mob of them at once.
func release(k: String, at: Vector3) -> Beast:
	var s: Dictionary = Data.BEASTS[k]
	var first: Beast = null
	if k in ["magpie", "dropbear"]:
		var tree := _tree_by(at)
		if tree == Vector3.INF:
			return null
		at = tree
	for i in randi_range(s.herd[0], s.herd[1]):
		if beasts.size() >= MOST + 4:
			break
		var p := at
		if i > 0 and k != "magpie":
			p = world._near_open(at, 1.5 if s.size.y < 0.5 else 5.0)
		if k == "magpie":
			p += Vector3(0.5 * i, 0, 0.3)
		elif k != "dropbear":
			p.y = maxf(0.0, Land.height(p.x, p.z)) + 0.1
			if Land.in_core(p.x, p.z):
				p.y = world.town.dig.top(p.x, p.z) + 0.1
		var b := add(k, p, first.zid if first else 0)
		if first == null:
			first = b
	return first

func add(k: String, p: Vector3, herd := 0) -> Beast:
	var id := _next
	_next -= 1
	_all("b_spawn", [id, k, p, herd if herd else id])
	return beasts[id]

## On a branch of the nearest tree.
func _tree_by(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var reach := 45.0
	for c in world.outback.crops.values():
		if c.spec.kind == "tree" and c.hits == 0 and c.node.global_position.distance_to(p) < reach:
			reach = c.node.global_position.distance_to(p)
			best = c.node.global_position
	for c in world.harvest:
		if c.spec.kind == "tree" and c.hits == 0 and c.node.global_position.distance_to(p) < reach:
			reach = c.node.global_position.distance_to(p)
			best = c.node.global_position
	return best + Vector3(0.45, 3.3, 0.2) if best != Vector3.INF else best

## One old crocodile to a billabong. They find their way to the Pinebrook dam on day 3.
func _crocs(at: Vector3) -> void:
	for w in waters():
		var mid := Vector3(w[0].x, -0.6, w[0].y)
		var d := mid.distance_to(at)
		if d > 130.0 or d < w[1] + 14.0 or Land.in_core(mid.x, mid.z) and world.day < 3:
			continue
		if beasts.values().any(func(b): return b.kind == "croc" and b.home.distance_to(mid) < w[1] + 4.0):
			continue
		if world.away.get("crocs", {}).get(Vector2i(w[0]), 0) >= world.day:
			continue
		var b := add("croc", mid)
		b.pond = w
		b.home = mid

static func waters() -> Array:
	return Land.ponds + [[Vector2(Nature.DAM.x, Nature.DAM.z), Nature.DAM_R]]

func mob(herd: int) -> Array:
	return beasts.values().filter(func(b): return b.herd == herd)

## One bolts and they all go.
func startle(b: Beast, from: Vector3) -> void:
	for q in mob(b.herd):
		if q.global_position.distance_to(b.global_position) < 40.0:
			q.scare(from, randf_range(4.0, 7.0))

## A bang: whoever isn't looking for a fight clears off.
func noise(pos: Vector3, radius: float) -> void:
	for b in beasts.values():
		if b.temper <= 0.0 and b.global_position.distance_to(pos) < radius * 0.9 and radius > 15.0 and not b.stats.mind in ["snake"]:
			b.scare(pos, randf_range(4.0, 8.0))

func gone_for_good(b: Beast) -> void:
	_all("b_gone", [b.zid])

# === on every PC ==========================================================

@rpc("authority", "reliable")
func b_spawn(id: int, k: String, p: Vector3, herd: int) -> void:
	if beasts.has(id) or not Data.BEASTS.has(k):
		return
	var b := Beast.new()
	b.setup(self, id, k, p, herd)
	beasts[id] = b
	world.add_child(b)
	b.body.night(Data.is_night(world.clock))

@rpc("authority", "reliable")
func b_gone(id: int) -> void:
	if beasts.has(id):
		beasts[id].queue_free()
		beasts.erase(id)

@rpc("authority", "unreliable")
func b_states(buf: PackedFloat32Array) -> void:
	for i in range(0, buf.size() - 5, 6):
		var b: Beast = beasts.get(int(buf[i]))
		if b:
			b.net_pos = Vector3(buf[i + 1], buf[i + 2], buf[i + 3])
			b.net_yaw = buf[i + 4]
			b.state = int(buf[i + 5])

func say(b: Beast, loud: float) -> void:
	if b.stats.has("voice"):
		_all("b_voice", [b.zid, loud])

@rpc("authority", "unreliable")
func b_voice(id: int, loud: float) -> void:
	if beasts.has(id):
		var b: Beast = beasts[id]
		Game.play_at(world, "howl" if b.kind == "dingo" and randf() < 0.5 else b.stats.voice, b.global_position + Vector3.UP * 0.6, linear_to_db(loud), 30.0 if b.stats.size.y < 0.5 and not b.flies() else 55.0, {"dingo": 1.25, "dropbear": 0.8, "boomer": 0.72}.get(b.kind, 1.0) * randf_range(0.95, 1.06))

func strike(b: Beast, who: int) -> void:
	_all("b_strike", [b.zid])
	var dmg: float = b.stats.dmg
	var p: Player = world.players.get(who)
	if p == null:
		return
	if b.kind == "magpie":
		_to(who, "swooped", [dmg, b.global_position])
		return
	if b.stats.has("venom"):
		_to(who, "bitten", [b.kind, b.stats.venom])
	if dmg > 0.0:
		world.hurt_player(who, dmg, b.global_position)
	if b.kind in ["boomer", "cassowary", "boar", "croc"]:
		_to(who, "knocked", [(p.global_position - b.global_position).normalized(), 7.0 if b.kind != "croc" else 3.0])

func _to(who: int, method: String, args: Array) -> void:
	if who == multiplayer.get_unique_id():
		callv(method, args)
	else:
		callv("rpc_id", [who, method] + args)

@rpc("authority", "unreliable")
func b_strike(id: int) -> void:
	if beasts.has(id):
		var b: Beast = beasts[id]
		b.body.attack_t = 1.0
		Game.play_at(world, "snap" if b.kind in ["croc", "dingo", "dropbear"] else ("hiss" if b.kind == "snake" else "swing"), b.global_position + Vector3.UP * 0.7, 0.0 if b.kind == "croc" else -5.0, 30.0, 0.8 if b.kind == "croc" else 1.0)

@rpc("authority", "reliable")
func bitten(k: String, secs: float) -> void:
	world.me.envenom(secs, k)

@rpc("authority", "reliable")
func swooped(dmg: float, from: Vector3) -> void:
	if world.me.count("hardhat"):
		Game.play("bat", -8.0, 1.5)
		world.hud.toast("Clonk. The hard hat did its job", 3.0)
	else:
		world.me.hurt(dmg, from)

@rpc("authority", "reliable")
func knocked(dir: Vector3, power: float) -> void:
	var p: Player = world.me
	if p and p.alive() and p.seat < 0:
		p.velocity += (dir * Vector3(1, 0, 1)).normalized() * power + Vector3.UP * 3.0
		p.shake_t = 0.5

## Host: something hit it.
func hit(b: Beast, dmg: float, pos: Vector3, wpn: String, from: Vector3, who: int) -> void:
	if b.dead:
		return
	b.hp -= dmg
	var push := (b.global_position - from) * Vector3(1, 0, 1)
	b.shove += push.normalized() * clampf(dmg / 24.0, 0.5, 4.0) * clampf(60.0 / b.stats.hp, 0.15, 1.5)
	world._all("z_hurt", [pos, wpn])
	if b.hp > 0.0:
		b.provoke(who, from)
		return
	var mates := mob(b.herd)
	_all("b_die", [b.zid, from])
	if b.kind == "croc" and b.pond:          # the next one turns up in a couple of days
		if not world.away.has("crocs"):
			world.away.crocs = {}
		world.away.crocs[Vector2i(b.pond[0])] = world.day + 1
	if who and world.players.has(who):
		world.rpc_id(who, "gain_xp", b.stats.xp, false)
	for q in mates:
		if q != b and q.temper <= 0.0:
			q.scare(from, 8.0)

@rpc("authority", "reliable")
func b_die(id: int, from: Vector3) -> void:
	if not beasts.has(id):
		return
	var b: Beast = beasts[id]
	beasts.erase(id)
	b.die(from)
	if b.stats.size.y > 0.5:
		world.marks.splat(b.global_position + Vector3.UP * 0.5, randf_range(0.5, 0.9))
	bodies[id] = b
	get_tree().create_timer(150.0 if b.stats.gives else 12.0, false).timeout.connect(func(): body_gone(id))

@rpc("authority", "reliable")
func body_gone(id: int) -> void:
	if bodies.has(id):
		if is_instance_valid(bodies[id]):
			bodies[id].queue_free()
		bodies.erase(id)

@rpc("any_peer", "call_local", "reliable")
func req_carve(id: int) -> void:
	if not world.is_host() or not bodies.has(id) or bodies[id].carved:
		return
	var b: Beast = bodies[id]
	b.carved = true
	world.rpc_id(maxi(1, multiplayer.get_remote_sender_id()), "give", b.stats.gives.duplicate(), "harvest")
	_all("body_gone", [id])

func look_body(id: int) -> Dictionary:
	if not bodies.has(id):
		return {}
	var b: Beast = bodies[id]
	if b.stats.gives.is_empty():
		return {}
	var what := ", ".join(PackedStringArray(b.stats.gives.keys().map(func(k): return String(Data.ITEMS[k].name).to_lower())))
	return {"act": "carve", "id": id, "hold": 1.6 if b.stats.size.y > 0.5 else 0.8, "text": "Hold E  %s: take the %s" % [b.stats.name, what]}

## For somebody who has just joined.
func pack() -> Array:
	return beasts.values().map(func(b): return [b.zid, b.kind, b.global_position, b.herd])

func unpack(list: Array) -> void:
	for q in list:
		b_spawn(q[0], q[1], q[2], q[3])

const TIPS := {"snake": "Eastern brown snake! Back away slowly. A bite needs antivenom", "boomer": "A big red. Give it room, or it will box", "croc": "Crocodile! Get away from the water", "cassowary": "Cassowary! Back off, those claws are for real",
	"redback": "Redback spider. Small, and it bites", "dingo": "Dingoes. They get bold after dark", "boar": "Feral pig! Step aside when it charges", "magpie": "Magpie season. It will swoop if you hang about its tree", "dropbear": "DROP BEAR!"}

func _first_sight() -> void:
	if Engine.get_process_frames() % 20:
		return
	for b in beasts.values():
		if TIPS.has(b.kind) and not _seen.has(b.kind) and b.global_position.distance_to(world.me.global_position) < (b.stats.near + 6.0 if b.kind != "dropbear" else 2.5) and (b.kind != "dropbear" or b.state != Beast.IDLE):
			_seen[b.kind] = true
			world.hud.toast(TIPS[b.kind], 5.0)
			return
