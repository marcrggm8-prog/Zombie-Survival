class_name Player
extends CharacterBody3D
## Your own player is driven by keyboard and mouse here. Other players are
## copies that follow the positions they send.

const WALK := 4.3
const SPRINT := 6.8
const CROUCH := 2.2
const EYE := 1.62
const FULL_MAGS := {"pistol": 12, "shotgun": 0, "zapper": 0, "rifle": 5, "crossbow": 0, "nailgun": 0}

var world: Node
var peer := 1
var pname := "Survivor"
var mine := false
var hp := 100.0
var stamina := 100.0
var hunger := 100.0
var thirst := 100.0
var downed := false
var dead := false
var down_time := 0.0
var items := {}
var mags := FULL_MAGS.duplicate()
var weapon := "hatchet"
var crouching := false
var sprinting := false
var torch_on := false
var build_mode := false
var build_i := 1
var build_rot := 0
var look := Vector2.ZERO          # yaw, pitch
var invulnerable := 3.0

var cam: Camera3D
var torch: SpotLight3D
var body: Humanoid
var tag: Label3D
var view: Node3D
var gun: Node3D
var shape: CollisionShape3D
var ghost: MeshInstance3D
var ghost_mat: StandardMaterial3D
var ghost_key := ""
var ghost_spec := {}

var cooldown := 0.0
var reload_t := 0.0
var kick := 0.0
var bob := 0.0
var step_acc := 0.0
var hold_t := 0.0
var hold_on := ""
var look_at_info := {}
var net_pos := Vector3.ZERO
var net_look := Vector2.ZERO
var shown_speed := 0.0
var regen_wait := 0.0
var shake_t := 0.0
var swing_t := 0.0
var bed := ""
var level := 0
var xp := 0
var points := 0              # skill points not spent yet
var skills := {}             # skill -> level
var kills := 0
var seat := -1               # in the ute: 0 driver, 1 passenger, 2 and 3 in the tray
var ride := 0                # and which one: a place in world.rides
var _ute_yaw := 0.0
var _seat_ms := -9999
var _last_in_slot := {}
var warm := 100.0
var wet := 0.0               # 0 dry, 1 soaked
var bleed := 0.0             # seconds left
var sick := 0.0
var venom := 0.0           # seconds of it left in you
var armour := 0.0            # what is left of a padded vest
var cond := {}               # weapon -> how good it still is, 100 when missing
var mods := []               # upgrades made at a workbench
var sleeping := false
var _stats := {}
var _body_t := 0.0
var _warm_to := 100.0
var _by_fire := false
var pep := 0.0               # seconds of not getting tired
var trail := PackedVector3Array()      # the way down here, for those who follow
var mouth := Vector3.ZERO              # where it left the open air
var dig_mode := 0            # 0 scoop, 1 square, 2 ramp
var _dig_at := Vector3.INF
var _dig_n := 0.0
var _fill_cd := 0.0
var _ladder: Piece
const DIG_MODES := ["Scoop", "Square room", "Ramp"]

func setup(p_world: Node, id: int, p_name: String, is_mine: bool, colour: int) -> void:
	world = p_world
	peer = id
	pname = p_name
	mine = is_mine
	name = "P%d" % id
	collision_layer = 2
	collision_mask = 1 | 8 | 4 | World.BARS | Ute.LAYER if mine else 0
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	set_meta("peer", id)
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	torch = SpotLight3D.new()
	torch.spot_range = 32.0
	torch.spot_angle = 27.0
	torch.light_energy = 7.0
	torch.light_color = Color("fff0d2")
	torch.shadow_enabled = true
	torch.visible = false
	torch.light_projector = _torch_glass()
	if mine:
		cam = Camera3D.new()
		cam.fov = 76.0
		cam.near = 0.03
		cam.far = 1900.0
		cam.position.y = EYE
		add_child(cam)
		cam.current = true
		cam.add_child(torch)
		torch.light_cull_mask = 0xFFFFF & ~2     # don't dazzle our own hands
		torch.position = Vector3(0.2, -0.15, 0.1)
		view = Node3D.new()
		cam.add_child(view)
		ghost = MeshInstance3D.new()
		ghost.top_level = true
		ghost_mat = StandardMaterial3D.new()
		ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost.material_override = ghost_mat
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.visible = false
		add_child(ghost)
		items = Data.START_ITEMS.duplicate()
	else:
		body = Humanoid.create(false, "human", colour)
		add_child(body)
		tag = Label3D.new()
		tag.text = pname
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.1
		tag.pixel_size = 0.004
		tag.font_size = 48
		tag.outline_size = 12
		add_child(tag)
		torch.position = Vector3(0.2, 1.4, -0.3)
		add_child(torch)
	equip("pistol")

func eye() -> Vector3:
	return global_position + Vector3.UP * (1.05 if crouching else EYE)

func alive() -> bool:
	return not dead and not downed

func count(id: String) -> int:
	return items.get(id, 0)

func add(id: String, n: int) -> void:
	items[id] = maxi(0, count(id) + n)
	if items[id] == 0:
		items.erase(id)
		if id == weapon:
			equip("pistol" if count("pistol") > 0 else "hatchet")

func can_pay(cost: Dictionary) -> bool:
	for k in cost:
		if count(k) < cost[k]:
			return false
	return true

## The weapon's numbers with its upgrades, and worse when it is worn out.
func stats(id := weapon) -> Dictionary:
	if not _stats.has(id):
		var w: Dictionary = Data.WEAPON[id].duplicate()
		for m in mods:
			var d: Dictionary = Data.MODS[m]
			if d.for == id:
				w.merge(d.get("set", {}), true)
				for k in d.get("mul", {}):
					w[k] *= d.mul[k]
		_stats[id] = w
	return _stats[id]

## What the torch throws on the wall: a hot middle, rings from the reflector, a soft rim.
static var _glass: ImageTexture
static func _torch_glass() -> ImageTexture:
	if _glass or not Gfx.screen:
		return _glass
	const N := 128
	var im := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			var r := p.length()
			var a := p.angle()
			var k := 0.42 + 0.58 * exp(-r * r * 9.0)
			k *= 1.0 + 0.10 * sin(r * 34.0) * smoothstep(0.15, 0.4, r) + 0.05 * sin(a * 5.0 + r * 6.0)
			k *= smoothstep(1.0, 0.80, r)
			k = clampf(k, 0.0, 1.0)
			im.set_pixel(x, y, Color(k, k * lerpf(0.97, 0.90, r), k * lerpf(0.92, 0.72, r)))
	im.generate_mipmaps()
	_glass = ImageTexture.create_from_image(im)
	return _glass

func condition(id := weapon) -> float:
	return cond.get(id, 100.0)

func worn() -> float:
	return 1.0 if condition() >= 30.0 else (0.75 if condition() > 0.0 else 0.5)

