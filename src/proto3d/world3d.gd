extends Node3D
## 3D prototype world: the floating city of 眠城, the Dream Lighthouse, giant waves and all the
## combat rules (hook, lock-on, strike, perfect dodge). Input arrives in `inp` every frame
## (filled by the screen or by a test bot); the HUD reads the public state below.

const Kit = preload("res://src/proto3d/kit3d.gd")
const Player3D = preload("res://src/proto3d/player3d.gd")
const Giant3D = preload("res://src/proto3d/giant3d.gd")

const R := 200.0
const TOWER_POS := Vector3(0, 0, 0)
const STRIKE_R := 5.5
const STRIKE_R_LOCK := 8.5
const AUTO_STRIKE_R := 5.0
const WAVES := [
	[["sheep", 2]],
	[["sheep", 2], ["clock", 2]],
	[["king", 1], ["clock", 2], ["sheep", 1]],
]
const WALLS := [Color(0.62, 0.56, 0.66), Color(0.68, 0.58, 0.5), Color(0.52, 0.58, 0.68), Color(0.7, 0.66, 0.56), Color(0.58, 0.5, 0.62), Color(0.5, 0.6, 0.6)]
const ROOFS := [Color(0.16, 0.34, 0.42), Color(0.44, 0.16, 0.24), Color(0.22, 0.22, 0.36), Color(0.18, 0.44, 0.38), Color(0.5, 0.3, 0.2)]

# --- public state (HUD) ---
var phase := "intro"           # intro | play | won | lost
var wave := 0
var tower_hp := 100.0
const TOWER_MAX := 150.0
var combo := 0
var best_combo := 0
var combo_t := 0.0
var kills := 0
var perfects := 0
var max_speed := 0.0
var play_time := 0.0
var perfect_buff := 0.0
var big_text := ""
var big_sub := ""
var big_col := Color.WHITE
var big_t := 0.0
var red_flash := 0.0
var blue_flash := 0.0
var warn_t := 0.0
var aim_ok := false
var aim_dist := 0.0
var lock_giant = null
var lock_core = null
var hint := ""
var running := true

var inp := {"move": Vector2.ZERO, "gas": false, "hook": false, "dash": false, "slash": false, "lock": false}
var yaw := 0.0
var pitch := -0.15
var look_idle := 9.0

var player
var camera: Camera3D
var giants: Array = []
var shards: Array = []
var beams: Node3D
var lamp_mat: StandardMaterial3D
var font: Font

var _spawn_queue: Array = []
var _spawn_t := 0.0
var _phase_t := 0.0
var _hook_was := false
var _rehook_t := 0.0
var _retarget_t := 0.0
var _cam_pos := Vector3.ZERO
var _shake := 0.0
var _hitstop_until := 0
var _slow_until := 0
var _slow_scale := 1.0
var _tower_warn_cd := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261210
	font = load("res://assets/fonts/Cubic_11.ttf")
	_build_environment()
	_build_island()
	_build_city()
	_build_lighthouse()
	_build_decor()
	player = Player3D.new()
	add_child(player)
	player.global_position = Vector3(0, 0.2, 48)
	yaw = 0.0
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.15
	camera.far = 2200.0
	add_child(camera)
	camera.current = true
	_cam_pos = player.global_position + Vector3(0, 3, 8)
	_banner("第 1 波", "巨夢來襲！守住夢燈塔", Color(1.0, 0.85, 0.4), 2.5)

func _exit_tree() -> void:
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ build

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = Kit.shader_mat(Kit.SKY_SHADER, "sky")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.62)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.12, 0.3)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.1
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.72, 0.76, 1.0)
	moon.light_energy = 0.85
	add_child(moon)
	moon.look_at_from_position(Vector3(-0.45, 0.42, -0.78) * 100.0, Vector3.ZERO, Vector3.UP)
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.75, 0.4)
	warm.light_energy = 2.5
	warm.omni_range = 70.0
	warm.position = Vector3(0, 52, 0)
	add_child(warm)

func _build_island() -> void:
	var ground := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = R
	gm.bottom_radius = R
	gm.height = 2.0
	gm.radial_segments = 64
	gm.rings = 1
	ground.mesh = gm
	var gmat := Kit.shader_mat(Kit.GROUND_SHADER, "ground")
	gmat.set_shader_parameter("island_r", R)
	ground.material_override = gmat
	ground.position = Vector3(0, -1.0, 0)
	add_child(ground)
	var cliff := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R + 1.0
	cm.bottom_radius = R * 0.3
	cm.height = 90.0
	cm.radial_segments = 40
	cm.rings = 3
	cliff.mesh = cm
	cliff.material_override = Kit.flat(Color(0.24, 0.18, 0.26), 0.0, 1.0)
	cliff.position = Vector3(0, -47.0, 0)
	add_child(cliff)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5000, 5000)
	sea.mesh = pm
	sea.material_override = Kit.shader_mat(Kit.CLOUD_SHADER, "clouds")
	sea.position = Vector3(0, -70, 0)
	add_child(sea)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R
	cyl.height = 4.0
	cs.shape = cyl
	cs.position = Vector3(0, -2.0, 0)
	sb.add_child(cs)
	add_child(sb)

