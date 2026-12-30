class_name Player
extends CharacterBody3D
## Your own player is driven by keyboard and mouse here. Other players are
## copies that follow the positions they send.

const WALK := 4.3
const SPRINT := 6.8
const CROUCH := 2.2
const EYE := 1.62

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
var mags := {"pistol": 12, "shotgun": 0, "zapper": 0}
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

func setup(p_world: Node, id: int, p_name: String, is_mine: bool, colour: int) -> void:
	world = p_world
	peer = id
	pname = p_name
	mine = is_mine
	name = "P%d" % id
	collision_layer = 2
	collision_mask = 1 | 8 | 4 if mine else 0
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
	if mine:
		cam = Camera3D.new()
		cam.fov = 76.0
		cam.near = 0.03
		cam.far = 420.0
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
		gun = WeaponArt.make(id)
		view.add_child(gun)
		for c in gun.get_children():
			if c is GeometryInstance3D:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var h := WeaponArt.hand(Color("d9a583"), Color("c8662e"))
		h.position = Vector3(0, -0.02, 0.02)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(h)
		if id == "shotgun":
			var h2 := WeaponArt.hand(Color("d9a583"), Color("c8662e"), 0.85)
			h2.position = Vector3(-0.015, 0.0, -0.38)
			h2.rotation = Vector3(0.28, -0.42, 0.3)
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
		var s := Game.mouse_sens * 0.01 * (0.6 if Input.is_action_pressed("aim") else 1.0)
		look.x = wrapf(look.x - e.relative.x * s, -PI, PI)
		look.y = clampf(look.y - e.relative.y * s, -1.5, 1.5)
		return
	if downed or not e.is_pressed() or e.is_echo():
		return
	for i in 4:
		if e.is_action("slot%d" % (i + 1)):
			if build_mode:
				toggle_build()
			equip(Data.WEAPONS[i])
	if e.is_action("torch"):
		torch_on = not torch_on
		torch.visible = torch_on
		Game.play("click", -8.0)
	elif e.is_action("build"):
		toggle_build()
	elif e.is_action("reload"):
		if build_mode:
			build_rot = (build_rot + 1) % 4
		else:
			reload()
	elif e.is_action("bandage"):
		use("bandage")
	elif e.is_action("eat"):
		use("stew" if count("stew") > 0 else "food")
	elif e.is_action("drink"):
		use("water")
	elif e.is_action("wheel_up") or e.is_action("wheel_down"):
		var d := -1 if e.is_action("wheel_up") else 1
		if build_mode:
			build_i = posmod(build_i + d, Data.PIECE_ORDER.size())
		else:
			var i := Data.WEAPONS.find(weapon)
			for k in 4:
				i = posmod(i + d, 4)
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
	if u.has("hp") and u.size() == 1 and hp >= 100.0:
		world.hud.toast("You're already healthy")
		return false
	add(id, -1)
	hp = minf(100.0, hp + u.get("hp", 0))
	hunger = minf(100.0, hunger + u.get("hunger", 0))
	thirst = minf(100.0, thirst + u.get("thirst", 0))
	Game.play("eat" if not id == "bandage" else "cloth", -4.0)
	return true

func craft(r: Dictionary) -> bool:
	if r.has("near") and not world.piece_kind_near(global_position, r.near, 4.0):
		world.hud.toast("Stand near a %s" % r.near)
		return false
	if not can_pay(r.cost):
		world.hud.toast("You need " + Data.cost_text(r.cost))
		return false
	if Data.ITEMS[r.out].has("weapon") and count(r.out) > 0:
		world.hud.toast("You already have one")
		return false
	pay(r.cost)
	add(r.out, r.n)
	Game.play("craft", -4.0)
	world.hud.toast("Made %s%s" % [Data.ITEMS[r.out].name, " x%d" % r.n if r.n > 1 else ""])
	world.progress("craft")
	return true