func _wear() -> void:
	var was := condition()
	cond[weapon] = maxf(0.0, was - Data.WEAPON[weapon].wear * (1.0 if world.options.needs == "normal" else 0.5))
	if was >= 30.0 and condition() < 30.0:
		world.hud.toast("Your %s is wearing out. Fix it at a workbench or with a repair kit" % String(Data.ITEMS[weapon].name).to_lower(), 5.0)

func fix(id: String) -> bool:
	if condition(id) > 98.0 or not world.nearby(global_position).workbench or not can_pay(Data.FIX_COST):
		return false
	pay(Data.FIX_COST)
	cond.erase(id)
	Game.play("craft", -4.0)
	return true

func upgrade(m: String) -> bool:
	var d: Dictionary = Data.MODS[m]
	if m in mods or count(d.for) == 0 or not can_pay(d.cost) or not world.nearby(global_position).workbench:
		return false
	pay(d.cost)
	mods.append(m)
	_stats.clear()
	Game.play("craft", -4.0)
	world.hud.toast("%s: %s" % [d.name, d.text], 4.0)
	world.progress("mod")
	equip(d.for)
	return true

## What is wrong with you, for the screen: [[word, colour], ...]
func ailments() -> Array:
	var out := []
	if bleed > 0.0:
		out.append(["Bleeding (5)", Color("e0503c")])
	if sick > 0.0:
		out.append(["Sick", Color("a9c25a")])
	if venom > 0.0:
		out.append(["Venom (find antivenom)", Color("b98ae0")])
	if warm < 30.0:
		out.append(["Cold", Color("8fc4ee")])
	if wet > 0.5:
		out.append(["Soaked", Color("7fa9cf")])
	if _by_fire:
		out.append(["By the fire", Color("ffb061")])
	return out

## A good night's sleep.
func slept() -> void:
	hp = minf(max_hp(), hp + 30.0)
	stamina = 100.0
	hunger = maxf(5.0, hunger - 12.0)
	thirst = maxf(5.0, thirst - 12.0)
	sick = 0.0
	venom = 0.0
	warm = maxf(warm, 75.0)
	world.hud.toast("You slept well", 4.0)
	world.progress("sleep")

## What a skill is worth right now, 0 when not learned.
func skill(id: String) -> float:
	return skills.get(id, 0) * float(Data.SKILLS[id].step)

func max_hp() -> float:
	return 100.0 + skill("tough")

func gain(n: int) -> void:
	xp += n
	while xp >= Data.xp_for(level):
		xp -= Data.xp_for(level)
		level += 1
		points += 1
		Game.play("level", -4.0)
		world.hud.toast("Level %d! Press Tab to pick a skill" % (level + 1), 5.0)

func learn(id: String) -> void:
	if points > 0 and skills.get(id, 0) < 3:
		points -= 1
		skills[id] = skills.get(id, 0) + 1
		if id == "tough":
			hp += Data.SKILLS.tough.step
		Game.play("craft", -4.0)
		world.progress("skill")

## Everything that's yours, for the save file.
func pack() -> Dictionary:
	return {"items": items, "mags": mags, "weapon": weapon, "hp": hp, "hunger": hunger, "thirst": thirst, "pos": global_position, "yaw": look.x,
		"bed": bed, "level": level, "xp": xp, "points": points, "skills": skills, "kills": kills,
		"warm": warm, "wet": wet, "bleed": bleed, "sick": sick, "venom": venom, "armour": armour, "cond": cond, "mods": mods, "pep": pep}

func unpack(d: Dictionary) -> void:
	items = {}
	for k in d.items:
		if Data.ITEMS.has(k):
			items[k] = d.items[k]
	items["hatchet"] = 1
	items["shovel"] = 1
	mags.merge(d.mags, true)
	hunger = d.hunger
	thirst = d.thirst
	skills = d.skills.duplicate()
	hp = clampf(d.hp, 30.0, max_hp())
	bed = d.bed if world.pieces.has(d.bed) else ""
	level = d.level
	xp = d.xp
	points = d.points
	kills = d.kills
	warm = d.get("warm", 100.0)
	wet = d.get("wet", 0.0)
	bleed = d.get("bleed", 0.0)
	sick = d.get("sick", 0.0)
	venom = d.get("venom", 0.0)
	armour = d.get("armour", 0.0)
	pep = d.get("pep", 0.0)
	cond = d.get("cond", {}).duplicate()
	mods = d.get("mods", []).filter(func(m): return Data.MODS.has(m))
	_stats.clear()
	global_position = d.pos + Vector3.UP * 0.1
	look = Vector2(d.yaw, 0)
	invulnerable = 6.0
	equip(d.weapon if count(d.weapon) > 0 else "hatchet")

func vehicle() -> Ute:
	return world.rides[ride]

func set_seat(i: int) -> void:
	seat = i
	_seat_ms = Time.get_ticks_msec()
	velocity = Vector3.ZERO
	if body:
		body.sitting = i >= 0 and i < vehicle().spec.sit
		body.driving = i == 0
	if not mine:
		return
	shape.disabled = false
	_ute_yaw = vehicle().yaw
	if i >= 0:
		if build_mode:
			toggle_build()
		crouching = false
		(shape.shape as CapsuleShape3D).height = 1.75
		shape.position.y = 0.875
		look = Vector2(vehicle().yaw, -0.08) if i < vehicle().spec.sit else look
		view.visible = i != 0
	else:
		view.visible = true

func pay(cost: Dictionary) -> void:
	for k in cost:
		add(k, -cost[k])

func equip(id: String) -> void:
	if mine and count(id) <= 0:
		return
	weapon = id
	reload_t = 0.0
	if mine:
		if gun:
			gun.queue_free()
		gun = WeaponArt.make(id, mods)
		view.add_child(gun)
		for c in gun.get_children():
			if c is GeometryInstance3D:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := WeaponArt.hand(Color("d9a583"), Color("c8662e"))
		h.position = Vector3(0, -0.02, 0.02)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(h)
		if id in ["shotgun", "rifle", "crossbow"]:
			var h2 := WeaponArt.hand(Color("d9a583"), Color("c8662e"), 0.85)
			h2.position = Vector3(-0.015, 0.0, -0.38)
			h2.rotation = Vector3(0.28, -0.42, 0.3)
			h2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gun.add_child(h2)
		elif id in ["sledge", "shovel", "pickaxe", "spear", "axe"]:
			var h2 := WeaponArt.hand(Color("d9a583"), Color("c8662e"), 0.6)
			h2.position = Vector3(-0.005, 0.20, 0.02)
			h2.rotation = Vector3({"shovel": 1.25, "spear": 1.35}.get(id, 0.1), -0.5, 0.1)
			h2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gun.add_child(h2)
		_view_layer(gun)
		_pose_gun(1.0)
	elif body:
		body.hold(WeaponArt.make(id))

func _view_layer(n: Node) -> void:
	if n is VisualInstance3D:
		n.layers = 2
	if n is MeshInstance3D and n.material_override == null:
		n.material_override = LP.hand_material()
	for c in n.get_children():
		_view_layer(c)