func _build_city() -> void:
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roofs := SurfaceTool.new()
	roofs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var props := SurfaceTool.new()
	props.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bulbs := SurfaceTool.new()
	bulbs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var r := _rng
	for gx in range(-7, 7):
		for gz in range(-7, 7):
			var x0 := gx * 30.0 + 4.0
			var z0 := gz * 30.0 + 4.0
			var c := Vector2(x0 + 11.0, z0 + 11.0)
			var d := c.length()
			if d < 50.0 or d > R - 16.0:
				continue
			if r.randf() < 0.16:
				for i in 7:
					var tp := Vector3(x0 + r.randf_range(2, 20), 0, z0 + r.randf_range(2, 20))
					_tree(props, tp, r.randf_range(0.8, 1.4), r)
				continue
			var split_x := 2 if r.randf() < 0.7 else 1
			var split_z := 2 if r.randf() < 0.7 else 1
			var lw := 22.0 / split_x
			var ld := 22.0 / split_z
			for ix in split_x:
				for iz in split_z:
					var mn := Vector3(x0 + ix * lw + 0.8, 0, z0 + iz * ld + 0.8)
					var mx := Vector3(x0 + (ix + 1) * lw - 0.8, 0, z0 + (iz + 1) * ld - 0.8)
					var wall: Color = WALLS[r.randi() % WALLS.size()]
					var roof: Color = ROOFS[r.randi() % ROOFS.size()]
					var mid := d > 70.0 and d < 150.0
					if mid and r.randf() < 0.12:
						var tc := Vector3((mn.x + mx.x) * 0.5, 0, (mn.z + mx.z) * 0.5)
						var tr := minf(mx.x - mn.x, mx.z - mn.z) * 0.45
						var th := r.randf_range(32.0, 46.0)
						Kit.prism(walls, tc, tr, 0.0, th, 8, wall)
						Kit.prism(roofs, tc, tr + 0.6, th, th + 1.0, 8, roof.darkened(0.3), true)
						Kit.cone(roofs, tc + Vector3(0, th + 1.0, 0), tr + 0.8, tr * 2.2, 8, roof)
						var cs := CollisionShape3D.new()
						var cy := CylinderShape3D.new()
						cy.radius = tr
						cy.height = th + tr
						cs.shape = cy
						cs.position = tc + Vector3(0, (th + tr) * 0.5, 0)
						body.add_child(cs)
						continue
					var h := r.randf_range(9.0, 18.0) + (6.0 if mid else 0.0) * r.randf()
					mn.y = 0.0
					mx.y = h
					wall.a = 1.0
					Kit.box(walls, mn, mx, wall, false)
					var rise := 0.0
					if r.randf() < 0.72:
						rise = r.randf_range(3.0, 5.5)
						Kit.gable(roofs, Vector3(mn.x, h, mn.z), Vector3(mx.x, h, mx.z), rise, roof, wall.darkened(0.15))
						if r.randf() < 0.5:
							var cx := r.randf_range(mn.x + 1.5, mx.x - 2.5)
							var cz := r.randf_range(mn.z + 1.5, mx.z - 2.5)
							Kit.box(roofs, Vector3(cx, h, cz), Vector3(cx + 1.0, h + rise + 1.2, cz + 1.0), Color(0.3, 0.24, 0.26))
					else:
						var flat_c := roof.darkened(0.35)
						Kit.box(roofs, Vector3(mn.x - 0.3, h, mn.z - 0.3), Vector3(mx.x + 0.3, h + 0.6, mx.z + 0.3), flat_c)
						var tx := (mn.x + mx.x) * 0.5
						var tz := (mn.z + mx.z) * 0.5
						Kit.prism(roofs, Vector3(tx, 0, tz), 1.2, h + 0.6, h + 3.2, 6, Color(0.36, 0.28, 0.24), true)
						if r.randf() < 0.5:
							Kit.blob(props, Vector3(mn.x + 2.0, h + 1.5, mn.z + 2.0), 1.4, Color(0.2, 0.42, 0.32))
					var cs2 := CollisionShape3D.new()
					var bx := BoxShape3D.new()
					bx.size = Vector3(mx.x - mn.x, h + rise * 0.7, mx.z - mn.z)
					cs2.shape = bx
					cs2.position = Vector3((mn.x + mx.x) * 0.5, (h + rise * 0.7) * 0.5, (mn.z + mx.z) * 0.5)
					body.add_child(cs2)
	# street lamps at intersections
	for gx in range(-6, 7):
		for gz in range(-6, 7):
			var p := Vector3(gx * 30.0 + 3.0, 0, gz * 30.0 + 3.0)
			if p.length() < 44.0 or p.length() > R - 10.0:
				continue
			Kit.prism(props, p, 0.12, 0.0, 5.0, 5, Color(0.12, 0.1, 0.16))
			Kit.blob(bulbs, p + Vector3(0, 5.2, 0), 0.38, Color.WHITE)
	# plaza trees ring
	for i in 16:
		var a := TAU * i / 16.0
		_tree(props, Vector3(cos(a) * 34.0, 0, sin(a) * 34.0), 1.1, r)
	_commit(walls, Kit.shader_mat(Kit.WALL_SHADER, "walls"))
	_commit(roofs, Kit.vcol_mat())
	_commit(props, Kit.vcol_mat())
	lamp_mat = Kit.glow(Color(1.0, 0.78, 0.45), 2.6)
	_commit(bulbs, lamp_mat)