func reload() -> void:
	var w: Dictionary = Data.WEAPON[weapon]
	if w.has("melee") or reload_t > 0.0 or mags[weapon] >= w.mag:
		return
	if count(w.ammo) <= 0:
		world.hud.toast("Out of %s. Press Tab to craft more" % String(Data.ITEMS[w.ammo].name).to_lower())
		return
	reload_t = w.reload
	Game.play("reload", -4.0)

func _finish_reload() -> void:
	var w: Dictionary = Data.WEAPON[weapon]
	var n := mini(w.mag - mags[weapon], count(w.ammo))
	mags[weapon] += n
	add(w.ammo, -n)

func _physics_process(delta: float) -> void:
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
	stamina = clampf(stamina + delta * (-14.0 if sprinting else (9.0 if starving else 18.0)), 0.0, 100.0)
	var sp := CROUCH if crouching else (SPRINT if sprinting else WALK)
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
	move_and_slide()
	if global_position.y < -5.0:
		global_position = world.town.spawn_point
	shown_speed = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and shown_speed > 1.0:
		step_acc += shown_speed * delta
		if step_acc > 2.3:
			step_acc = 0.0
			Game.play("step", -16.0 if crouching else (-7.0 if sprinting else -11.0))
	# weapons
	cooldown -= delta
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
	var normal: bool = world.options.needs == "normal"
	hunger = maxf(0.0, hunger - delta * (100.0 / 720.0 if normal else 100.0 / 1800.0))
	thirst = maxf(0.0, thirst - delta * (100.0 / 540.0 if normal else 100.0 / 1500.0))
	if downed:
		return
	regen_wait -= delta
	if hunger > 25.0 and thirst > 25.0 and regen_wait <= 0.0:
		hp = minf(100.0, hp + delta * 1.2)
	# light: an empty bar only slows you down. normal: it hurts.
	if normal and (hunger <= 0.0 or thirst <= 0.0):
		hp -= delta * 0.8
		if hp <= 0.0:
			world.local_down()

func hurt(dmg: float, from: Vector3) -> void:
	if not alive() or invulnerable > 0.0:
		return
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
	var w: Dictionary = Data.WEAPON[weapon]
	cooldown = 1.0 / w.rate
	if w.has("melee"):
		if stamina < 6.0:
			cooldown = 0.2
			return
		stamina -= 6.0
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
	mags[weapon] -= 1
	kick = minf(1.6, kick + 1.0)
	look.y = minf(1.5, look.y + deg_to_rad(w.kick) * (0.5 if Input.is_action_pressed("aim") else 1.0))
	var spread: float = w.spread * (0.45 if Input.is_action_pressed("aim") else 1.0) * (0.8 if crouching else 1.0) + shown_speed * 0.12
	var from := cam.global_position
	var muzzle: Vector3 = (gun.get_node("Muzzle") as Node3D).global_position
	var hits := {}
	var walls := {}
	var ends := PackedVector3Array()
	for i in w.pellets:
		var hit: Dictionary = world.shoot_ray(from, aim_dir(spread), w.range, self)
		ends.append(hit.pos)
		if hit.has("glass"):
			world.rpc_id(1, "req_glass", hit.glass, hit.glass_pos)
		if hit.has("wid"):
			walls[hit.wid] = [walls.get(hit.wid, [0.0])[0] + w.wall, hit.pos]
		if hit.has("zid"):
			var h: Dictionary = hits.get(hit.zid, {"dmg": 0.0, "head": false, "pos": hit.pos})
			h.dmg += w.dmg * (w.head if hit.head else 1.0)
			h.head = h.head or hit.head
			hits[hit.zid] = h
	world.fx_shot(peer, weapon, muzzle, ends)
	world.rpc("fx_shot", peer, weapon, muzzle, ends)
	for z in hits:
		world.rpc_id(1, "req_hit", z, hits[z].dmg, hits[z].pos, weapon)
		world.hud.hit_marker(hits[z].head)
	for i in walls:
		if walls[i][0] > 0.0:
			world.rpc_id(1, "req_wall", i, walls[i][0], walls[i][1])
	world.rpc_id(1, "req_noise", global_position, w.noise)