func flags() -> int:
	return int(crouching) | int(torch_on) << 1 | int(downed) << 2 | int(dead) << 3 | int(sprinting) << 4

func apply_net(pos: Vector3, p_look: Vector2, wpn: int, f: int, p_hp: float) -> void:
	net_pos = pos
	net_look = p_look
	if Data.WEAPONS[wpn] != weapon:
		equip(Data.WEAPONS[wpn])
	crouching = f & 1
	torch_on = f & 2
	var was := downed or dead
	downed = f & 4
	dead = f & 8
	hp = p_hp
	torch.visible = torch_on and alive()
	if (downed or dead) != was:
		body.set_downed(downed or dead)
	visible = not dead
	tag.text = pname if not downed else pname + "\nDOWN! Hold E to help"
	tag.modulate = Color.WHITE if not downed else Color("ff9a5a")

func _unhandled_input(e: InputEvent) -> void:
	if not mine or world.ui_open() or dead:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := Game.mouse_sens * 0.01 * (0.25 if scoped() else (0.6 if Input.is_action_pressed("aim") else 1.0))
		look.x = wrapf(look.x - e.relative.x * s, -PI, PI)
		look.y = clampf(look.y - e.relative.y * s, -1.5, 1.5)
		return
	if downed or not e.is_pressed() or e.is_echo():
		return
	for i in Data.SLOTS.size():
		if e.is_action("slot%d" % (i + 1)):
			if build_mode:
				toggle_build()
			_pick_slot(i)
	if seat == 0:                     # hands on the wheel
		if e.is_action("torch"):
			vehicle().lights = not vehicle().lights
			Game.play("click", -8.0)
		elif e.is_action("fire"):
			world.rpc_id(1, "req_horn")
	if e.is_action("interact") and seat >= 0:
		world.rpc_id(1, "req_seat", -1)
		hold_on = ""
	elif seat == 0 and (e.is_action("torch") or e.is_action("fire")):
		pass
	elif e.is_action("throw"):
		throw_bottle()
	elif e.is_action("bomb"):
		throw_bottle("bomb")
	elif e.is_action("torch"):
		torch_on = not torch_on
		torch.visible = torch_on
		Game.play("click", -8.0)
	elif e.is_action("build") and seat < 0:
		toggle_build()
	elif e.is_action("mode") and seat < 0:
		if build_mode:
			build_tab(1)
		elif Data.WEAPON[weapon].has("dig"):
			dig_mode = (dig_mode + 1) % 3
			ghost.visible = false
			ghost_key = ""
			Game.play("click", -10.0)
			world.hud.toast("Digging: " + DIG_MODES[dig_mode], 1.5)
	elif e.is_action("reload"):
		if build_mode:
			build_rot = (build_rot + 1) % 4
		else:
			reload()
	elif e.is_action("bandage"):
		use("medkit" if count("medkit") > 0 and (count("bandage") == 0 or hp < 40.0) else "bandage")
	elif e.is_action("eat"):
		_first(["damper", "stew", "soup", "grilled_fish", "jam", "veg", "food", "berries"], "food")
	elif e.is_action("drink"):
		_first(["tea", "water"] if warm < 45.0 or sick > 0.0 else ["water", "tea"], "water")
	elif e.is_action("wheel_up") or e.is_action("wheel_down"):
		var d := -1 if e.is_action("wheel_up") else 1
		if build_mode:
			var tab: Array = Data.TAB_PIECES[tab_of()]
			build_i = Data.PIECE_ORDER.find(tab[posmod(tab.find(Data.PIECE_ORDER[build_i]) + d, tab.size())])
		else:
			var i := Data.WEAPONS.find(weapon)
			for k in Data.WEAPONS.size():
				i = posmod(i + d, Data.WEAPONS.size())
				if count(Data.WEAPONS[i]) > 0:
					equip(Data.WEAPONS[i])
					break
	elif build_mode and e.is_action("upgrade"):
		_upgrade()
	elif build_mode and e.is_action("dismantle"):
		if look_at_info.has("pid"):
			world.rpc_id(1, "req_dismantle", look_at_info.pid)
	elif build_mode and e.is_action("fire"):
		try_place()

func tab_of() -> int:
	for i in Data.TAB_PIECES.size():
		if Data.PIECE_ORDER[build_i] in Data.TAB_PIECES[i]:
			return i
	return 0

func build_tab(d: int) -> void:
	var i := posmod(tab_of() + d, Data.TABS.size())
	build_i = Data.PIECE_ORDER.find(Data.TAB_PIECES[i][0])
	Game.play("click", -12.0)

func _first(list: Array, otherwise: String) -> void:
	for id in list:
		if count(id) > 0:
			use(id)
			return
	use(otherwise)

## The same number again swaps to the other weapon kept there.
func _pick_slot(i: int) -> void:
	var have: Array = Data.SLOTS[i].filter(func(w): return count(w) > 0)
	if have.is_empty():
		return
	var at := have.find(weapon)
	var pick: String = have[(at + 1) % have.size()] if at >= 0 else _last_in_slot.get(i, have[0])
	if not pick in have:
		pick = have[0]
	_last_in_slot[i] = pick
	if pick != weapon:
		equip(pick)

func scoped() -> bool:
	return Data.WEAPON[weapon].has("zoom") and Input.is_action_pressed("aim") and alive() and not build_mode and reload_t <= 0.0 and seat != 0 and not world.ui_open()

func throw_bottle(what := "molotov") -> void:
	if build_mode or seat == 0 or cooldown > 0.0:
		return
	if count(what) <= 0:
		world.hud.toast("No fire bottles. Make them from cloth and a fuel can (Tab)" if what == "molotov" else "No ticking bombs. Make them at a workbench (Tab)")
		return
	add(what, -1)
	cooldown = 0.6
	swing_t = 1.0
	world.rpc("fx_swing", peer)
	world.rpc_id(1, "req_throw", cam.global_position + aim_dir() * 0.5, aim_dir() * 15.0 + Vector3.UP * 2.6 + Vector3(velocity.x, 0, velocity.z) * 0.5, "bottle" if what == "molotov" else "bomb")
	world.progress("fire" if what == "molotov" else "bomb")

func toggle_build() -> void:
	build_mode = not build_mode
	view.visible = not build_mode
	ghost.visible = false
	if build_mode:
		world.progress("build_menu")