func _tree(st: SurfaceTool, p: Vector3, s: float, r: RandomNumberGenerator) -> void:
	Kit.prism(st, p, 0.25 * s, 0.0, 2.2 * s, 5, Color(0.28, 0.2, 0.18))
	var greens := [Color(0.16, 0.36, 0.3), Color(0.2, 0.42, 0.34), Color(0.26, 0.3, 0.44), Color(0.36, 0.26, 0.42)]
	var g: Color = greens[r.randi() % greens.size()]
	if r.randf() < 0.5:
		Kit.cone(st, p + Vector3(0, 1.6 * s, 0), 1.8 * s, 4.5 * s, 7, g)
		Kit.cone(st, p + Vector3(0, 3.4 * s, 0), 1.3 * s, 3.2 * s, 7, g.lightened(0.08))
	else:
		Kit.blob(st, p + Vector3(0, 3.4 * s, 0), 2.0 * s, g)
		Kit.blob(st, p + Vector3(0.8 * s, 4.4 * s, 0.3 * s), 1.3 * s, g.lightened(0.1))

func _commit(st: SurfaceTool, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)

func _build_lighthouse() -> void:
	var lh := Node3D.new()
	add_child(lh)
	var stone := Kit.flat(Color(0.5, 0.46, 0.56))
	var white := Kit.flat(Color(0.9, 0.88, 0.92))
	var red := Kit.flat(Color(0.62, 0.2, 0.32))
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 7.5
	bm.bottom_radius = 9.0
	bm.height = 6.0
	bm.radial_segments = 16
	base.mesh = bm
	base.material_override = stone
	base.position = Vector3(0, 3, 0)
	lh.add_child(base)
	var y := 6.0
	for i in 6:
		var seg := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.bottom_radius = lerpf(5.6, 4.0, i / 6.0)
		sm.top_radius = lerpf(5.6, 4.0, (i + 1) / 6.0)
		sm.height = 8.0
		sm.radial_segments = 16
		seg.mesh = sm
		seg.material_override = white if i % 2 == 0 else red
		seg.position = Vector3(0, y + 4.0, 0)
		lh.add_child(seg)
		y += 8.0
	var balcony := MeshInstance3D.new()
	var blm := CylinderMesh.new()
	blm.top_radius = 6.0
	blm.bottom_radius = 5.6
	blm.height = 0.8
	blm.radial_segments = 16
	balcony.mesh = blm
	balcony.material_override = stone
	balcony.position = Vector3(0, 54.4, 0)
	lh.add_child(balcony)
	var lamp := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 3.4
	lm.bottom_radius = 3.4
	lm.height = 4.5
	lm.radial_segments = 12
	lamp.mesh = lm
	lamp.material_override = Kit.glow(Color(1.0, 0.82, 0.45), 3.0)
	lamp.position = Vector3(0, 57.2, 0)
	lamp.name = "Lamp"
	lh.add_child(lamp)
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 4.6
	rm.height = 4.5
	rm.radial_segments = 12
	roof.mesh = rm
	roof.material_override = Kit.flat(Color(0.16, 0.2, 0.3))
	roof.position = Vector3(0, 61.7, 0)
	lh.add_child(roof)
	beams = Node3D.new()
	beams.position = Vector3(0, 57.2, 0)
	lh.add_child(beams)
	for side in [-1, 1]:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.2
		cm.bottom_radius = 16.0
		cm.height = 170.0
		cm.radial_segments = 16
		cm.cap_top = false
		cm.cap_bottom = false
		b.mesh = cm
		var bmat := Kit.shader_mat(Kit.BEAM_SHADER, "beam")
		b.material_override = bmat
		b.rotation = Vector3(0, 0, side * (PI / 2.0 - 0.06))
		b.position = Vector3(side * 85.0, -4.0, 0)
		beams.add_child(b)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 6.0
	cyl.height = 64.0
	cs.shape = cyl
	cs.position = Vector3(0, 32, 0)
	sb.add_child(cs)
	add_child(sb)