func _melee_hit() -> void:
	if not alive() or weapon != "hatchet":
		return
	var w: Dictionary = Data.WEAPON.hatchet
	# a small fan of rays, so you don't have to aim perfectly
	for off in [0.0, 0.16, -0.16, 0.3, -0.3]:
		var d := aim_dir().rotated(Vector3.UP, off)
		var hit: Dictionary = world.shoot_ray(cam.global_position, d, w.range, self)
		if hit.has("zid"):
			world.rpc_id(1, "req_hit", hit.zid, w.dmg * (1.6 if hit.head else 1.0), hit.pos, weapon)
			world.hud.hit_marker(hit.head)
			return
		if hit.has("hid"):
			world.rpc_id(1, "req_harvest", hit.hid, hit.pos)
			return
		if hit.has("glass") and off == 0.0:
			world.rpc_id(1, "req_glass", hit.glass, hit.glass_pos)
			return
		if hit.has("wid") and off == 0.0:
			world.rpc_id(1, "req_wall", hit.wid, w.wall, hit.pos)
			world.rpc_id(1, "req_noise", hit.pos, 14.0)
			return
		if hit.has("solid") and off == 0.0:
			Game.play("thud", -8.0)
			return

func _process(delta: float) -> void:
	if not mine:
		return
	shake_t = maxf(0.0, shake_t - delta)
	kick = lerpf(kick, 0.0, minf(1.0, delta * 12.0))
	swing_t = maxf(0.0, swing_t - delta * 3.2)
	var eye_y := 1.05 if crouching else EYE
	if downed:
		eye_y = 0.45
	bob += delta * shown_speed * 1.9
	var amt := clampf(shown_speed / 6.0, 0.0, 1.0) * float(is_on_floor())
	cam.position.y = lerpf(cam.position.y, eye_y + sin(bob * 2.0) * 0.025 * amt, minf(1.0, delta * 14.0))
	cam.rotation = Vector3(look.y, 0, (0.35 if downed else 0.0) + sin(bob) * 0.004 * amt)
	if shake_t > 0.0:
		cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * shake_t
	var aiming: bool = Input.is_action_pressed("aim") and alive() and not build_mode and not world.ui_open() and weapon != "hatchet"
	cam.fov = lerpf(cam.fov, 52.0 if aiming else (81.0 if sprinting else 76.0), minf(1.0, delta * 10.0))
	_pose_gun(minf(1.0, delta * 12.0), aiming)
	_scan(delta)
	if build_mode:
		_update_ghost()

func _pose_gun(k: float, aiming := false) -> void:
	if not gun:
		return
	var p := Vector3(0.2, -0.2, -0.42)
	var r := Vector3.ZERO
	if weapon == "hatchet":
		p = Vector3(0.28, -0.26, -0.45)
		r = Vector3(-0.35, 0.25, -0.15)
		var s := sin(swing_t * PI)
		p += Vector3(-0.22, 0.02, -0.16) * s
		r += Vector3(-1.0, 0.5, 0.5) * s
	elif weapon == "shotgun":
		p = Vector3(0.17, -0.19, -0.3)
	if aiming:
		p = {"pistol": Vector3(0, -0.098, -0.4), "shotgun": Vector3(0, -0.135, -0.3), "zapper": Vector3(0, -0.2, -0.36)}.get(weapon, p)
	if sprinting:
		r += Vector3(-0.45, 0.5, 0.0)
		p += Vector3(0, -0.04, 0)
	if reload_t > 0.0:
		var w: Dictionary = Data.WEAPON[weapon]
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
	if not alive() or world.ui_open():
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
		ghost.mesh = Piece.make_mesh(kind, false)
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
		if can_pay(Data.METAL_COST):
			pay(Data.METAL_COST)
			world.rpc_id(1, "req_upgrade", p.pid, true)
		else:
			world.hud.toast("Metal upgrade needs " + Data.cost_text(Data.METAL_COST))