func use(id: String) -> bool:
	if count(id) <= 0:
		world.hud.toast("No %s left" % String(Data.ITEMS[id].name).to_lower())
		return false
	var u: Dictionary = Data.ITEMS[id].use
	if id in ["bandage", "medkit"] and hp >= max_hp() - 0.5 and bleed <= 0.0 and not (u.has("cure") and sick + venom > 0.0):
		world.hud.toast("You're already healthy")
		return false
	if u.has("armour") and armour > 95.0:
		world.hud.toast("Your vest is still good")
		return false
	if u.has("mend"):
		if condition() > 95.0:
			world.hud.toast("Your %s is in good shape. Hold the one that needs fixing" % String(Data.ITEMS[weapon].name).to_lower())
			return false
		cond[weapon] = minf(100.0, condition() + u.mend)
		world.hud.toast("%s: %d%%" % [Data.ITEMS[weapon].name, condition()])
	add(id, -1)
	hp = minf(max_hp(), hp + u.get("hp", 0) * (1.0 + skill("medic")))
	hunger = minf(100.0, hunger + u.get("hunger", 0))
	thirst = minf(100.0, thirst + u.get("thirst", 0))
	warm = minf(100.0, warm + u.get("warm", 0))
	if u.has("pep"):
		pep = u.pep
		stamina = 100.0
		world.hud.toast("You could run all day", 3.0)
	if u.has("armour"):
		armour = u.armour
		world.hud.toast("You put the vest on")
	if id in ["bandage", "medkit"]:
		bleed = 0.0
	if u.has("cure"):
		sick = 0.0
		if venom > 0.0:
			if id in ["antivenom", "medkit"]:
				venom = 0.0
				world.hud.toast("The antivenom is working. You can feel your hands again", 4.0)
			else:
				venom *= 0.6
	if u.has("sick") and randf() < u.sick * (1.0 - skill("medic") * 0.7):
		sick = 45.0
		world.hud.toast("That wasn't good. You feel sick", 4.0)
	Game.play("eat" if u.has("hunger") or u.has("thirst") else ("craft" if u.has("mend") else "cloth"), -4.0)
	return true

func craft(r: Dictionary) -> bool:
	if r.has("near") and not world.nearby(global_position)[r.near]:
		world.hud.toast("Stand near " + Data.STATIONS[r.near])
		return false
	if not can_pay(r.cost):
		world.hud.toast("You need " + Data.cost_text(r.cost))
		return false
	if Data.single(r.out) and count(r.out) > 0:
		world.hud.toast("You already have one")
		return false
	pay(r.cost)
	add(r.out, r.n)
	Game.play("craft", -4.0)
	world.hud.toast("Made %s%s" % [Data.ITEMS[r.out].name, " x%d" % r.n if r.n > 1 else ""])
	world.progress("craft")
	if r.near == "furnace" if r.has("near") else false:
		world.progress("smelt")
	if r.out == "water":
		world.progress("boil")
	if r.out == "steak":
		world.progress("hunt")
	return true

func reload() -> void:
	var w := stats()
	if w.has("melee") or reload_t > 0.0 or mags[weapon] >= w.mag:
		return
	if count(w.ammo) <= 0:
		world.hud.toast("Out of %s. Press Tab to craft more" % String(Data.ITEMS[w.ammo].name).to_lower())
		return
	reload_t = w.reload / (1.0 + skill("hands"))
	Game.play("reload", -4.0)

func _finish_reload() -> void:
	var w := stats()
	var n := mini(w.mag - mags[weapon], count(w.ammo))
	mags[weapon] += n
	add(w.ammo, -n)

func _physics_process(delta: float) -> void:
	if not mine and seat >= 0:
		global_position = vehicle().seat_pos(seat)
		look = Vector2(lerp_angle(look.x, net_look.x, minf(1.0, delta * 14.0)), lerpf(look.y, net_look.y, minf(1.0, delta * 14.0)))
		rotation.y = vehicle().yaw if seat < vehicle().spec.sit else look.x
		torch.rotation.x = look.y
		if alive():
			body.animate(delta, 0.0, false, look.y, false)
		return
	if not mine:
		var before := global_position
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 14.0)) if global_position.distance_to(net_pos) < 5.0 else net_pos
		look.x = lerp_angle(look.x, net_look.x, minf(1.0, delta * 14.0))
		look.y = lerpf(look.y, net_look.y, minf(1.0, delta * 14.0))
		rotation.y = look.x
		torch.rotation.x = look.y
		shown_speed = lerpf(shown_speed, Vector2(before.x - global_position.x, before.z - global_position.z).length() / delta, 0.25)
		if alive():
			body.animate(delta, shown_speed, false, look.y, crouching)
		return
	invulnerable -= delta
	rotation.y = look.x
	_needs(delta)
	if downed:
		down_time -= delta
		if down_time <= 0.0:
			world.local_died()
	var frozen: bool = world.ui_open() or not alive()
	if sleeping:
		if not alive() or not frozen and (Input.get_vector("left", "right", "forward", "back") != Vector2.ZERO or Input.is_action_just_pressed("jump")):
			world.rpc_id(1, "req_sleep", false)
		frozen = true
	if seat >= 0:
		_ride(delta, frozen)
		return
	var wish := Vector2.ZERO
	if not frozen:
		wish = Input.get_vector("left", "right", "forward", "back")
	var want_crouch := Input.is_action_pressed("crouch") and not frozen
	if want_crouch != crouching and (want_crouch or _head_room()):
		crouching = want_crouch
		(shape.shape as CapsuleShape3D).height = 1.2 if crouching else 1.75
		shape.position.y = 0.6 if crouching else 0.875
	sprinting = Input.is_action_pressed("sprint") and wish.y < -0.3 and not crouching and stamina > 1.0 and not frozen and not Input.is_action_pressed("aim")
	var starving := hunger <= 0.0 or thirst <= 0.0
	stamina = clampf(stamina + delta * (-14.0 * (0.25 if pep > 0.0 else 1.0) / (1.0 + skill("fit")) if sprinting else (9.0 if starving or warm < 30.0 or sick > 0.0 else 18.0)), 0.0, 100.0)
	var sp := CROUCH if crouching else (SPRINT * (1.0 + 0.18 * skill("fit")) if sprinting else WALK)
	if world.wire_at(global_position):
		sp *= 0.45
	sp *= 1.0 - 0.45 * world.water_depth(global_position)
	var dir := (transform.basis * Vector3(wish.x, 0, wish.y)) * sp
	var grip := 11.0 if is_on_floor() else 2.5
	velocity.x = lerpf(velocity.x, dir.x, minf(1.0, delta * grip))
	velocity.z = lerpf(velocity.z, dir.z, minf(1.0, delta * grip))
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and not frozen and stamina > 8.0:
			velocity.y = 6.4
			stamina -= 8.0
	else:
		velocity.y -= 18.0 * delta
	_climb(wish)
	move_and_slide()
	if global_position.y < Dig.Y0:
		global_position = world.town.spawn_point if Land.in_core(global_position.x, global_position.z) else Vector3(global_position.x, world.town.dig.top(global_position.x, global_position.z) + 0.5, global_position.z)
	shown_speed = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and shown_speed > 1.0:
		step_acc += shown_speed * delta
		if step_acc > 2.3:
			step_acc = 0.0
			Game.play("step", -16.0 if crouching else (-7.0 if sprinting else -11.0))
	_work_gun(delta, frozen)