func _build_decor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _rng
	for i in 9:
		var a := TAU * i / 9.0 + r.randf_range(-0.2, 0.2)
		var dist := r.randf_range(420.0, 700.0)
		var c := Vector3(cos(a) * dist, r.randf_range(-30.0, 70.0), sin(a) * dist)
		var rad := r.randf_range(25.0, 55.0)
		# inverted rock cone
		var segs := 9
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var p0 := c + Vector3(cos(a0) * rad, 0, sin(a0) * rad)
			var p1 := c + Vector3(cos(a1) * rad, 0, sin(a1) * rad)
			var tip := c + Vector3(0, -rad * 1.6, 0)
			Kit.tri(st, p1, p0, tip, Vector3(cos((a0 + a1) * 0.5), -0.4, sin((a0 + a1) * 0.5)).normalized(), Color(0.26, 0.2, 0.3))
			Kit.tri(st, p0, p1, c, Vector3.UP, Color(0.2, 0.36, 0.32))
		for k in 4:
			var hp := c + Vector3(r.randf_range(-rad, rad) * 0.5, 0, r.randf_range(-rad, rad) * 0.5)
			var hw := r.randf_range(4.0, 7.0)
			var hh := r.randf_range(5.0, 12.0)
			Kit.box(st, hp, hp + Vector3(hw, hh, hw), WALLS[k % WALLS.size()])
			Kit.cone(st, hp + Vector3(hw * 0.5, hh, hw * 0.5), hw * 0.8, hw, 6, ROOFS[k % ROOFS.size()])
	_commit(st, Kit.vcol_mat())

# ------------------------------------------------------------------ helpers

func player_alive() -> bool:
	return phase == "play" and player.hp > 0.0

func cam_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

func add_look(dx: float, dy: float) -> void:
	yaw -= dx
	pitch = clampf(pitch - dy, -1.25, 1.2)
	if absf(dx) + absf(dy) > 0.0005:
		look_idle = 0.0

func aim_at(p: Vector3) -> void:
	var pivot: Vector3 = player.global_position + Vector3(0, 1.6, 0)
	var d := (p - pivot).normalized()
	yaw = atan2(-d.x, -d.z)
	pitch = clampf(asin(clampf(d.y, -1.0, 1.0)), -1.25, 1.2)

func alive_giants() -> Array:
	var out := []
	for g in giants:
		if is_instance_valid(g) and not g.is_dead():
			out.append(g)
	return out

func speed() -> float:
	return player.velocity.length()

func _banner(t: String, sub: String, col: Color, dur: float = 1.4) -> void:
	big_text = t
	big_sub = sub
	big_col = col
	big_t = dur

func _hitstop(ms: int) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + ms)

func _slowmo(scale: float, ms: int) -> void:
	_slow_scale = scale
	_slow_until = maxi(_slow_until, Time.get_ticks_msec() + ms)

func shake(a: float) -> void:
	_shake = minf(1.5, _shake + a)

func _sfx(n: String, pitch_var: float = 0.06, vol: float = 0.0) -> void:
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.sfx(n, pitch_var, vol)

# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not running:
		Engine.time_scale = 1.0
		return
	var ts := 1.0
	if now < _hitstop_until:
		ts = 0.04
	elif now < _slow_until:
		ts = _slow_scale
	Engine.time_scale = ts
	var dt := minf(delta, 1.0 / 20.0 * maxf(ts, 0.04))
	step(dt)
	_update_camera(dt, minf(delta / maxf(ts, 0.04), 0.05))

func step(dt: float) -> void:
	_phase_t += dt
	big_t -= dt
	red_flash = maxf(0.0, red_flash - dt * 2.0)
	blue_flash = maxf(0.0, blue_flash - dt * 1.5)
	warn_t = maxf(0.0, warn_t - dt)
	look_idle += dt
	perfect_buff = maxf(0.0, perfect_buff - dt)
	_tower_warn_cd -= dt
	beams.rotation.y += dt * 0.5
	if phase == "intro":
		if _phase_t > 1.2:
			phase = "play"
			_start_wave(0)
	if phase == "play":
		play_time += dt
		combo_t -= dt
		if combo_t <= 0.0 and combo > 0:
			combo = 0
		_spawn_tick(dt)
	_player_tick(dt)
	for g in giants.duplicate():
		if not is_instance_valid(g):
			giants.erase(g)
			continue
		g.tick(dt)
	_shard_tick(dt)
	if phase == "play":
		_check_waves()
		if player.hp <= 0.0 or tower_hp <= 0.0:
			_end(false)
	inp["dash"] = false
	inp["slash"] = false
	inp["lock"] = false