## Walk into a ladder to go up it, look down to go down it, let go of the keys to hang on.
func _climb(wish: Vector2) -> void:
	_ladder = world.ladder_at(global_position)
	if _ladder == null or velocity.y > 5.0:
		return
	var at: Vector3 = _ladder.global_transform.affine_inverse() * global_position
	var into := (_ladder.global_basis.inverse() * (transform.basis * Vector3(wish.x, 0, wish.y))).z
	if is_on_floor() and at.y < 0.25 and into > -0.3:
		return
	var v := 0.0
	if wish.y != 0.0:
		v = -signf(wish.y) * Data.LADDER_SPEED
		if look.y < -0.55 and at.y > 0.15:
			v = -v
	if v > 0.0 and at.y > 3.25:        # at the top: step off
		v = 0.6
	elif v != 0.0:
		velocity.x *= 0.35
		velocity.z *= 0.35
	if not is_on_floor() or v > 0.0 or at.y > 0.3:
		velocity.y = v

## Remembers the way in from the open air, without the loops.
func leave_trail(dig: Dig) -> void:
	var at := global_position
	if at.y > -0.5 or dig.tiles.is_empty():
		mouth = at
		trail.clear()
		return
	if trail.is_empty():
		trail.append(mouth)
	if trail[-1].distance_to(at) < 0.9:
		return
	for i in trail.size():
		if trail[i].distance_to(at) < 0.8:
			trail.resize(i + 1)
			return
	if trail.size() < 400:
		trail.append(at)

## In the ute: carried along, and looking around turns with it.
func _ride(delta: float, frozen: bool) -> void:
	global_position = vehicle().seat_pos(seat)
	look.x = wrapf(look.x + wrapf(vehicle().yaw - _ute_yaw, -PI, PI), -PI, PI)
	_ute_yaw = vehicle().yaw
	rotation.y = look.x
	velocity = Vector3.ZERO
	sprinting = false
	shown_speed = 0.0
	stamina = minf(100.0, stamina + delta * 18.0)
	if seat != 0:
		_work_gun(delta, frozen)

func _work_gun(delta: float, frozen: bool) -> void:
	cooldown -= delta
	_fill_cd -= delta
	if not frozen and not build_mode and _fill_cd <= 0.0 and Input.is_action_pressed("aim") and Data.WEAPON[weapon].has("dig"):
		fill_in()
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			_finish_reload()
	if not frozen and not build_mode and Input.is_action_pressed("fire") and cooldown <= 0.0 and reload_t <= 0.0:
		fire()

func _head_room() -> bool:
	return world.clear_line(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 1.8)

func _needs(delta: float) -> void:
	if dead:
		return
	pep = maxf(0.0, pep - delta)
	var normal: bool = world.options.needs == "normal"
	var slow := 1.0 - 0.4 * skill("medic")
	hunger = maxf(0.0, hunger - slow * delta * (100.0 / 720.0 if normal else 100.0 / 1800.0))
	thirst = maxf(0.0, thirst - slow * delta * (100.0 / 540.0 if normal else 100.0 / 1500.0))
	if downed:
		return
	_body(delta, normal)
	if downed:
		return
	regen_wait -= delta
	if hunger > 25.0 and thirst > 25.0 and regen_wait <= 0.0 and warm >= 30.0 and sick <= 0.0 and bleed <= 0.0 and venom <= 0.0:
		hp = minf(max_hp(), hp + delta * 1.2)
	# light: an empty bar only slows you down. normal: it hurts.
	if normal and (hunger <= 0.0 or thirst <= 0.0):
		hp -= delta * 0.8
		if hp <= 0.0:
			world.local_down()

## Warmth, wet clothes, bleeding and a bad stomach. Light: they slow you down
## and sting a bit. Normal: they can finish you.
func _body(delta: float, normal: bool) -> void:
	_body_t -= delta
	if _body_t <= 0.0:
		_body_t = 0.5
		var at := global_position
		var roof: bool = world.under_roof(at)
		_by_fire = world.fire_near(at, 5.0) != null or world.hazards_near(at)
		var deep: float = world.water_depth(at)
		if deep > 0.05:
			wet = minf(1.0, wet + 0.5 * maxf(0.15, deep))
		elif world.weather.rain > 0.1 and not roof and seat != 0 and seat != 1:
			wet = minf(1.0, wet + 0.5 * 0.022 * world.weather.rain)
		else:
			wet = maxf(0.0, wet - 0.5 * (0.05 if _by_fire else 0.010))
		var day := smoothstep(5.5, 8.5, world.clock) * smoothstep(21.5, 18.5, world.clock)
		_warm_to = lerpf(36.0, 100.0, day) - 45.0 * wet + (70.0 if _by_fire else 0.0) + (25.0 if roof or seat in [0, 1] else 0.0) + (30.0 if count("coat") else 0.0) + (10.0 if sprinting else 0.0)
		_warm_to = clampf(_warm_to, 0.0 if normal else 15.0, 100.0)
	warm += (_warm_to - warm) * delta * (0.06 if _warm_to > warm else 0.017)
	var loss := 0.0
	if warm < 6.0 and normal:
		loss += 0.5
	if bleed > 0.0:
		bleed -= delta
		loss += 0.6 if normal else 0.3
	if sick > 0.0:
		sick -= delta
		if hp > 25.0:
			loss += 0.35
	if venom > 0.0:
		venom -= delta
		loss += 1.1 if normal else 0.7
		if venom <= 0.0:
			world.hud.toast("The bite has worn off", 3.0)
	if loss > 0.0 and (normal or hp > 12.0):
		hp -= loss * delta
		if hp <= 0.0:
			hp = 0.0
			world.local_down()

## Bitten by something with poison in it. Gaiters stop most of it below the knee.
func envenom(secs: float, by: String) -> void:
	if not alive() or invulnerable > 0.0:
		return
	if count("gaiters"):
		secs *= 0.3
	venom = clampf(venom + secs, 0.0, 70.0)
	var easy: bool = world.options.needs != "normal"
	world.hud.toast("Bitten by a %s! %s" % [String(Data.BEASTS[by].name).to_lower(), "The gaiters took most of it" if count("gaiters") else ("Antivenom or a first aid kit stops it" if count("antivenom") + count("medkit") > 0 or not easy else "Sit it out, or find antivenom")], 5.0)

func hurt(dmg: float, from: Vector3) -> void:
	if not alive() or invulnerable > 0.0:
		return
	if armour > 0.0:
		armour = maxf(0.0, armour - dmg * 0.8)
		dmg *= 0.65
		if armour == 0.0:
			world.hud.toast("Your vest is in shreds")
	if count("hardhat"):
		dmg *= 0.88
	var easy: bool = world.options.needs != "normal"
	if dmg >= (6.0 if armour > 0.0 else 9.0) and randf() < (0.10 if easy else 0.18) and world.bitten(from):
		if bleed <= 0.0:
			world.hud.toast("You're bleeding! Press 5 for a bandage", 4.0)
		bleed = 25.0 if easy else 50.0
	hp -= dmg
	regen_wait = 6.0
	shake_t = 0.3
	Game.play("hurt", -3.0)
	world.hud.hit_flash(from)
	if hp <= 0.0:
		hp = 0.0
		world.local_down()

func aim_dir(spread_deg := 0.0) -> Vector3:
	var b := Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
	var s := deg_to_rad(spread_deg)
	var a := randf() * TAU
	var r := s * sqrt(randf())
	return (b * Vector3(cos(a) * tan(r), sin(a) * tan(r), -1)).normalized()

func fire() -> void:
	var w := stats()
	cooldown = 1.0 / w.rate / (1.0 + skill("hands") * (0.6 if w.has("melee") else 0.0))
	if w.has("melee"):
		if stamina < 6.0:
			cooldown = 0.2
			return
		if w.has("dig") and count("gloves"):
			cooldown *= 0.72
		stamina -= (6.0 if not w.has("dig") else 2.5) * (0.3 if pep > 0.0 else 1.0)
		swing_t = 1.0
		Game.play("swing", -6.0)
		world.rpc("fx_swing", peer)
		get_tree().create_timer(0.13).timeout.connect(_melee_hit)
		return
	if mags[weapon] <= 0:
		if count(w.ammo) > 0:
			reload()
		else:
			Game.play("click", -4.0)
			world.hud.toast("Out of %s" % String(Data.ITEMS[w.ammo].name).to_lower())
		return
	if randf() < (0.0 if condition() >= 30.0 else (0.06 if condition() > 0.0 else 0.15)):
		cooldown = 0.7
		Game.play("click", -2.0)
		world.hud.toast("Jammed!", 1.2)
		return
	_wear()
	mags[weapon] -= 1
	kick = minf(1.6, kick + 1.0)
	look.y = minf(1.5, look.y + deg_to_rad(w.kick) * (1.0 - skill("steady")) * (0.5 if Input.is_action_pressed("aim") else 1.0))
	var spread: float = w.spread * (1.0 - skill("steady")) * (0.45 if Input.is_action_pressed("aim") else 1.0) * (0.8 if crouching else 1.0) + shown_speed * 0.12
	var from := cam.global_position
	var muzzle: Vector3 = (gun.get_node("Muzzle") as Node3D).global_position
	var hits := {}
	var walls := {}
	var things := {}
	var ends := PackedVector3Array()
	var shots := []
	for i in w.pellets:
		var dir := aim_dir(spread)
		shots.append(world.shoot_ray(from, dir, w.range, self))
		# a rifle round goes on through
		for k in 2:
			if not w.has("pierce") or not shots[-1].has("zid"):
				break
			shots.append(world.shoot_ray(shots[-1].pos + dir * 0.85, dir, w.range * 0.6, self))
		ends.append(shots[-1].pos)
	for hit in shots:
		if hit.has("glass"):
			world.rpc_id(1, "req_glass", hit.glass, hit.glass_pos)
		if hit.has("wid"):
			walls[hit.wid] = [walls.get(hit.wid, [0.0])[0] + w.wall, hit.pos]
		if hit.has("prop"):
			things[hit.prop] = [things.get(hit.prop, [0.0])[0] + maxf(w.wall, 2.0) * 2.2, hit.pos]
		if hit.has("zid"):
			var h: Dictionary = hits.get(hit.zid, {"dmg": 0.0, "head": false, "pos": hit.pos})
			h.dmg += w.dmg * worn() * (w.head * (1.0 + 0.5 * skill("steady")) if hit.head else 1.0)
			h.head = h.head or hit.head
			hits[hit.zid] = h
	var quiet := "pistol_quiet" in mods and weapon == "pistol"
	world.fx_shot(peer, weapon, muzzle, ends, quiet)
	world.rpc("fx_shot", peer, weapon, muzzle, ends, quiet)
	if weapon == "crossbow" and shots[0].has("solid") and randf() < 0.75:
		world.marks.bolt(shots[0].pos, aim_dir())
	for i in things:
		world.rpc_id(1, "req_prop", i, things[i][0], things[i][1])
	for z in hits:
		world.rpc_id(1, "req_hit", z, hits[z].dmg, hits[z].pos, weapon, hits[z].head)
		world.hud.hit_marker(hits[z].head)
	for i in walls:
		if walls[i][0] > 0.0:
			world.rpc_id(1, "req_wall", i, walls[i][0], walls[i][1])
	world.rpc_id(1, "req_noise", global_position, w.noise)

func _melee_hit() -> void:
	var w := stats()
	if not alive() or not w.has("melee"):
		return
	# a small fan of rays, so you don't have to aim perfectly
	for off in [0.0, 0.16, -0.16, 0.3, -0.3]:
		var d := aim_dir().rotated(Vector3.UP, off)
		var hit: Dictionary = world.shoot_ray(cam.global_position, d, w.range, self)
		if hit.has("zid"):
			world.rpc_id(1, "req_hit", hit.zid, w.dmg * worn() * (1.6 if hit.head else 1.0), hit.pos, weapon, hit.head)
			world.hud.hit_marker(hit.head)
			_wear()
			return
		if hit.has("hid"):
			_wear()
			var tree: bool = world.crop_of(hit.hid).get("spec", {"kind": ""}).kind == "tree"
			if not weapon in (["hatchet", "axe"] if tree else ["hatchet", "axe", "sledge", "pickaxe"]):
				Game.play("bat", -6.0)
				world.hud.toast("The hatchet is the tool for that (1)")
				return
			world.rpc_id(1, "req_harvest", hit.hid, hit.pos, w.get("chop", 1) if tree else 1)
			return
		if hit.has("prop"):
			_wear()
			world.rpc_id(1, "req_prop", hit.prop, maxf(w.wall, w.dmg * 0.45) * worn(), hit.pos)
			return
		if hit.has("glass") and off == 0.0:
			world.rpc_id(1, "req_glass", hit.glass, hit.glass_pos)
			return
		if hit.has("wid") and off == 0.0:
			_wear()
			world.rpc_id(1, "req_wall", hit.wid, w.wall * worn(), hit.pos)
			world.rpc_id(1, "req_noise", hit.pos, 14.0)
			return
		if hit.has("dirt") and off == 0.0 and w.has("dig"):
			dig_here(hit.pos, hit.normal, w)
			return
		if hit.has("solid") and off == 0.0:
			Game.play("thud", -8.0)
			return

## The hole this swing is working on: [shape, numbers, how many swings more than a scoop it takes]
func dig_plan(at: Vector3, normal: Vector3) -> Array:
	match dig_mode:
		1:
			var c := ((at - normal * 0.35) / 1.5).floor() * 1.5
			return [Dig.BOX, PackedFloat32Array([c.x, c.y, c.z, c.x + 1.5, c.y + 1.5, c.z + 1.5]), 1]
		2:
			var turn := posmod(roundi(look.x / (PI / 2)), 4)
			var f := Basis(Vector3.UP, turn * PI / 2) * Vector3.FORWARD
			var near := global_position + f * 2.0
			var c := Vector3(floorf(near.x / 3.0) * 3.0 + 1.5, roundf(global_position.y / 3.0) * 3.0, floorf(near.z / 3.0) * 3.0 + 1.5) - f * 1.5
			if look.y < 0.05:        # looking down: it goes down from here
				c += f * 6.0 + Vector3.DOWN * 3.0
				turn = (turn + 2) % 4
			return [Dig.RAMP, PackedFloat32Array([c.x, c.y, c.z, turn]), 5]
	var r := 1.15 if stats().has("big") else 0.95
	var p := at - normal * 0.25
	return [Dig.BALL, PackedFloat32Array([p.x, p.y, p.z, r]), 1]