func _player_tick(dt: float) -> void:
	var b := cam_basis()
	var can_act := phase == "play" or phase == "intro"
	# One button: hold = fly. The thread goes to the auto-targeted weak point (or a building
	# toward it when out of reach), reels in automatically, and re-fires after every strike.
	if can_act:
		_auto_target(dt)
	var hook_now: bool = inp["hook"] and can_act
	_rehook_t -= dt
	if hook_now:
		if not player.hooked and _rehook_t <= 0.0:
			_fire_hook(not _hook_was)
			_rehook_t = 0.22
		elif player.hooked and player.anchor_giant == null and lock_core != null and is_instance_valid(lock_giant):
			if player.hand().distance_to(lock_giant.core_pos(lock_core)) < Player3D.HOOK_RANGE * 0.9:
				_fire_hook(false)
	elif _hook_was:
		player.release()
	_hook_was = hook_now
	if inp["lock"] and can_act:
		_cycle_lock()
		_retarget_t = 2.0
	if inp["dash"] and can_act and player.can_dash():
		player.dash(_dodge_dir(b))
		_sfx("whoosh", 0.1)
		_check_perfect()
	player.gas = 100.0
	player.homing = false
	if player.hooked and player.anchor_giant != null and is_instance_valid(player.anchor_giant) and player.anchor_giant == lock_giant and lock_core != null:
		var cpos: Vector3 = lock_giant.core_pos(lock_core)
		player.homing = true
		player.home_pos = cpos
		player.anchor_local = (lock_giant as Node3D).to_local(cpos)
	var step_inp := {"move": inp["move"], "gas": hook_now}
	player.step(dt, step_inp if can_act else {"move": Vector2.ZERO, "gas": false}, b)
	max_speed = maxf(max_speed, speed())
	# wind wall at the island's rim: bends you back toward the city
	var hp2 := Vector2(player.global_position.x, player.global_position.z)
	if hp2.length() > R - 25.0:
		var inward := -Vector3(hp2.x, 0, hp2.y).normalized()
		var k := clampf((hp2.length() - (R - 25.0)) / 25.0, 0.0, 1.5)
		player.velocity += inward * 90.0 * k * dt
		var outv: float = player.velocity.dot(-inward)
		if outv > 0.0 and hp2.length() > R - 8.0:
			player.velocity += inward * outv
	if player.global_position.y < -3.0:
		player.global_position = Vector3(0, 56.0, 9.0)
		player.velocity = Vector3.ZERO
		player.release()
		player.hp -= 15.0
		red_flash = 1.0
		_banner("墜入雲海", "夢光 -15", Color(1, 0.5, 0.5), 1.2)
	_validate_lock()
	# strikes
	if can_act:
		if inp["slash"]:
			_try_strike(false)
		elif player.slash_t <= 0.0 and _core_near(AUTO_STRIKE_R):
			_try_strike(true)
	_update_aim()

func _core_near(r: float) -> bool:
	var pp: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	for g in alive_giants():
		for c in g.active_cores():
			if pp.distance_to(g.core_pos(c)) < r:
				return true
	return false

## Keeps a target without a lock key: the weak point nearest the centre of the view.
func _auto_target(dt: float) -> void:
	_retarget_t -= dt
	var stuck_on_giant: bool = player.hooked and player.anchor_giant != null
	if lock_giant != null and (_retarget_t > 0.0 or stuck_on_giant):
		return
	_retarget_t = 0.6
	var fwd := -cam_basis().z
	var origin: Vector3 = camera.global_position
	var best = null
	var best_s := INF
	var cur_s := INF
	for g in alive_giants():
		for c in g.active_cores():
			var to: Vector3 = g.core_pos(c) - origin
			var ang := acos(clampf(fwd.dot(to.normalized()), -1.0, 1.0))
			var sc := ang * 1.2 + to.length() / 45.0
			if g == lock_giant:
				cur_s = sc
			if sc < best_s:
				best_s = sc
				best = [g, c]
	if best == null:
		return
	if lock_giant == null or best_s < cur_s - 0.5:
		lock_giant = best[0]
		lock_core = best[1]

## Dodge away from the attack aimed at you (or along the stick / camera).
func _dodge_dir(b: Basis) -> Vector3:
	var mv: Vector2 = inp["move"]
	if mv.length() > 0.2:
		var f := -b.z
		f.y = 0
		f = f.normalized()
		var rt := Vector3(-f.z, 0, f.x)
		return (f * mv.y + rt * mv.x).normalized() + Vector3(0, 0.15, 0)
	var pp: Vector3 = player.hand()
	for g in alive_giants():
		if g.state == "windup":
			var away: Vector3 = pp - g.target_point
			if g.attack_kind == "stomp":
				return Vector3(0, 1, 0)
			away.y = maxf(away.y, 0.0)
			if away.length() < 0.5:
				away = b.x
			var side := away.normalized().cross(Vector3.UP).normalized()
			return (away.normalized() + side * 0.6 + Vector3(0, 0.3, 0)).normalized()
	return -b.z

func _update_aim() -> void:
	var t := _hook_target(false)
	aim_ok = t.get("ok", false)
	aim_dist = t.get("dist", 0.0)