func dig_here(at: Vector3, normal: Vector3, w: Dictionary) -> void:
	var plan := dig_plan(at, normal)
	var why: String = world.dig_why(false, plan[0], plan[1])
	if why != "":
		Game.play("thud", -8.0)
		world.hud.toast(why, 2.0)
		return
	_wear()
	var key := Dig.bounds(plan[0], plan[1]).get_center()
	if key.distance_to(_dig_at) > (1.1 if plan[0] == Dig.BALL else 0.2):
		_dig_at = key
		_dig_n = 0.0
	_dig_n += 1.0
	var what := Dig.soil(at - normal * 0.3)
	Game.play("step" if what in ["dirt", "clay"] else "clang", -4.0 if what in ["dirt", "clay"] else -9.0)
	world.burst(at, Dig.SOIL[what], 5, 1.8)
	if _dig_n >= w.dig[what] * plan[2]:
		_dig_at = Vector3.INF
		world.rpc_id(1, "req_dig", false, plan[0], plan[1], 0)
		world.progress("dig")

## Right click with a shovel: pile earth up again.
func fill_in() -> void:
	_fill_cd = 0.45
	var hit: Dictionary = world.shoot_ray(cam.global_position, aim_dir(), 4.2, self)
	if not hit.has("dirt"):
		return
	var q := PackedFloat32Array([hit.pos.x + hit.normal.x * 0.1, hit.pos.y + hit.normal.y * 0.1, hit.pos.z + hit.normal.z * 0.1, 0.85])
	var shape_ := Dig.BALL
	if dig_mode == 1:
		var c: Vector3 = ((hit.pos + hit.normal * 0.35) / 1.5).floor() * 1.5
		q = PackedFloat32Array([c.x, c.y, c.z, c.x + 1.5, c.y + 1.5, c.z + 1.5])
		shape_ = Dig.BOX
	if count("dirt") < 3:
		world.hud.toast("You need 3 dirt to pile up. Dig some first", 2.0)
		_fill_cd = 1.0
		return
	var why: String = world.dig_why(true, shape_, q)
	if why != "":
		world.hud.toast(why, 2.0)
		_fill_cd = 0.8
		return
	add("dirt", -3)
	swing_t = 0.7
	world.rpc("fx_swing", peer)
	world.rpc_id(1, "req_dig", true, shape_, q, 3)

## What the screen says when you look at the ground, and the outline of what you would dig.
func look_dirt(h: Dictionary) -> Dictionary:
	if build_mode or not Data.WEAPON[weapon].has("dig"):
		return {}
	var what := Dig.soil(h.position - h.normal * 0.3)
	var n: int = stats().dig[what]
	var names := {"dirt": "dirt", "clay": "clay", "stone": "stone", "coal": "COAL", "iron_ore": "IRON ORE", "gold": "GOLD"}
	return {"text": "%s: %s%s     T  Change     Right click  Pile up" % [DIG_MODES[dig_mode], names[what], "" if n < 3 else ("   (slow going, use a pickaxe)" if weapon == "shovel" else "")], "dirt": [h.position, h.normal]}

func _dig_ghost() -> void:
	var on: bool = dig_mode > 0 and look_at_info.has("dirt")
	ghost.visible = on
	if not on:
		return
	var plan := dig_plan(look_at_info.dirt[0], look_at_info.dirt[1])
	var key := "dig%d" % plan[0]
	if ghost_key != key:
		ghost_key = key
		for c in ghost.get_children():
			c.queue_free()
		var lp := LP.new(2)
		if plan[0] == Dig.BOX:
			lp.box(Vector3.ONE * 0.75, Vector3.ONE * 1.5, Color.WHITE)
		else:
			for i in 6:
				lp.box(Vector3(0, 0.25 + i * 0.5, -0.5 - i), Vector3(3.0, 0.06, 1.0), Color.WHITE)
				for s in [-1.47, 1.47]:
					lp.box(Vector3(s, 1.45 + i * 0.5, -0.5 - i), Vector3(0.06, 2.4, 1.0), Color.WHITE)
		ghost.mesh = lp.mesh()
	ghost.global_transform = Transform3D(Basis(Vector3.UP, plan[1][3] * PI / 2 if plan[0] == Dig.RAMP else 0.0), Vector3(plan[1][0], plan[1][1], plan[1][2]))
	ghost_mat.albedo_color = Color(0.95, 0.80, 0.45, 0.20) if world.dig_why(false, plan[0], plan[1]) == "" else Color(1.0, 0.35, 0.25, 0.25)

func _process(delta: float) -> void:
	if not mine:
		return
	shake_t = maxf(0.0, shake_t - delta)
	kick = lerpf(kick, 0.0, minf(1.0, delta * 12.0))
	swing_t = maxf(0.0, swing_t - delta * 3.2)
	var eye_y := 1.05 if crouching else EYE
	if downed:
		eye_y = 0.45
	elif seat in [0, 1]:
		eye_y += 0.10
	bob += delta * shown_speed * 1.9
	var amt := clampf(shown_speed / 6.0, 0.0, 1.0) * float(is_on_floor())
	cam.position.y = lerpf(cam.position.y, eye_y + sin(bob * 2.0) * 0.025 * amt, minf(1.0, delta * 14.0))
	cam.rotation = Vector3(look.y, 0, (0.35 if downed else 0.0) + sin(bob) * 0.004 * amt)
	if sick > 0.0:
		cam.rotation += Vector3(sin(bob * 0.3 + sick * 0.9) * 0.018, 0, sin(sick * 1.3) * 0.03) * minf(1.0, sick * 0.2)
	if sleeping:
		cam.position.y = lerpf(cam.position.y, 0.55, minf(1.0, delta * 20.0))
		cam.rotation.z = 0.5
	if shake_t > 0.0:
		cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * shake_t
	var aiming: bool = Input.is_action_pressed("aim") and alive() and not build_mode and not world.ui_open() and seat != 0 and not Data.WEAPON[weapon].has("melee")
	var zoom: float = Data.WEAPON[weapon].get("zoom", 52.0)
	if gun and seat != 0:
		gun.visible = not (scoped() and cam.fov < 45.0)      # you see the scope instead
	if seat >= 0:                     # smoother than waiting for the next physics step
		global_position = vehicle().seat_pos(seat)
	cam.fov = lerpf(cam.fov, zoom if aiming and reload_t <= 0.0 else (81.0 if sprinting else 76.0), minf(1.0, delta * 10.0))
	_pose_gun(minf(1.0, delta * 12.0), aiming)
	_scan(delta)
	if build_mode:
		_update_ghost()
	elif Data.WEAPON[weapon].has("dig"):
		_dig_ghost()
	elif ghost.visible:
		ghost.visible = false