## Where the thread would land. Locked → the giant's shoulder next to the weak point.
func _hook_target(assist: bool) -> Dictionary:
	var hand: Vector3 = player.hand()
	if lock_core != null and is_instance_valid(lock_giant):
		var cp: Vector3 = lock_giant.core_pos(lock_core)
		var side := Vector3(hand.x - cp.x, 0, hand.z - cp.z)
		side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
		var gh: float = lock_giant.H
		var pt: Vector3 = cp + side * minf(1.2, gh * 0.04)
		var dd := hand.distance_to(pt)
		if dd < Player3D.HOOK_RANGE:
			return {"ok": true, "point": pt, "giant": lock_giant, "dist": dd}
		if not assist:
			return {"ok": false, "dist": dd}
		# out of reach: swing toward the giant on a building that is in its direction
		var tdir := Vector3(cp.x - hand.x, 0, cp.z - hand.z).normalized()
		for elev: float in [0.35, 0.6, 0.18, 0.9]:
			for off: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
				var dir := (tdir.rotated(Vector3.UP, off) + Vector3.UP * elev).normalized()
				var h := _ray(hand, dir)
				if h.is_empty():
					continue
				var hp: Vector3 = h["position"]
				var hd := hand.distance_to(hp)
				if hd > 14.0 and hp.y > 3.0:
					return {"ok": true, "point": hp, "giant": null, "dist": hd}
		return {"ok": false, "dist": dd}
		# out of range: fall back to the city in front of the camera, to swing closer
	var b := cam_basis()
	var origin := camera.global_position if camera != null else hand
	var fwd := -b.z
	var hit := _ray(origin, fwd)
	if hit.is_empty() and assist:
		for ring: float in [0.06, 0.12, 0.2]:
			for k in 8:
				var a := TAU * k / 8.0
				var dir := (fwd + b.x * cos(a) * ring + b.y * sin(a) * ring).normalized()
				hit = _ray(origin, dir)
				if not hit.is_empty():
					break
			if not hit.is_empty():
				break
	if hit.is_empty():
		return {"ok": false, "dist": 0.0}
	var p: Vector3 = hit["position"]
	var dist := hand.distance_to(p)
	var giant = null
	var col: Object = hit["collider"]
	if col != null and col.has_meta("giant"):
		giant = col.get_meta("giant")
	return {"ok": dist < Player3D.HOOK_RANGE and dist > 2.5 and p.y > 1.0, "point": p, "giant": giant, "dist": dist}

func _ray(origin: Vector3, dir: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * (Player3D.HOOK_RANGE + 12.0), 1 | 2)
	return space.intersect_ray(q)

func _fire_hook(loud: bool = true) -> void:
	var t := _hook_target(true)
	if not t.get("ok", false):
		if loud:
			_sfx("error", 0.0, -10.0)
		return
	player.attach(t["point"], t.get("giant"))
	_sfx("whoosh", 0.15, -6.0)
	if t.get("giant") != null and lock_giant == null:
		_lock_on(t["giant"])

func _lock_on(g) -> void:
	lock_giant = g
	var cs: Array = g.active_cores()
	lock_core = cs[0] if not cs.is_empty() else null

func _cycle_lock() -> void:
	var best = null
	var best_s := INF
	var fwd := -cam_basis().z
	var origin: Vector3 = camera.global_position
	for g in alive_giants():
		if g == lock_giant and alive_giants().size() > 1:
			continue
		for c in g.active_cores():
			var to: Vector3 = g.core_pos(c) - origin
			var ang := acos(clampf(fwd.dot(to.normalized()), -1.0, 1.0))
			var s := ang * 2.0 + to.length() / 90.0
			if s < best_s:
				best_s = s
				best = [g, c]
	if best == null:
		lock_giant = null
		lock_core = null
		return
	lock_giant = best[0]
	lock_core = best[1]
	_sfx("click", 0.0, -4.0)

func _validate_lock() -> void:
	if lock_giant == null:
		return
	if not is_instance_valid(lock_giant) or lock_giant.is_dead():
		lock_giant = null
		lock_core = null
		return
	if lock_core == null or not lock_core["alive"]:
		var cs: Array = lock_giant.active_cores()
		lock_core = cs[0] if not cs.is_empty() else null

func _try_strike(auto: bool) -> void:
	player.slash_t = 0.28
	player.slash_side = -player.slash_side
	var best = null
	var best_d := INF
	var pp: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	var spd := speed()
	for g in alive_giants():
		for c in g.active_cores():
			var d := pp.distance_to(g.core_pos(c))
			var reach := STRIKE_R
			if g == lock_giant and spd > 10.0:
				reach = STRIKE_R_LOCK
			if d < reach and d < best_d:
				best_d = d
				best = [g, c]
	if best == null:
		if not auto:
			_sfx("slash", 0.2, -10.0)
		return
	_strike(best[0], best[1], spd)

func _strike(g, c: Dictionary, spd: float) -> void:
	var cp: Vector3 = g.core_pos(c)
	var crit := spd >= 30.0 or perfect_buff > 0.0
	var dmg := int(35.0 + spd * 5.5)
	if crit:
		dmg = int(dmg * 1.7)
	var res: String = g.hit_core(c, dmg)
	perfect_buff = 0.0
	combo += 1
	combo_t = 6.0
	best_combo = maxi(best_combo, combo)
	player.gas = minf(100.0, player.gas + 6.0)
	_popup(cp + Vector3(0, 1.2, 0), str(dmg), Color(1.0, 0.35, 0.3) if crit else Color(1.0, 0.92, 0.6), 1.25 if crit else 1.0)
	_sparks(cp, Color(1.0, 0.8, 0.35), 46 if crit else 28)
	_slash_flash(cp, player.velocity)
	_hitstop(110 if crit else 70)
	shake(0.55 if crit else 0.35)
	_sfx("crit" if crit else "slash", 0.08)
	# carry through
	if player.hooked and player.anchor_giant == g:
		player.release()
	var through: Vector3 = player.velocity.normalized() if player.velocity.length() > 1.0 else -cam_basis().z
	player.velocity = through * maxf(spd * 0.8, 14.0) + Vector3(0, 6.0, 0)
	match res:
		"core":
			_banner("夢核破碎！", "再攻擊下一個夢核", Color(1.0, 0.85, 0.4), 1.0)
			_sfx("shatter")
		"kill":
			kills += 1
			player.gas = minf(100.0, player.gas + 15.0)
			_slowmo(0.22, 650)
			_banner("淨化！" if not g.is_boss() else "永夜之王 淨化！", ("%d 連斬" % combo) if combo > 1 else "", Color(0.6, 0.95, 1.0), 1.3)
			_sfx("topple", 0.05)
			_drop_shards(cp, 7 if g.is_boss() else 5)
			shake(0.8)
		_:
			if crit:
				_banner("暴擊！", "", Color(1.0, 0.45, 0.4), 0.6)

func _check_perfect() -> void:
	var pp: Vector3 = player.hand()
	for g in alive_giants():
		if g.state != "windup" or g.st_t > 0.65:
			continue
		var inside := false
		if g.attack_kind == "stomp":
			inside = Vector2(pp.x - g.target_point.x, pp.z - g.target_point.z).length() < g.danger_r * 1.2 and pp.y < 7.0
		else:
			inside = pp.distance_to(g.target_point) < g.danger_r * 1.6
		if inside:
			perfects += 1
			perfect_buff = 4.0
			player.gas = 100.0
			player.invuln = maxf(player.invuln, 0.8)
			g.stun(2.2)
			_slowmo(0.18, 900)
			blue_flash = 1.0
			_banner("完美閃避！", "下一擊必定暴擊", Color(0.5, 0.9, 1.0), 1.3)
			_sfx("buff", 0.0)
			return

func on_giant_strike(g, point: Vector3, radius: float, dmg: int, kind: String) -> void:
	if not player_alive():
		return
	var pp: Vector3 = player.hand()
	var hit := false
	if kind == "stomp":
		hit = Vector2(pp.x - point.x, pp.z - point.z).length() < radius and pp.y < 5.5
		shake(0.6)
		_sparks(point + Vector3(0, 0.5, 0), Color(0.6, 0.5, 1.0), 40)
	else:
		hit = pp.distance_to(point) < radius - 0.6
	if not hit:
		return
	if player.invuln > 0.0:
		return
	player.hp -= dmg
	var away: Vector3 = (player.global_position - g.chest())
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	player.velocity = away * 20.0 + Vector3(0, 8.0, 0)
	player.release()
	_rehook_t = 0.6
	player.invuln = 1.4
	combo = 0
	red_flash = 1.0
	shake(1.0)
	_hitstop(90)
	_sfx("hit_player", 0.05)
	_banner("被擊中！", "夢光 -%d" % dmg, Color(1.0, 0.45, 0.45), 0.9)

func on_tower_hit(_g, dmg: int) -> void:
	tower_hp = maxf(0.0, tower_hp - dmg * 100.0 / TOWER_MAX)
	if _tower_warn_cd <= 0.0:
		_tower_warn_cd = 6.0
		warn_t = 2.0
	lamp_mat.albedo_color = Color(1.0, 0.3, 0.3) * 3.0
	var tw := create_tween()
	tw.tween_property(lamp_mat, "albedo_color", Color(1.0, 0.78, 0.45) * 2.6, 0.6)

# ------------------------------------------------------------------ waves

func _start_wave(i: int) -> void:
	wave = i
	_spawn_queue.clear()
	for grp in WAVES[i]:
		for n in int(grp[1]):
			_spawn_queue.append(String(grp[0]))
	_spawn_t = 0.3
	if i > 0:
		_banner("第 %d 波" % (i + 1), "永夜之王現身！" if i == WAVES.size() - 1 else "更多巨夢逼近", Color(1.0, 0.85, 0.4), 2.2)

func _spawn_tick(dt: float) -> void:
	if _spawn_queue.is_empty():
		return
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	_spawn_t = 1.8
	var k: String = _spawn_queue.pop_front()
	var g := Giant3D.new()
	add_child(g)
	g.setup(self, k)
	var f := -cam_basis().z
	var base_a := atan2(f.z, f.x)
	var a := base_a + _rng.randf_range(-1.0, 1.0)
	var rr := R - 45.0
	g.global_position = Vector3(cos(a) * rr, 0, sin(a) * rr)
	g.rotation.y = atan2(g.global_position.x, g.global_position.z)
	giants.append(g)
	if k == "king":
		_sfx("glitch")

func _check_waves() -> void:
	if not _spawn_queue.is_empty() or not alive_giants().is_empty():
		return
	if wave >= WAVES.size() - 1:
		_end(true)
	else:
		_start_wave(wave + 1)

func _end(won: bool) -> void:
	phase = "won" if won else "lost"
	_slowmo(0.3, 1200)
	player.release()
	_sfx("victory" if won else "defeat", 0.0)
	if won:
		_banner("天亮了！", "眠城守住了", Color(1.0, 0.9, 0.5), 3.0)
	else:
		_banner("夢燈塔熄滅了" if tower_hp <= 0.0 else "星羽倒下了", "", Color(1.0, 0.5, 0.5), 3.0)

# ------------------------------------------------------------------ fx