func _pose_gun(k: float, aiming := false) -> void:
	if not gun:
		return
	var p := Vector3(0.2, -0.2, -0.42)
	var r := Vector3.ZERO
	if Data.WEAPON[weapon].has("melee"):
		p = Vector3(0.28, -0.26, -0.45)
		r = Vector3(-0.35, 0.25, -0.15)
		var s := sin(swing_t * PI)
		p += Vector3(-0.22, 0.02, -0.16) * s
		r += Vector3(-1.0, 0.5, 0.5) * s
		if weapon == "spear":
			p = Vector3(0.24, -0.20, -0.25) + Vector3(-0.10, 0.06, -0.62) * s
			r = Vector3(-1.38, 0.06, 0.0)
		elif weapon == "shovel":
			p = Vector3(0.22, -0.30, -0.36) + Vector3(-0.10, -0.06, -0.30) * s
			r = Vector3(-1.05, 0.22, 0.0) + Vector3(-0.75, 0.0, 0.25) * s
		elif weapon in ["pickaxe", "axe"]:
			p += Vector3(-0.06, -0.08, 0.02)
			r.x += 0.50 * sin(clampf(swing_t * 1.6 - 0.6, 0.0, 1.0) * PI)
		if weapon == "sledge":
			p += Vector3(-0.06, -0.06, 0.02)
			r.x += 0.55 * sin(clampf(swing_t * 1.6 - 0.6, 0.0, 1.0) * PI)
	elif weapon in ["shotgun", "rifle", "crossbow"]:
		p = Vector3(0.17, -0.19, -0.3)
	if swing_t > 0.0 and not Data.WEAPON[weapon].has("melee"):      # throwing a bottle
		p += Vector3(-0.05, -0.22, 0.05) * sin(swing_t * PI)
	if aiming:
		p = {"pistol": Vector3(0, -0.098, -0.4), "shotgun": Vector3(0, -0.135, -0.3), "zapper": Vector3(0, -0.2, -0.36), "rifle": Vector3(0, -0.135, -0.3), "crossbow": Vector3(0, -0.125, -0.3), "nailgun": Vector3(0, -0.11, -0.4)}.get(weapon, p)
	if sprinting:
		r += Vector3(-0.45, 0.5, 0.0)
		p += Vector3(0, -0.04, 0)
	if reload_t > 0.0:
		var w := stats()
		var q := sin(clampf(reload_t / w.get("reload", 1.0), 0, 1) * PI)
		r += Vector3(-0.7, 0.3, 0.3) * q
		p.y -= 0.12 * q
	var amt := clampf(shown_speed / 6.0, 0.0, 1.0) * (0.25 if aiming else 1.0)
	p += Vector3(sin(bob) * 0.012, -absf(cos(bob)) * 0.014, 0) * amt
	p.z += kick * 0.045
	r.x += kick * 0.11
	gun.position = gun.position.lerp(p, k)
	gun.rotation = gun.rotation.lerp(r, k)

## What am I looking at, and what does E do with it?
func _scan(delta: float) -> void:
	look_at_info = {}
	if not alive() or world.ui_open() or seat >= 0 or Time.get_ticks_msec() - _seat_ms < 350:
		hold_t = 0.0
		return
	var info: Dictionary = world.look_ray(cam.global_position, aim_dir(), self)
	look_at_info = info
	if not info.has("act"):
		hold_t = 0.0
		return
	var need: float = info.get("hold", 0.0)
	var key := str(info.act) + str(info.get("id", ""))
	if key != hold_on:
		hold_on = key
		hold_t = 0.0
	if need == 0.0:
		if Input.is_action_just_pressed("interact"):
			world.interact(info)
	elif Input.is_action_pressed("interact"):
		hold_t += delta
		if hold_t >= need:
			hold_t = -999.0       # wait for the key to be let go
			world.interact(info)
	else:
		hold_t = 0.0

func _update_ghost() -> void:
	var kind: String = Data.PIECE_ORDER[build_i]
	if ghost_key != kind:
		ghost_key = kind
		ghost.mesh = Piece.make_mesh(kind, 0)
		for c in ghost.get_children():
			c.queue_free()
		if kind in Data.DOORS:
			var l := MeshInstance3D.new()
			l.mesh = Piece.leaf_mesh(0) if kind == "door" else PieceArt.leaf(kind, 0)
			l.position = {"door": Vector3(0.8, 0.02, 0), "gate": Vector3(0.14, 0, 0), "hatch": Vector3(0, 0.08, -1.46)}[kind]
			l.material_override = ghost_mat
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ghost.add_child(l)
	ghost_spec = world.aim_piece(self, kind)
	ghost.visible = alive()
	ghost.global_transform = Piece.place_xform(kind, ghost_spec.x, ghost_spec.l, ghost_spec.z, ghost_spec.r)
	ghost.scale = Vector3.ONE * 1.004
	ghost_spec.why = world.why_not(kind, ghost_spec.x, ghost_spec.l, ghost_spec.z, ghost_spec.r)
	if ghost_spec.why == "" and not can_pay(Data.PIECES[kind].cost):
		ghost_spec.why = "Need " + Data.cost_text(Data.PIECES[kind].cost)
	ghost_mat.albedo_color = Color(0.45, 0.95, 0.55, 0.45) if ghost_spec.why == "" else Color(1.0, 0.35, 0.25, 0.4)

func try_place() -> bool:
	_update_ghost()
	if ghost_spec.why != "":
		world.hud.toast(ghost_spec.why)
		Game.play("click", -8.0)
		return false
	var kind: String = Data.PIECE_ORDER[build_i]
	pay(Data.PIECES[kind].cost)
	world.rpc_id(1, "req_place", kind, ghost_spec.x, ghost_spec.l, ghost_spec.z, ghost_spec.r)
	return true

func _upgrade() -> void:
	var p: Piece = world.pieces.get(look_at_info.get("pid", ""))
	if p == null:
		return
	if p.hp < p.max_hp - 1.0:
		if can_pay(Data.REPAIR_COST):
			pay(Data.REPAIR_COST)
			world.rpc_id(1, "req_upgrade", p.pid, false)
		else:
			world.hud.toast("Repair needs " + Data.cost_text(Data.REPAIR_COST))
	elif p.can_metal():
		var next: Dictionary = Data.GRADES[p.metal + 1]
		if can_pay(next.cost):
			pay(next.cost)
			world.rpc_id(1, "req_upgrade", p.pid, true)
			if p.metal == 1:
				world.progress("concrete")
		else:
			world.hud.toast("Upgrading to %s needs %s" % [next.name, Data.cost_text(next.cost)])