func _popup(p: Vector3, text: String, col: Color, k: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 48
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0.08, 0.04, 0.12)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.no_depth_test = true
	l.pixel_size = 0.0022 * k
	l.render_priority = 10
	l.outline_render_priority = 9
	add_child(l)
	l.global_position = p
	var tw := l.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(l, "global_position", p + Vector3(0, 2.0, 0), 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.35)
	tw.tween_callback(l.queue_free)

func _sparks(p: Vector3, col: Color, n: int) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.amount = n
	ps.lifetime = 0.8
	ps.local_coords = false
	ps.direction = Vector3.UP
	ps.spread = 180.0
	ps.initial_velocity_min = 8.0
	ps.initial_velocity_max = 22.0
	ps.gravity = Vector3(0, -18, 0)
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.5)
	ps.mesh = bm
	ps.particle_flag_align_y = true
	ps.material_override = Kit.glow(col, 3.0)
	add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(1.6, true, false, true).timeout.connect(ps.queue_free)

func _slash_flash(p: Vector3, vel: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 2.7
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 1.0, 1.0, 0.9) * Color(2.5, 2.5, 2.5, 1.0)
	mi.material_override = m
	add_child(mi)
	mi.global_position = p
	var d := vel.normalized() if vel.length() > 1.0 else Vector3.FORWARD
	if absf(d.dot(Vector3.UP)) < 0.98:
		mi.look_at(p + d, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	mi.rotate_object_local(Vector3.FORWARD, randf_range(-0.8, 0.8))
	mi.scale = Vector3(0.3, 0.3, 0.05)
	var tw := mi.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(mi, "scale", Vector3(1.3, 1.3, 0.05), 0.18)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(mi.queue_free)

func _drop_shards(p: Vector3, n: int) -> void:
	for i in n:
		var life := i == 0
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		sm.radial_segments = 4
		sm.rings = 2
		mi.mesh = sm
		mi.material_override = Kit.glow(Color(1.0, 0.5, 0.75) if life else Color(0.55, 0.95, 1.0), 3.0)
		add_child(mi)
		mi.global_position = p
		var v := Vector3(randf_range(-1, 1), randf_range(0.4, 1.2), randf_range(-1, 1)).normalized() * randf_range(8.0, 14.0)
		shards.append({"node": mi, "vel": v, "t": 0.0, "life": life})

func _shard_tick(dt: float) -> void:
	var pp: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	for s in shards.duplicate():
		var n: MeshInstance3D = s["node"]
		s["t"] = float(s["t"]) + dt
		var v: Vector3 = s["vel"]
		var to := pp - n.global_position
		if float(s["t"]) > 0.45:
			v = v.lerp(to.normalized() * maxf(30.0, speed() + 15.0), 1.0 - exp(-5.0 * dt))
		else:
			v.y -= 10.0 * dt
			v *= 1.0 - 2.0 * dt
		s["vel"] = v
		n.global_position += v * dt
		n.rotate_y(dt * 6.0)
		if to.length() < 1.6 or float(s["t"]) > 6.0:
			if to.length() < 1.6:
				if s["life"]:
					player.hp = minf(100.0, player.hp + 6.0)
				player.gas = minf(100.0, player.gas + 7.0)
				_sfx("coin", 0.15, -8.0)
			n.queue_free()
			shards.erase(s)

# ------------------------------------------------------------------ camera

func _update_camera(_dt: float, real_dt: float) -> void:
	if camera == null:
		return
	if lock_core != null and is_instance_valid(lock_giant) and look_idle > 0.35 and phase == "play":
		var pivot0: Vector3 = player.global_position + Vector3(0, 1.6, 0)
		var d: Vector3 = (lock_giant.core_pos(lock_core) - pivot0)
		if d.length() > 3.0:
			d = d.normalized()
			var ty := atan2(-d.x, -d.z)
			var tp := clampf(asin(clampf(d.y, -1.0, 1.0)) - 0.12, -1.0, 1.0)
			var k := 1.0 - exp(-4.0 * real_dt)
			yaw = lerp_angle(yaw, ty, k)
			pitch = lerpf(pitch, tp, k)
	var b := cam_basis()
	var spd := speed()
	var pivot: Vector3 = player.global_position + Vector3(0, 1.7, 0)
	var dist := lerpf(6.0, 9.5, clampf(spd / 45.0, 0.0, 1.0))
	var want := pivot + b.z * dist + Vector3(0, 0.9, 0)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pivot, want, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		want = (hit["position"] as Vector3) + (pivot - want).normalized() * 0.5
	_cam_pos = _cam_pos.lerp(want, 1.0 - exp(-18.0 * real_dt))
	if _cam_pos.distance_to(want) > 12.0:
		_cam_pos = want
	_shake = maxf(0.0, _shake - real_dt * 2.2)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 0.6
	camera.global_transform = Transform3D(b, _cam_pos + sh)
	var fov_t := 72.0 + clampf((spd - 12.0) * 0.55, 0.0, 22.0)
	camera.fov = lerpf(camera.fov, fov_t, 1.0 - exp(-5.0 * real_dt))
