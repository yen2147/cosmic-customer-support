extends Node3D
## 3D prototype world: the floating city of 眠城, the Dream Lighthouse, giant waves and all the
## combat rules (hook, lock-on, strike, perfect dodge). Input arrives in `inp` every frame
## (filled by the screen or by a test bot); the HUD reads the public state below.

const Kit = preload("res://src/proto3d/kit3d.gd")
const Perks = preload("res://src/proto3d/perks3d.gd")
const Player3D = preload("res://src/proto3d/player3d.gd")
const Giant3D = preload("res://src/proto3d/giant3d.gd")
const Demo3D = preload("res://src/proto3d/demo3d.gd")
const Story = preload("res://src/story/story_data.gd")

const R := 200.0
const TOWER_POS := Vector3(0, 0, 0)
const PERFECT_R := 5.0         # release inside this (from behind) = perfect slash
const ANKLE_R := 5.5           # release this close to an ankle = giant kneels
const FOCUS_MS := 3200         # longest bullet time, real milliseconds
const GOOD_R := 11.0           # release inside this = normal hit
const BUMP_R := 1.6            # still holding this close = you bump off
const FOCUS_R := 18.0          # bullet time while diving at a weak point from behind
const FOCUS_SCALE := 0.18
const CRASH_V := 40.0
const RANK_S := 50000
const RANK_A := 35000
const BEST_PATH := "user://dream3d.cfg"
const WAVES := [
	[["sheep", 2]],
	[["sheep", 2], ["clock", 2]],
	[["sheep", 3], ["clock", 2]],
	[["clock", 4], ["sheep", 2]],
	[["king", 1], ["sheep", 2], ["clock", 2]],
]
const WALLS := [Color(0.62, 0.56, 0.66), Color(0.68, 0.58, 0.5), Color(0.52, 0.58, 0.68), Color(0.7, 0.66, 0.56), Color(0.58, 0.5, 0.62), Color(0.5, 0.6, 0.6)]
const ROOFS := [Color(0.16, 0.34, 0.42), Color(0.44, 0.16, 0.24), Color(0.22, 0.22, 0.36), Color(0.18, 0.44, 0.38), Color(0.5, 0.3, 0.2)]

# --- public state (HUD) ---
var phase := "intro"           # intro | play | won | lost
var wave := 0
var tower_hp := 100.0
const TOWER_MAX := 220.0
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
var low_quality := false
# story mode: chapter index (-1 = free mode), its stage setup, and the playable hero
var chapter := -1
var stage := {}
var waves: Array = WAVES
var hero := "xingyu"
var hero_s: Dictionary = Story.HEROES["xingyu"]
var radio_q: Array = []        # [speaker_id, text] waiting to be heard
var radio_line: Array = []     # the one showing now
var radio_t := 0.0
var moon_light: DirectionalLight3D

## Live quality switch (the screen's quality tiers call this).
func set_quality(shadows: bool, glow: bool) -> void:
	low_quality = not glow
	if moon_light != null:
		moon_light.shadow_enabled = shadows
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:
		we.environment.glow_enabled = glow
var score := 0
var rank := ""
var best_score := 0
var new_best := false
var perfect_strikes := 0
var near_misses := 0
var escapes := 0
var toast := ""
var toast_col := Color.WHITE
var toast_t := 0.0
var near_t := 0.0
var white_flash := 0.0
var strike_zone := ""          # "", "good", "perfect", "front"
var focus := 0.0
var fov_punch := 0.0
var grab_giant = null
var grab_t := 0.0
var mash := 0
var mash_need := 8
var dmg_log := {}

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
var _bump_cd := 0.0
var _near_cd := 0.0
var _focus_s := 0.0
var focus_on := false
var focuses := 0
var ankle_cuts := 0
var _focus_until := 0
var _focus_min := 0.0
var _focus_cd := 0.0
var magnet_deg := 4.5
var aim_core := false
var lock_cam := false
var demo = null
var danger_on := 0.0          # >0 while an attack is about to land on you (HUD cue)
var danger_dir := Vector3.ZERO
var _roll := 0.0
var _fov_base := 72.0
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
	if chapter >= 0:
		stage = Story.CHAPTERS[chapter]
		waves = stage["waves"]
	if not Story.HEROES.has(hero):
		hero = "xingyu"
	hero_s = Story.HEROES[hero]
	player = Player3D.new()
	player.look = {"id": hero, "cape": hero_s["cape"], "scarf": hero_s["scarf"], "jacket": hero_s["jacket"], "hair": Story.CAST[hero]["hair"], "skin": Story.CAST[hero]["skin"]}
	add_child(player)
	player.global_position = Vector3(0, 0.2, 48)
	_apply_upgrades()
	yaw = 0.0
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.15
	camera.far = 2200.0
	add_child(camera)
	camera.current = true
	_cam_pos = player.global_position + Vector3(0, 3, 8)
	if chapter >= 0:
		_banner(String(stage["title"]), String(stage["sub"]), Color(1.0, 0.85, 0.4), 2.8)
	else:
		_banner("第 1 波", "巨夢來襲！守住夢燈塔", Color(1.0, 0.85, 0.4), 2.5)
	if DisplayServer.get_name() != "headless":
		_prewarm()

## Web builds have no shader cache: the first time any material or effect is drawn its shader
## compiles on the spot (100–700 ms freezes). Draw one of everything in front of the camera
## behind a loading screen first.
var warm_frames := 0
var _warm: Node3D

func _prewarm() -> void:
	# Spread over many frames: compiling everything in one frame can stall a phone GPU for
	# seconds, and iOS then kills the WebGL context ("context lost").
	_warm = Node3D.new()
	add_child(_warm)
	_fx_assets()
	_warm_steps = [
		_warm_giant.bind("sheep", 0), _warm_giant.bind("clock", 1), _warm_giant.bind("king", 2),
		_warm_fx.bind(0), _warm_fx.bind(1), _warm_fx.bind(2), _warm_fx.bind(3),
	]
	warm_frames = _warm_steps.size() * WARM_GAP + 8

const WARM_GAP := 4
var _warm_steps: Array = []
var _warm_i := 0

func _warm_tick() -> void:
	_warm_i += 1
	var k := _warm_i / WARM_GAP
	if _warm_i % WARM_GAP == 1 and k < _warm_steps.size():
		(_warm_steps[k] as Callable).call()

func _warm_giant(kind_id: String, i: int) -> void:
	var g := Giant3D.new()
	_warm.add_child(g)
	g.setup(self, kind_id)
	g.global_position = Vector3((i - 1) * 16.0, 0, 18.0 - i * 10.0)
	g.zone_back.visible = true
	g.zone_front.visible = true
	g.zone_back.transparency = 0.3
	g.zone_front.transparency = 0.3
	g.beam.visible = true
	g.beam.transparency = 0.4
	g.beam.global_position = g.global_position + Vector3(0, 10, 0)
	var sm := SphereMesh.new()
	sm.radius = 3.0
	sm.height = 6.0
	g.danger.mesh = sm
	g.danger.global_position = g.global_position + Vector3(0, 6, 4)
	g.danger.visible = true
	g.mat.set_shader_parameter("flash", 0.5)
	if i == 0:
		_wound(g.torso, Vector3(0, g.H * 0.2, g.H * 0.1), Vector3.RIGHT, 2.0)

func _warm_fx(step_i: int) -> void:
	var fx := Vector3(0, 4, 32)
	match step_i:
		0:
			_blood(fx, Vector3.UP, 8, 6.0, _warm)
			_steam(fx, 6, 1.0, 1.0, _warm)
		1:
			_dust_ring(fx, 3.0, 8)
			_sparks(fx, Color(1.0, 0.8, 0.6), 6)
			_slash_flash(fx, Vector3.FORWARD * 5.0)
		2:
			_drop_shards(fx, 2)
			_ankle_gore(fx + Vector3(4, 0, 0))
			_steam(fx, 6, 1.0, 0.4, _warm, Color(0.9, 0.08, 0.1, 0.45))
		3:
			player.rope.visible = true
			player.jets.emitting = true

## Stop a particle emitter after `life` seconds; the tween dies with the node if it is freed first.
func _stop_later(ps: Node, life: float) -> void:
	var tw := ps.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(life)
	tw.tween_callback(ps.set.bind("emitting", false))

func _end_prewarm() -> void:
	if _warm != null:
		_warm.queue_free()
		_warm = null
	for s0 in shards:
		(s0["node"] as Node3D).queue_free()
	shards.clear()
	player.rope.visible = false
	player.jets.emitting = false
	_shake = 0.0
	_phase_t = 0.0

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0

# ------------------------------------------------------------------ build

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = Kit.shader_mat(Kit.SKY_SHADER, "sky")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.36, 0.5)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.12, 0.3)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.glow_enabled = not low_quality
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.95
	env.fog_density = 0.0055
	env.fog_aerial_perspective = 0.3
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon_light = moon
	moon.light_color = Color(0.85, 0.88, 1.0)
	moon.light_energy = 1.15
	moon.shadow_enabled = not low_quality
	moon.directional_shadow_max_distance = 160.0
	# two cascades: crisp shadows near the player, still covering the city further out
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_split_1 = 0.22
	moon.directional_shadow_blend_splits = true
	moon.shadow_blur = 1.5
	add_child(moon)
	moon.look_at_from_position(Vector3(-0.45, 0.42, -0.78) * 100.0, Vector3.ZERO, Vector3.UP)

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

## Five wide radial avenues the giants walk down, so they never stand inside a building.
const AVENUE_HALF := 17.0
const AVENUE_A0 := -2.7148  # one avenue passes the demo giant's spot (-55, 0, -25)

static func avenue_angles() -> Array:
	var out := []
	for k in 5:
		out.append(wrapf(AVENUE_A0 + TAU * k / 5.0, -PI, PI))
	return out

## Distance from a ground point to the nearest avenue centre line (rays from the plaza out).
static func avenue_dist(p: Vector2) -> float:
	var best := 1e9
	for a in avenue_angles():
		var d := Vector2(cos(a), sin(a))
		var t := p.dot(d)
		var dist := p.length() if t < 0.0 else absf(p.x * d.y - p.y * d.x)
		best = minf(best, dist)
	return best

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
			# wider streets (12 m) and more open squares, so there is room to fly
			var x0 := gx * 30.0 + 6.0
			var z0 := gz * 30.0 + 6.0
			var c := Vector2(x0 + 9.0, z0 + 9.0)
			var d := c.length()
			if d < 50.0 or d > R - 16.0:
				continue
			if avenue_dist(c) < AVENUE_HALF + 12.8:
				continue
			var roll := r.randf()
			if roll < 0.24:
				continue
			if roll < 0.38:
				for i in 5:
					var tp := Vector3(x0 + r.randf_range(2, 16), 0, z0 + r.randf_range(2, 16))
					_tree(props, tp, r.randf_range(0.9, 1.5), r)
				continue
			var split_x := 2 if r.randf() < 0.3 else 1
			var split_z := 2 if r.randf() < 0.3 else 1
			var lw := 18.0 / split_x
			var ld := 18.0 / split_z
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
					var h := r.randf_range(10.0, 20.0) + (8.0 if mid else 0.0) * r.randf()
					mn.y = 0.0
					mx.y = h
					wall.a = 1.0
					Kit.box(walls, mn, mx, wall, false)
					_facade_detail(roofs, mn, mx, h, wall, r)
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
			if p.length() < 44.0 or p.length() > R - 10.0 or avenue_dist(Vector2(p.x, p.z)) < AVENUE_HALF:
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

## Stone plinth, floor bands, cornice and a few balconies: reads as a real building.
func _facade_detail(st: SurfaceTool, mn: Vector3, mx: Vector3, h: float, wall: Color, r: RandomNumberGenerator) -> void:
	var trim := wall.darkened(0.3)
	trim.a = 1.0
	var stone := Color(0.3, 0.27, 0.32)
	Kit.box(st, Vector3(mn.x - 0.25, 0, mn.z - 0.25), Vector3(mx.x + 0.25, 1.4, mx.z + 0.25), stone)
	Kit.box(st, Vector3(mn.x - 0.45, h - 0.9, mn.z - 0.45), Vector3(mx.x + 0.45, h - 0.15, mx.z + 0.45), trim)
	var floors := int(h / 4.2)
	for f in range(1, floors):
		var y := f * 4.2
		Kit.box(st, Vector3(mn.x - 0.12, y - 0.12, mn.z - 0.12), Vector3(mx.x + 0.12, y + 0.12, mx.z + 0.12), trim.lightened(0.05))
	if floors >= 2 and r.randf() < 0.6:
		var y2 := 4.2 * r.randi_range(1, floors - 1)
		var w := minf(mx.x - mn.x, 6.0)
		var cx := (mn.x + mx.x) * 0.5
		var rail := Color(0.18, 0.14, 0.2)
		Kit.box(st, Vector3(cx - w * 0.5, y2, mx.z), Vector3(cx + w * 0.5, y2 + 0.25, mx.z + 1.2), stone)
		Kit.box(st, Vector3(cx - w * 0.5, y2 + 0.25, mx.z + 1.05), Vector3(cx + w * 0.5, y2 + 1.1, mx.z + 1.2), rail)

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

func core_dist() -> float:
	if lock_core == null or not is_instance_valid(lock_giant):
		return 999.0
	return (player.global_position + Vector3(0, 0.9, 0)).distance_to(lock_giant.core_pos(lock_core))

func _banner(t: String, sub: String, col: Color, dur: float = 1.4) -> void:
	big_text = t
	big_sub = sub
	big_col = col
	big_t = dur

func _toast(t: String, col: Color) -> void:
	toast = t
	toast_col = col
	toast_t = 1.2

func _hitstop(ms: int) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + ms)

func _slowmo(scale: float, ms: int) -> void:
	_slow_scale = scale
	_slow_until = maxi(_slow_until, Time.get_ticks_msec() + ms)

func shake(a: float) -> void:
	_shake = minf(1.5, _shake + a)

func _sfx(n: String, pitch_var: float = 0.06, vol: float = 0.0) -> void:
	if warm_frames > 0:
		return
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.sfx(n, pitch_var, vol)

func _add_score(pts: int) -> void:
	score += int(pts * (1.0 + combo * 0.1))

# ------------------------------------------------------------------ loop

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not running:
		Engine.time_scale = 1.0
		AudioServer.playback_speed_scale = 1.0
		return
	var ts := 1.0
	if now < _hitstop_until:
		ts = 0.04
	elif now < _slow_until:
		ts = _slow_scale
	if warm_frames > 0:
		warm_frames -= 1
		_warm_tick()
		_update_camera(0.016)
		if warm_frames == 0:
			_end_prewarm()
		return
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.04), 0.05)
	_focus_s = move_toward(_focus_s, 1.0 if focus_on and phase == "play" else 0.0, real_dt * (5.0 if focus_on else 3.0))
	focus = _focus_s
	AudioServer.playback_speed_scale = lerpf(1.0, 0.5, _focus_s)
	if _focus_s > 0.02:
		ts = minf(ts, lerpf(1.0, FOCUS_SCALE, _focus_s))
	Engine.time_scale = ts
	var dt := minf(delta, 1.0 / 20.0 * maxf(ts, 0.04))
	step(dt)
	_update_camera(minf(delta / maxf(ts, 0.04), 0.05))

func step(dt: float) -> void:
	_phase_t += dt
	big_t -= dt
	toast_t -= dt
	near_t -= dt
	red_flash = maxf(0.0, red_flash - dt * 2.0)
	blue_flash = maxf(0.0, blue_flash - dt * 1.5)
	white_flash = maxf(0.0, white_flash - dt * 3.0)
	warn_t = maxf(0.0, warn_t - dt)
	look_idle += dt
	perfect_buff = maxf(0.0, perfect_buff - dt)
	_tower_warn_cd -= dt
	beams.rotation.y += dt * 0.5
	if phase == "intro":
		if _phase_t > 1.2:
			phase = "play"
			_start_wave(0)
	if demo != null:
		demo.tick(dt)
		if demo.finished:
			end_demo()
			return
	if phase == "play":
		play_time += dt
		combo_t -= dt
		if combo_t <= 0.0 and combo > 0:
			combo = 0
		if demo == null:
			_spawn_tick(dt)
	_player_tick(dt)
	for g in giants.duplicate():
		if not is_instance_valid(g):
			giants.erase(g)
			continue
		g.tick(dt)
		_exposed_cue(g)
	_shard_tick(dt)
	_splat_tick(dt / maxf(Engine.time_scale, 0.04))
	_popup_tick(dt / maxf(Engine.time_scale, 0.04))
	_radio_tick(dt / maxf(Engine.time_scale, 0.04))
	if phase == "play" and demo == null:
		_check_waves()
		if player.hp <= 0.0 or tower_hp <= 0.0:
			_end(false)
	inp["dash"] = false
	inp["slash"] = false
	inp["lock"] = false

func _player_tick(dt: float) -> void:
	var b := cam_basis()
	var can_act := phase == "play" or phase == "intro"
	if can_act:
		_auto_target(dt)
	var hook_now: bool = inp["hook"] and can_act
	var pressed := hook_now and not _hook_was
	var released := _hook_was and not hook_now
	_hook_was = hook_now
	strike_zone = ""
	if grab_giant != null:
		_end_focus("")
		_grab_tick(dt, pressed or bool(inp["dash"]))
		player.step(dt, {}, b)
		_update_aim()
		return
	_rehook_t -= dt
	_bump_cd -= dt
	_near_cd -= dt
	_focus_cd -= dt
	# HOLD = shoot the thread where you aim and reel in. RELEASE = slash.
	if released and can_act:
		_release_slash()
	if hook_now:
		if not player.hooked and _rehook_t <= 0.0:
			_fire_hook(pressed)
			_rehook_t = 0.15
	elif player.hooked:
		player.release()
	if inp["lock"] and can_act:
		set_lock(not lock_cam)
	if inp["dash"] and can_act and player.can_dash():
		player.dash(_dodge_dir(b))
		_sfx("whoosh", 0.1)

		_check_perfect()
		danger_on = 0.0
	_danger_tick(dt)
	player.homing = false
	var cd := core_dist()
	if cd < 900.0:
		var behind: bool = lock_giant.is_behind(player.global_position)
		if cd < GOOD_R:
			if lock_giant.guarding():
				strike_zone = "guard"
			elif not behind:
				strike_zone = "front"
			elif cd <= perfect_r():
				strike_zone = "perfect"
			else:
				strike_zone = "good"
		_focus_tick(cd, behind, hook_now)
	else:
		_end_focus("")
	_avoid_walls(dt)
	player.step(dt, {"move": inp["move"], "gas": hook_now and player.gas > 0.5} if can_act else {"move": Vector2.ZERO, "gas": false}, b)
	max_speed = maxf(max_speed, speed())
	if can_act:
		if player.last_impact > CRASH_V and player.invuln <= 0.0:
			_crash()
		if hook_now and cd < BUMP_R and _bump_cd <= 0.0:
			_end_focus("")
			_bump()
		_near_miss()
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
		_log_dmg("fall", 15.0)
		red_flash = 1.0
		_banner("墜入雲海", "夢光 -15", Color(1, 0.5, 0.5), 1.2)
	_validate_lock()
	_update_aim()

## An attack is about to land on you: slow time right down, flash red, ring an alarm.
## Pressing dodge any time during this slow-down is a perfect dodge.
func _danger_tick(dt: float) -> void:
	danger_on = maxf(0.0, danger_on - dt * 6.0)
	if grab_giant != null or player.invuln > 0.0:
		return
	var pp: Vector3 = player.hand()
	for g in alive_giants():
		if g.state != "windup" or g.st_t > 0.5 or g.st_t < 0.03:
			continue
		var inside := false
		if g.attack_kind in ["stomp", "leap"]:
			inside = Vector2(pp.x - g.target_point.x, pp.z - g.target_point.z).length() < g.danger_r * 1.1 and pp.y < 6.0
		else:
			inside = pp.distance_to(g.target_point) < g.danger_r + 1.0
		if not inside:
			continue
		danger_on = 1.0
		danger_dir = g.target_point
		if not g.warned:
			g.warned = true
			_end_focus("")
			_slowmo(0.3, int(g.st_t / 0.3 * 1000.0) + 150)
			_sfx("error", 0.0, 2.0)
			_sfx("glitch", 0.0, -2.0)
			shake(0.25)
			if demo != null:
				demo.on_event("warn")
		return

## Bullet time: diving at an open weak point from behind slows the world right down.
func _focus_tick(cd: float, behind: bool, hook_now: bool) -> void:
	var cp: Vector3 = lock_giant.core_pos(lock_core)
	var to_c: Vector3 = cp - (player.global_position + Vector3(0, 0.9, 0))
	var approach: float = player.velocity.dot(to_c.normalized())
	if not focus_on:
		if _focus_cd <= 0.0 and hook_now and behind and not lock_giant.guarding() and cd < FOCUS_R and cd > perfect_r() * 0.7 and approach > 14.0:
			focus_on = true
			_focus_until = Time.get_ticks_msec() + int(FOCUS_MS * (1.0 + 0.4 * perk("focus")) * float(hero_s["focus"]))
			_focus_min = cd
			focuses += 1
			if demo != null:
				demo.on_event("focus")
			_sfx("buff", 0.0, -6.0)
		return
	_focus_min = minf(_focus_min, cd)
	if lock_giant.guarding():
		_end_focus("被護住了！")
	elif cd > _focus_min + 1.5:
		_end_focus("錯過了！")
	elif Time.get_ticks_msec() > _focus_until:
		_end_focus("")

func _end_focus(msg: String) -> void:
	if not focus_on:
		return
	focus_on = false
	_focus_cd = 1.2
	if msg != "":
		_toast(msg, Color(1.0, 0.6, 0.5))

func _ray_len(origin: Vector3, dir: Vector3, ln: float, mask: int) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * ln, mask)
	return space.intersect_ray(q)


func _release_slash() -> void:
	player.slash_t = 0.28
	player.slash_side = -player.slash_side
	var pp: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	var best = null
	var best_d := INF
	for g in alive_giants():
		for c in g.active_cores():
			var d := pp.distance_to(g.core_pos(c))
			if d < best_d:
				best_d = d
				best = [g, c]
	var was_focus := focus_on
	_end_focus("")
	# ankles: cut one at speed and the giant drops to its knees
	if best == null or best_d > perfect_r():
		for g2 in alive_giants():
			for side: int in [-1, 1]:
				var ap: Vector3 = g2.ankle_pos(side)
				if pp.distance_to(ap) < ANKLE_R + 1.5 * perk("ankle") and speed() > 14.0 and g2.state != "kneel":
					_cut_ankle(g2, ap)
					return
	if best == null or best_d > GOOD_R:
		if best_d < GOOD_R + 8.0 and demo == null:
			_toast("太遠了！靠近金圈再放開", Color(0.8, 0.8, 0.9))
			_sfx("slash", 0.2, -10.0)
		return
	var g = best[0]
	var c: Dictionary = best[1]
	if g.guarding():
		_blocked(g, c, "牠護住後頸了！等手放下再斬")
		return
	if not g.is_behind(pp):
		_blocked(g, c, "被擋下！要從背後斬（或先砍腳踝）")
		return
	if g.is_boss() and g.spikes_up():
		_blocked(g, c, "背上長刺！等刺收起來，或先砍腳踝")
		if player.invuln <= 0.0:
			player.hp -= 8.0
			_log_dmg("spikes", 8.0)
			red_flash = 0.6
		return
	var _unused := was_focus
	_strike(g, c, speed(), best_d <= perfect_r() or perfect_buff > 0.0)

## "You got behind it": a sound + big green word the moment the nape opens up to you.
func _exposed_cue(g) -> void:
	var was: bool = g.get_meta("was_exposed", false)
	g.set_meta("was_exposed", g.exposed)
	if g.exposed and not was and g.state != "kneel" and phase == "play" and demo == null:
		var t := Time.get_ticks_msec()
		if t - int(g.get_meta("cue_ms", -99999)) > 2500:
			g.set_meta("cue_ms", t)
			behind_cue = 1.0
			_sfx("buff", 0.05, -2.0)
			_toast("繞到背後了！後頸破綻！", Color(0.45, 1.0, 0.55))

func _dust_ring(gp: Vector3, r: float, n: int) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.amount = _q(n)
	ps.lifetime = 1.4
	ps.local_coords = false
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ps.emission_ring_axis = Vector3.UP
	ps.emission_ring_radius = r
	ps.emission_ring_inner_radius = r * 0.4
	ps.emission_ring_height = 0.5
	ps.direction = Vector3(0, 0.25, 0)
	ps.spread = 85.0
	ps.initial_velocity_min = 6.0
	ps.initial_velocity_max = 14.0
	ps.gravity = Vector3(0, -2.0, 0)
	ps.damping_min = 3.0
	ps.damping_max = 5.0
	ps.scale_amount_min = 2.0
	ps.scale_amount_max = 4.0
	ps.mesh = _puff_mesh
	ps.material_override = _steam_mat
	var gr := Gradient.new()
	gr.set_color(0, Color(0.75, 0.68, 0.62, 0.55))
	gr.set_color(1, Color(0.5, 0.45, 0.45, 0.0))
	ps.color_ramp = gr
	add_child(ps)
	ps.global_position = gp + Vector3(0, 0.5, 0)
	ps.emitting = true
	ps.finished.connect(ps.queue_free)

func _cut_ankle(g, ap: Vector3) -> void:
	g.kneel_max = 3.4 + 1.2 * perk("ankle")
	if not g.cut_ankle():
		return
	ankle_cuts += 1
	if demo != null:
		demo.on_event("ankle")
	combo += 1
	combo_t = 6.0
	_add_score(150)
	_sparks(ap, Color(1.0, 0.8, 0.6), 24)
	_ankle_gore(ap)
	_slash_flash(ap, player.velocity)
	_hitstop(110)
	_slowmo(0.3, 400)
	shake(0.7)
	_sfx("crit", 0.1)
	_sfx("topple", 0.1, -6.0)
	_banner("斬斷腳踝！", "牠跪下了——後頸露出來了！", Color(0.6, 0.9, 1.0), 1.6)
	# the knees slam down: dust, a heavy thud, and the camera swings to the open nape
	_fx_assets()
	_dust_ring(g.global_position, g.H * 0.35, 36)
	_sfx("topple", 0.15, -2.0)
	nape_cam_t = 1.0
	nape_cam_g = g
	player.velocity += Vector3(0, 10.0, 0)
	_rehook_t = 0.2

func _strike(g, c: Dictionary, spd: float, perfect: bool) -> void:
	var cp: Vector3 = g.core_pos(c)
	var dmg_f := float(int(c["max"]) + 40) if perfect else 22.0 + spd * 1.1
	if g.is_boss():
		# the boss takes several clean cuts per weak point
		dmg_f = (85.0 + spd * 0.6) if perfect else (20.0 + spd * 0.5)
	dmg_f *= 1.0 + 0.25 * perk("blade") + (0.4 * perk("combo") if combo >= 5 else 0.0)
	dmg_f *= float(hero_s["dmg"])
	var dmg := int(dmg_f)
	if perfect and perk("shock") > 0:
		for g2 in alive_giants():
			if g2 != g and g2.global_position.distance_to(g.global_position) < 25.0 + g2.H * 0.5:
				g2.stun(1.5)
	var res: String = g.hit_core(c, dmg)
	perfect_buff = 0.0
	combo += 1
	combo_t = 6.0
	best_combo = maxi(best_combo, combo)
	_add_score((300 + int(spd * 4.0)) if perfect else 100)
	player.gas = minf(100.0, player.gas + (15.0 if perfect else 5.0))
	if demo != null and perfect:
		demo.on_event("strike")
	if perfect:
		perfect_strikes += 1
		_popup(cp + Vector3(0, 1.4, 0), "完美 %d" % dmg, Color(1.0, 0.35, 0.3), 1.35)
		_sparks(cp, Color(1.0, 0.8, 0.35), 56)
	else:
		_popup(cp + Vector3(0, 1.2, 0), str(dmg), Color(1.0, 0.92, 0.6), 1.0)
		_sparks(cp, Color(1.0, 0.8, 0.35), 24)
	_slash_flash(cp, player.velocity)
	_gore_hit(g, c, perfect)
	_hitstop(190 if perfect else 90)
	shake(0.7 if perfect else 0.35)
	fov_punch = maxf(fov_punch, 10.0 if perfect else 5.0)
	_sfx("crit" if perfect else "slash", 0.08)
	player.release()
	_rehook_t = 0.3
	var through: Vector3 = player.velocity.normalized() if player.velocity.length() > 1.0 else -cam_basis().z
	player.velocity = through * maxf(spd * 0.85, 18.0) + Vector3(0, 7.0, 0)
	match res:
		"arm":
			_add_crystals(3)
			_banner("斷臂！", "這隻手不能再攻擊了 · 夢晶 +3", Color(1.0, 0.85, 0.4), 1.4)
			_sfx("shatter")
			_drop_shards(cp, 4)
		"core":
			_banner("夢核破碎！", "下一個夢核露出來了", Color(1.0, 0.85, 0.4), 1.0)
			_sfx("shatter")
		"kill":
			_kill_cam(g, cp)
		_:
			if perfect:
				_banner("完美斬擊！", "", Color(1.0, 0.5, 0.4), 0.7)
			else:
				_toast("命中！金圈裡放開＝完美斬擊", Color(1.0, 0.92, 0.6))

func _kill_cam(g, cp: Vector3) -> void:
	kills += 1
	if perk("vamp") > 0:
		player.hp = minf(player.hp_max, player.hp + 12.0 * perk("vamp"))
	if demo != null:
		demo.on_event("kill")
	_add_score(1500 if g.is_boss() else 500)
	if g.is_boss():
		_add_crystals(5)
	player.gas = minf(100.0, player.gas + 20.0)
	_slowmo(0.12, 950)
	white_flash = 0.5
	fov_punch = 14.0
	shake(1.0)
	_banner("永夜之王 淨化！" if g.is_boss() else "淨化！", ("%d 連斬" % combo) if combo > 1 else "", Color(0.6, 0.95, 1.0), 1.4)
	_sfx("topple", 0.05)
	_sfx("shatter", 0.1)
	_gore_kill(g, cp)
	_drop_shards(cp, 7 if g.is_boss() else 5)

func _blocked(g, c: Dictionary, msg: String) -> void:
	var cp: Vector3 = g.core_pos(c)
	_sparks(cp, Color(0.55, 0.75, 1.0), 20)
	_sfx("block", 0.05)
	_toast(msg, Color(1.0, 0.55, 0.5))
	var away: Vector3 = player.global_position - g.chest()
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	player.release()
	player.velocity = away * 16.0 + Vector3(0, 6.0, 0)
	_rehook_t = 0.4
	shake(0.3)

func _bump() -> void:
	_bump_cd = 0.8
	player.release()
	var v: Vector3 = player.velocity
	player.velocity = (-v.normalized() if v.length() > 1.0 else Vector3.BACK) * 12.0 + Vector3(0, 8.0, 0)
	_rehook_t = 0.45
	_sfx("block", 0.1, -4.0)
	_toast("撞上了！要在金圈裡放開才會斬", Color(1.0, 0.7, 0.4))
	shake(0.3)

func _log_dmg(k: String, v: float) -> void:
	dmg_log[k] = float(dmg_log.get(k, 0.0)) + v

func _crash() -> void:
	_log_dmg("crash", 8.0)
	player.hp -= 8.0
	player.release()
	player.velocity = -player.velocity * 0.25 + Vector3(0, 4.0, 0)
	player.invuln = 1.0
	_rehook_t = 0.5
	combo = 0
	red_flash = 0.7
	shake(0.8)
	_hitstop(70)
	_sfx("hit_player", 0.1)
	_toast("撞牆！夢光 -8", Color(1.0, 0.45, 0.45))

## Bends the flight path away from a wall coming up fast (you still crash if you force it).
func _avoid_walls(dt: float) -> void:
	var spd := speed()
	if spd < 18.0 or player.is_on_floor():
		return
	var v: Vector3 = player.velocity / spd
	var o: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	var h := _ray_len(o, v, spd * 0.35, 1)
	if h.is_empty():
		return
	var n: Vector3 = h["normal"]
	var closeness := 1.0 - o.distance_to(h["position"]) / (spd * 0.35)
	var into: float = -player.velocity.dot(n)
	if into > 0.0:
		player.velocity += n * into * clampf(closeness * 10.0 * dt, 0.0, 0.9)
		player.velocity += Vector3.UP * spd * closeness * 1.5 * dt

func _near_miss() -> void:
	if _near_cd > 0.0 or speed() < 30.0 or player.is_on_floor():
		return
	var v: Vector3 = player.velocity.normalized()
	var right := v.cross(Vector3.UP)
	if right.length() < 0.1:
		return
	right = right.normalized()
	var o: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	for d: Vector3 in [right, -right, Vector3.DOWN]:
		if not _ray_len(o, d, 3.2, 1).is_empty():
			_near_cd = 1.0
			near_misses += 1
			player.gas = minf(100.0, player.gas + 6.0)
			if perk("near") > 0:
				player.hp = minf(player.hp_max, player.hp + 6.0 * perk("near"))
			combo_t = maxf(combo_t, 3.0)
			_add_score(50)
			near_t = 0.9
			_sfx("whoosh", 0.05, -2.0)
			return

func _core_near(r: float) -> bool:
	var pp: Vector3 = player.global_position + Vector3(0, 0.9, 0)
	for g in alive_giants():
		for c in g.active_cores():
			if pp.distance_to(g.core_pos(c)) < r:
				return true
	return false

## The weak point the HUD tracks: the nearest one (no camera pull, no auto-aim).
func _auto_target(dt: float) -> void:
	_retarget_t -= dt
	if lock_cam and lock_giant != null and is_instance_valid(lock_giant) and not lock_giant.is_dead():
		return
	if lock_giant != null and _retarget_t > 0.0:
		return
	_retarget_t = 0.4
	var pp: Vector3 = player.global_position
	var best = null
	var best_d := INF
	var cur_d := INF
	for g in alive_giants():
		for c in g.active_cores():
			var d: float = pp.distance_to(g.core_pos(c))
			if g == lock_giant and c == lock_core:
				cur_d = d
			if d < best_d:
				best_d = d
				best = [g, c]
	if best == null:
		return
	if lock_giant == null or best_d < cur_d - 6.0:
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
			if g.attack_kind in ["stomp", "leap"]:
				return Vector3(0, 1, 0)
			var away: Vector3 = pp - g.target_point
			away.y = maxf(away.y, 0.0)
			if away.length() < 0.5:
				away = b.x
			var side := away.normalized().cross(Vector3.UP).normalized()
			return (away.normalized() + side * 0.6 + Vector3(0, 0.3, 0)).normalized()
	return -b.z

func _update_aim() -> void:
	var t := _hook_target(false)
	aim_ok = t.get("ok", false)
	aim_core = t.get("core", false)
	aim_dist = t.get("dist", 0.0)

## Where the thread lands: exactly where the crosshair points. Only a weak point very close to
## the crosshair (and visible from the side or back) pulls the thread onto itself.
func _hook_target(assist: bool) -> Dictionary:
	var hand: Vector3 = player.hand()
	var b := cam_basis()
	var origin := camera.global_position if camera != null else hand
	var fwd := -b.z
	var mc := _magnet_core(origin, fwd, hand)
	if not mc.is_empty():
		return mc
	var hit := _ray(origin, fwd)
	if hit.is_empty() and assist:
		for ring: float in [0.05, 0.1]:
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
	return {"ok": dist < Player3D.HOOK_RANGE and dist > 2.5 and p.y > 0.5, "point": p, "giant": giant, "dist": dist, "core": false}

func _magnet_core(origin: Vector3, fwd: Vector3, hand: Vector3) -> Dictionary:
	if demo != null and demo.stage != "nape":
		return {}
	for g in alive_giants():
		var lim := cos(deg_to_rad(magnet_deg * (1.0 + 0.5 * perk("magnet")) * (2.0 if lock_cam and g == lock_giant else 1.0)))
		for c in g.active_cores():
			var cp: Vector3 = g.core_pos(c)
			var to: Vector3 = cp - origin
			if fwd.dot(to.normalized()) < lim:
				continue
			var d := hand.distance_to(cp)
			if d > Player3D.HOOK_RANGE or d < 3.0:
				continue
			var to_p: Vector3 = hand - (g as Node3D).global_position
			to_p.y = 0
			if g.state != "kneel" and to_p.length() > 0.5 and g.global_basis.z.dot(to_p.normalized()) < -0.45:
				continue
			var h := _ray_len(hand, (cp - hand) / d, d, 1)
			if not h.is_empty() and hand.distance_to(h["position"]) < d - 3.0:
				continue
			return {"ok": true, "point": cp, "giant": g, "dist": d, "core": true, "node": c["node"]}
	return {}

func _ray(origin: Vector3, dir: Vector3) -> Dictionary:
	return _ray_len(origin, dir, Player3D.HOOK_RANGE + 12.0, 1 | 2)

func _fire_hook(loud: bool = true) -> void:
	var t := _hook_target(true)
	if not t.get("ok", false):
		if loud:
			_sfx("error", 0.0, -10.0)
		return
	player.attach(t["point"], t.get("giant"), t.get("node"))
	if demo != null:
		demo.on_event("hook")
	_sfx("whoosh", 0.15, -6.0)

## Lock-on: the camera follows the chosen giant (you still have to get around behind it).
func set_lock(on: bool) -> void:
	lock_cam = on
	if on:
		_cycle_lock()
		_sfx("click", 0.0, -4.0)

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

func _check_perfect() -> void:
	var pp: Vector3 = player.hand()
	for g in alive_giants():
		if g.state != "windup" or g.st_t > 0.5:
			continue
		var inside := false
		if g.attack_kind in ["stomp", "leap"]:
			inside = Vector2(pp.x - g.target_point.x, pp.z - g.target_point.z).length() < g.danger_r * 1.2 and pp.y < 7.0
		else:
			inside = pp.distance_to(g.target_point) < g.danger_r * 1.5
		if inside:
			perfects += 1
			perfect_buff = 4.0
			if demo != null:
				demo.on_event("perfect_dodge")
			player.gas = 100.0
			player.invuln = maxf(player.invuln, 0.8)
			g.stun(2.2)
			_slowmo(0.18, 900)
			blue_flash = 1.0
			_add_score(250)
			_banner("完美閃避！", "下一擊必定完美斬擊", Color(0.5, 0.9, 1.0), 1.3)
			_sfx("buff", 0.0)
			return

func on_giant_strike(g, point: Vector3, radius: float, dmg: int, kind: String) -> void:
	if not player_alive() or grab_giant != null:
		return
	var pp: Vector3 = player.hand()
	var hit := false
	if kind == "stomp" or kind == "leap":
		hit = Vector2(pp.x - point.x, pp.z - point.z).length() < radius and pp.y < 5.5
		shake(0.6)
		_sparks(point + Vector3(0, 0.5, 0), Color(0.6, 0.5, 1.0), 40)
	elif kind == "grab":
		hit = pp.distance_to(point) < radius
	else:
		hit = pp.distance_to(point) < radius - 0.6
	if not hit:
		if pp.distance_to(point) < radius + 3.0 and kind != "stomp" and kind != "leap":
			_toast("好險！", Color(0.9, 0.9, 1.0))
		return
	if player.invuln > 0.0:
		return
	if kind == "grab":
		_start_grab(g)
		return
	player.hp -= dmg
	_log_dmg(kind, dmg)
	_end_focus("")
	var away: Vector3 = (player.global_position - g.chest())
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	player.velocity = away * 22.0 + Vector3(0, 8.0, 0)
	player.release()
	_rehook_t = 0.6
	player.invuln = 1.2
	combo = 0
	red_flash = 1.0
	shake(1.0)
	_hitstop(90)
	_sfx("hit_player", 0.05)
	_banner("被擊中！", "夢光 -%d" % dmg, Color(1.0, 0.45, 0.45), 0.9)

func _start_grab(g) -> void:
	grab_giant = g
	g.state = "hold"
	grab_t = 1.8
	mash = 0
	mash_need = 10 if g.is_boss() else 8
	player.grabbed = true
	player.release()
	combo = 0
	red_flash = 0.6
	shake(0.8)
	_hitstop(100)
	_sfx("hit_player", 0.05)
	_banner("被抓住了！", "快連打「飛」掙脫！", Color(1.0, 0.6, 0.3), 1.6)

func _grab_tick(dt: float, tap: bool) -> void:
	if not is_instance_valid(grab_giant) or grab_giant.is_dead():
		grab_giant = null
		player.grabbed = false
		return
	player.global_position = grab_giant.hand_pos() - Vector3(0, 0.9, 0)
	grab_t -= dt
	if tap:
		mash += 1
		shake(0.2)
		_sfx("click", 0.2, -2.0)
	if mash >= mash_need:
		_end_grab(true)
	elif grab_t <= 0.0:
		_end_grab(false)

func _end_grab(escaped: bool) -> void:
	var g = grab_giant
	grab_giant = null
	player.grabbed = false
	var away: Vector3 = player.global_position - g.chest()
	away.y = 0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	if escaped:
		g.stun(1.8)
		player.velocity = away * 26.0 + Vector3(0, 14.0, 0)
		player.invuln = 1.0
		_slowmo(0.25, 500)
		blue_flash = 1.0
		escapes += 1
		_add_score(200)
		_banner("掙脫！", "反擊的機會！", Color(0.5, 0.9, 1.0), 1.1)
		_sfx("buff")
	else:
		g.state = "recover"
		g.st_t = 0.8
		player.hp -= 35.0
		_log_dmg("grab", 35.0)
		player.velocity = away * 22.0 + Vector3(0, 10.0, 0)
		player.invuln = 1.5
		red_flash = 1.0
		shake(1.2)
		_hitstop(120)
		_sfx("hit_player")
		_banner("被捏住了！", "夢光 -35", Color(1.0, 0.45, 0.45), 1.1)
	_rehook_t = 0.4

## The boss lands from a leap: dust, a heavy shake, and a stomp-style hit on the ring.
func on_boss_land(g) -> void:
	var d: float = player.global_position.distance_to(g.global_position)
	shake(clampf(1.4 - d / 120.0, 0.2, 1.2))
	_fx_assets()
	_dust_ring(g.global_position, 10.0, 40)
	_sfx("topple", 0.05, -1.0)

func on_tower_hit(_g, dmg: int) -> void:
	tower_hp = maxf(0.0, tower_hp - dmg * 100.0 / TOWER_MAX * (1.0 - 0.3 * perk("tower")) * float(stage.get("tower_k", 1.0)))
	if _tower_warn_cd <= 0.0:
		_tower_warn_cd = 6.0
		warn_t = 2.0
	lamp_mat.albedo_color = Color(1.0, 0.3, 0.3) * 3.0
	var tw := create_tween()
	tw.tween_property(lamp_mat, "albedo_color", Color(1.0, 0.78, 0.45) * 2.6, 0.6)

func on_giant_fall(g) -> void:
	var gp: Vector3 = g.global_position
	var d: float = player.global_position.distance_to(gp)
	shake(clampf(1.1 - d / 140.0, 0.0, 0.9))
	_sfx("topple", 0.1, -4.0)
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.amount = 40
	ps.lifetime = 1.6
	ps.local_coords = false
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ps.emission_ring_axis = Vector3.UP
	ps.emission_ring_radius = g.H * 0.4
	ps.emission_ring_inner_radius = g.H * 0.2
	ps.emission_ring_height = 0.5
	ps.direction = Vector3(0, 0.3, 0)
	ps.spread = 80.0
	ps.initial_velocity_min = 6.0
	ps.initial_velocity_max = 14.0
	ps.gravity = Vector3(0, -2, 0)
	ps.scale_amount_min = 2.0
	ps.scale_amount_max = 4.0
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.radial_segments = 6
	sm.rings = 3
	ps.mesh = sm
	ps.material_override = Kit.glow_shared(Color(0.45, 0.4, 0.6), 1.0)
	add_child(ps)
	ps.global_position = Vector3(gp.x, 0.5, gp.z)
	ps.emitting = true
	get_tree().create_timer(2.5, true, false, true).timeout.connect(ps.queue_free)

## Nightmare "ink" bursting from a purified weak point.
func _ink_burst(p: Vector3, h: float) -> void:
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 0.9
	ps.amount = 60 if not low_quality else 30
	ps.lifetime = 1.4
	ps.local_coords = false
	ps.direction = Vector3.UP
	ps.spread = 180.0
	ps.initial_velocity_min = 6.0
	ps.initial_velocity_max = 18.0 + h * 0.3
	ps.gravity = Vector3(0, -9, 0)
	ps.scale_amount_min = 0.8
	ps.scale_amount_max = 2.2
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	ps.mesh = sm
	ps.material_override = Kit.glow(Color(0.55, 0.25, 0.9), 1.6)
	add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(2.0, true, false, true).timeout.connect(ps.queue_free)

# ------------------------------------------------------------------ demo

## The game plays one giant by itself with captions, then hands over.
func start_demo() -> void:
	demo = Demo3D.new(self)
	phase = "play"
	big_t = 0.0
	lock_cam = false
	var g := Giant3D.new()
	add_child(g)
	g.setup(self, "sheep")
	g.global_position = Vector3(-55, 0, -25)
	g.rotation.y = atan2(g.global_position.x, g.global_position.z)
	g.attack_cd = 99.0
	giants.append(g)
	demo.giant = g

func end_demo() -> void:
	demo = null
	for g in giants:
		if is_instance_valid(g):
			g.queue_free()
	giants.clear()
	_spawn_queue.clear()
	lock_giant = null
	lock_core = null
	player.release()
	player.grabbed = false
	grab_giant = null
	player.global_position = Vector3(0, 0.2, 48)
	player.velocity = Vector3.ZERO
	player.hp = player.hp_max
	player.gas = 100.0
	yaw = 0.0
	pitch = 0.0
	tower_hp = 100.0
	score = 0
	combo = 0
	best_combo = 0
	kills = 0
	perfects = 0
	perfect_strikes = 0
	near_misses = 0
	escapes = 0
	ankle_cuts = 0
	focuses = 0
	max_speed = 0.0
	play_time = 0.0
	focus_on = false
	_slow_until = 0
	_hitstop_until = 0
	danger_on = 0.0
	phase = "intro"
	_phase_t = 0.0
	var cfg := ConfigFile.new()
	cfg.load(BEST_PATH)
	cfg.set_value("dream3d", "demo_seen", true)
	cfg.save(BEST_PATH)
	_banner("第 1 波", "換你了！巨夢來襲", Color(1.0, 0.85, 0.4), 2.5)

static func demo_seen() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(BEST_PATH)
	return bool(cfg.get_value("dream3d", "demo_seen", false))

# ------------------------------------------------------------------ waves

func _start_wave(i: int) -> void:
	wave = i
	_spawn_queue.clear()
	var boss := false
	for grp in waves[i]:
		boss = boss or String(grp[0]) == "king"
		for n in int(grp[1]):
			_spawn_queue.append(String(grp[0]))
	_spawn_t = 0.3
	if chapter >= 0:
		for ln in stage["radio"].get(i, []):
			radio_q.append(ln)
	if i > 0 or boss:
		_banner("第 %d 波" % (i + 1), "永夜之王現身！" if boss else "巨夢變得更兇猛了", Color(1.0, 0.85, 0.4), 2.2)
		if boss:
			var au = get_node_or_null("/root/Audio")
			if au != null:
				au.music("boss")

func _spawn_tick(dt: float) -> void:
	if _spawn_queue.is_empty():
		return
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	_spawn_t = 1.8 if wave < 2 else 1.1
	var k: String = _spawn_queue.pop_front()
	var g := Giant3D.new()
	add_child(g)
	g.setup(self, k)
	g.windup_k = maxf(0.62, 1.0 - 0.06 * wave - float(stage.get("fast", 0.0)))
	g.can_guard = wave >= 2
	var f := -cam_basis().z
	var base_a := atan2(f.z, f.x)
	# come down an avenue roughly in front of the player, rotating so they spread out
	var cands := []
	for av in avenue_angles():
		if absf(angle_difference(base_a, av)) < 1.5:
			cands.append(av)
	if cands.is_empty():
		cands = avenue_angles()
	_avenue_i += 1
	var a: float = cands[_avenue_i % cands.size()]
	var rr := R - 45.0
	g.global_position = Vector3(cos(a) * rr, 0, sin(a) * rr)
	g.rotation.y = atan2(g.global_position.x, g.global_position.z)
	giants.append(g)
	if k == "king":
		_sfx("glitch")

func _check_waves() -> void:
	if not _spawn_queue.is_empty() or not alive_giants().is_empty():
		return
	if wave >= waves.size() - 1:
		_end(true)
		return
	_add_crystals(1)
	draft = Perks.roll(perks, 3 + up_level("card"), _rng)
	if draft.is_empty() or auto_draft:
		if not draft.is_empty():
			pick_perk(draft[_rng.randi() % draft.size()])
		else:
			_start_wave(wave + 1)
		return
	phase = "draft"
	_sfx("buff", 0.0)

# ------------------------------------------------------------------ sigils (roguelite)

var perks := {}            # id -> level
var boss_moves := {}       # attack kind -> count (tests)
var draft: Array = []      # sigil ids on offer between waves
var auto_draft := true     # bots/tests pick at random; the real screen turns this off

func perk(id: String) -> int:
	return int(perks.get(id, 0))

func perfect_r() -> float:
	return PERFECT_R + 1.5 * perk("perfect")

func pick_perk(id: String) -> void:
	perks[id] = perk(id) + 1
	var L := perk(id)
	match id:
		"gas":
			player.gas_cost_k = (1.0 - 0.2 * L) * float(hero_s["gas"])
			player.gas_regen_k = (1.0 + 0.4 * L) * (1.0 + 0.1 * up_level("gas"))
		"swift":
			player.speed_k = (1.0 + 0.08 * L) * float(hero_s["speed"])
		"dash":
			player.dash_cd_k = 1.0 - 0.3 * L
		"tough":
			player.hp_max = 100.0 + 25.0 * L + 10.0 * up_level("hp") + float(hero_s["hp"])
			player.hp = player.hp_max
	draft = []
	phase = "play"
	_start_wave(wave + 1)
	_banner("獲得夢紋：%s" % Perks.LIST[id]["name"], String(Perks.LIST[id]["desc"]), Perks.LIST[id]["col"], 1.8)

# ------------------------------------------------------------------ dream crystals (permanent)

const UPGRADES := {
	"hp": {"name": "夢光上限 +10", "max": 5, "cost": [3, 5, 8, 12, 16]},
	"gas": {"name": "星塵回復 +10%", "max": 5, "cost": [3, 5, 8, 12, 16]},
	"card": {"name": "選夢紋時多一張卡", "max": 1, "cost": [15]},
}
var crystals_run := 0

static func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(BEST_PATH)
	return cfg

static func crystals() -> int:
	return int(_cfg().get_value("dream3d", "crystals", 0))

static func up_level(id: String) -> int:
	return int(_cfg().get_value("dream3d", "up_" + id, 0))

static func up_cost(id: String) -> int:
	var L := up_level(id)
	var costs: Array = UPGRADES[id]["cost"]
	return -1 if L >= int(UPGRADES[id]["max"]) else int(costs[L])

static func buy_upgrade(id: String) -> bool:
	var c := up_cost(id)
	var cfg := _cfg()
	var have := int(cfg.get_value("dream3d", "crystals", 0))
	if c < 0 or have < c:
		return false
	cfg.set_value("dream3d", "crystals", have - c)
	cfg.set_value("dream3d", "up_" + id, up_level(id) + 1)
	cfg.save(BEST_PATH)
	return true

func _add_crystals(n: int) -> void:
	if demo != null:
		return
	crystals_run += n
	var cfg := _cfg()
	cfg.set_value("dream3d", "crystals", int(cfg.get_value("dream3d", "crystals", 0)) + n)
	cfg.save(BEST_PATH)

func _apply_upgrades() -> void:
	player.hp_max = 100.0 + 10.0 * up_level("hp") + float(hero_s["hp"])
	player.speed_k = float(hero_s["speed"])
	player.gas_cost_k = float(hero_s["gas"])
	player.hp = player.hp_max
	player.gas_regen_k = 1.0 + 0.1 * up_level("gas")

func _end(won: bool) -> void:
	_end_focus("")
	phase = "won" if won else "lost"
	_slowmo(0.3, 1200)
	player.release()
	if won:
		score += int(tower_hp) * 20 + int(maxf(player.hp, 0.0)) * 20
	rank = "C"
	if won:
		rank = "B"
		if score >= RANK_A:
			rank = "A"
		if score >= RANK_S:
			rank = "S"
	var cfg := ConfigFile.new()
	cfg.load(BEST_PATH)
	best_score = int(cfg.get_value("dream3d", "best", 0))
	new_best = score > best_score
	if new_best:
		best_score = score
		cfg.set_value("dream3d", "best", score)
		cfg.save(BEST_PATH)
	if won:
		_add_crystals(5)
	_sfx("victory" if won else "defeat", 0.0)
	if won:
		_banner("天亮了！", "眠城守住了", Color(1.0, 0.9, 0.5), 3.0)
		if chapter >= 0:
			Story.mark_cleared(chapter)
	else:
		_banner("夢燈塔熄滅了" if tower_hp <= 0.0 else "%s倒下了" % Story.CAST[hero]["name"], "", Color(1.0, 0.5, 0.5), 3.0)

# ------------------------------------------------------------------ fx

## Floating score text, drawn by the HUD (a Label3D per popup cost a hitch each time).
var popups: Array = []

func _popup(p: Vector3, text: String, col: Color, k: float) -> void:
	popups.append({"p": p, "text": text, "col": col, "k": k, "t": 0.0})
	if popups.size() > 12:
		popups.pop_front()

## Comms chatter during a chapter: one line at a time, about 3.8 s each.
func _radio_tick(rdt: float) -> void:
	if radio_t > 0.0:
		radio_t -= rdt
		if radio_t <= 0.0:
			radio_line = []
		return
	if not radio_q.is_empty() and phase == "play":
		radio_line = radio_q.pop_front()
		radio_t = clampf(1.6 + String(radio_line[1]).length() * 0.12, 2.8, 5.0)

func _popup_tick(rdt: float) -> void:
	for pp in popups.duplicate():
		pp["t"] = float(pp["t"]) + rdt
		if float(pp["t"]) > 0.8:
			popups.erase(pp)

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
	ps.material_override = Kit.glow_shared(col, 3.0)
	add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(1.6, true, false, true).timeout.connect(ps.queue_free)

var _flash_mat: StandardMaterial3D

func _slash_flash(p: Vector3, vel: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 2.7
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(0.7, 1.0, 1.0, 0.9) * Color(2.5, 2.5, 2.5, 1.0)
	mi.material_override = _flash_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	tw.parallel().tween_property(mi, "transparency", 1.0, 0.25)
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
		mi.material_override = Kit.glow_shared(Color(1.0, 0.5, 0.75) if life else Color(0.55, 0.95, 1.0), 3.0)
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
					player.hp = minf(player.hp_max, player.hp + 6.0)
				player.gas = minf(100.0, player.gas + 7.0)
				_sfx("coin", 0.15, -8.0)
			n.queue_free()
			shards.erase(s)



# ------------------------------------------------------------------ blood & steam

var _blood_mat: StandardMaterial3D
var _steam_mat: StandardMaterial3D
var _drop_mesh: SphereMesh
var _puff_mesh: SphereMesh
var _avenue_i := 0
var nape_cam_t := 0.0
var nape_cam_g = null
var behind_cue := 0.0
var splats: Array = []          # screen splatter for the HUD: {p: Vector2 (0..1), r, t}
var slash_arc_t := 0.0
var slash_arc_a := 0.0

func _fx_assets() -> void:
	if _blood_mat != null:
		return
	_blood_mat = StandardMaterial3D.new()
	_blood_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_blood_mat.distance_fade_min_distance = 1.5
	_blood_mat.distance_fade_max_distance = 6.0
	_blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blood_mat.vertex_color_use_as_albedo = true
	_blood_mat.albedo_color = Color(1, 1, 1)
	_steam_mat = StandardMaterial3D.new()
	_steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_steam_mat.vertex_color_use_as_albedo = true
	_steam_mat.no_depth_test = false
	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.13
	_drop_mesh.height = 0.7
	_drop_mesh.radial_segments = 6
	_drop_mesh.rings = 3
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.9
	_puff_mesh.height = 1.8
	_puff_mesh.radial_segments = 8
	_puff_mesh.rings = 4

func _q(n: int) -> int:
	return maxi(4, n / 2) if low_quality else n

## A spurt of blood along dir (gravity pulls it into arcs).
func _blood(p: Vector3, dir: Vector3, n: int, speed_max: float, parent: Node3D = null, life: float = 0.0) -> CPUParticles3D:
	_fx_assets()
	var ps := CPUParticles3D.new()
	ps.one_shot = life <= 0.0
	ps.explosiveness = 0.85 if life <= 0.0 else 0.0
	ps.amount = _q(n)
	ps.lifetime = 1.3
	ps.local_coords = false
	ps.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	ps.spread = 22.0
	ps.initial_velocity_min = speed_max * 0.45
	ps.initial_velocity_max = speed_max
	ps.gravity = Vector3(0, -22, 0)
	ps.scale_amount_min = 1.2
	ps.scale_amount_max = 3.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1.0))
	sc.add_point(Vector2(0.7, 0.8))
	sc.add_point(Vector2(1, 0.0))
	ps.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.08, 0.1))
	gr.set_color(1, Color(0.45, 0.0, 0.05))
	ps.color_ramp = gr
	ps.mesh = _drop_mesh
	ps.particle_flag_align_y = true
	ps.material_override = _blood_mat
	if parent != null:
		parent.add_child(ps)
		ps.position = p
	else:
		add_child(ps)
		ps.global_position = p
	ps.emitting = true
	var t := (life if life > 0.0 else 0.0) + 1.6
	get_tree().create_timer(t, true, false, true).timeout.connect(ps.queue_free)
	if life > 0.0:
		_stop_later(ps, life)
	return ps

## Hot steam rising off a wound (the giant evaporates where it is cut).
func _steam(p: Vector3, n: int, size: float, life: float, parent: Node3D = null, col: Color = Color(0.92, 0.9, 0.9, 0.3)) -> void:
	_fx_assets()
	var ps := CPUParticles3D.new()
	ps.amount = _q(n)
	ps.lifetime = 2.2
	ps.local_coords = false
	ps.direction = Vector3.UP
	ps.spread = 35.0
	ps.initial_velocity_min = 1.5
	ps.initial_velocity_max = 4.5
	ps.gravity = Vector3(0, 2.5, 0)
	ps.scale_amount_min = size * 0.6
	ps.scale_amount_max = size * 1.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.6))
	ps.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, col)
	gr.set_color(1, Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.0))
	ps.color_ramp = gr
	ps.mesh = _puff_mesh
	ps.material_override = _steam_mat
	if parent != null:
		parent.add_child(ps)
		ps.position = p
	else:
		add_child(ps)
		ps.global_position = p
	ps.emitting = true
	_stop_later(ps, life)
	get_tree().create_timer(life + 2.5, true, false, true).timeout.connect(ps.queue_free)

## Glowing slash wound left on the giant's body, fades out.
func _wound(node: Node3D, local: Vector3, along: Vector3, length: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.18, 0.18)
	mi.mesh = bm
	mi.material_override = Kit.glow_shared(Color(1.0, 0.25, 0.15), 2.5)
	node.add_child(mi)
	mi.position = local
	var a := along
	a = node.global_basis.inverse() * a
	if a.length() > 0.01:
		mi.basis = Basis(Quaternion(Vector3.RIGHT, a.normalized()))
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(mi, "scale", Vector3(1.0, 0.05, 0.05), 3.0)
	tw.tween_callback(mi.queue_free)

## Throw blood onto the "lens" when it happens right in front of the camera.
func _splat_screen(p: Vector3, k: float) -> void:
	if camera == null:
		return
	var d := camera.global_position.distance_to(p)
	if d > 16.0:
		return
	var n := int(lerpf(4.0, 1.0, d / 16.0) * k)
	for i in n:
		var edge := Vector2(randf_range(0.03, 0.97), randf_range(0.05, 0.95))
		if absf(edge.x - 0.5) < 0.3 and absf(edge.y - 0.5) < 0.3:
			edge.x = 0.1 if edge.x < 0.5 else 0.9
		splats.append({"p": edge, "r": randf_range(12.0, 34.0) * minf(k, 1.5), "t": 1.6})

## Everything a cut does: spurt, steam, wound, screen splatter, slash arc.
func _gore_hit(g, c: Dictionary, perfect: bool) -> void:
	var node: Node3D = c["node"]
	var cp: Vector3 = node.global_position
	var vdir: Vector3 = player.velocity.normalized() if player.velocity.length() > 1.0 else -cam_basis().z
	var out: Vector3 = (g.back_dir() + Vector3(0, 0.8, 0)).normalized()
	_blood(cp, (out + vdir * 0.4).normalized(), 90 if perfect else 46, 24.0 if perfect else 15.0)
	_blood(cp, (-vdir + Vector3(0, 0.3, 0)).normalized(), 30, 11.0)
	# the wound keeps gushing for a moment
	_blood(node.position, node.get_parent().global_basis.inverse() * out, 60 if perfect else 30, 16.0, node.get_parent(), 0.6 if perfect else 0.35)
	_steam(cp, 12, 1.1, 0.4, null, Color(0.9, 0.08, 0.1, 0.45))
	_steam(cp, 10, 0.7, 2.5)
	_wound(node.get_parent(), node.position + Vector3(0, 0, 0.1), vdir.cross(Vector3.UP).normalized() if vdir.cross(Vector3.UP).length() > 0.1 else Vector3.RIGHT, g.H * 0.12)
	_splat_screen(cp, 1.4 if perfect else 0.9)
	slash_arc_t = 0.3
	slash_arc_a = randf_range(-0.6, 0.6)

## Kill: the nape gushes like a fountain and the whole body steams as it falls.
func _gore_kill(g, cp: Vector3) -> void:
	var gn: Node3D = g
	var up_back: Vector3 = (g.back_dir() * 0.6 + Vector3.UP).normalized()
	_blood(gn.to_local(cp), gn.global_basis.inverse() * up_back, 50, 26.0, gn, 1.8)
	_blood(cp, up_back, 120, 32.0)
	_steam(cp, 18, 1.8, 0.5, null, Color(0.9, 0.06, 0.08, 0.5))
	_steam(Vector3(0, g.H * 0.6, 0), 24, g.H * 0.06, 2.6, gn)
	_steam(Vector3(0, g.H * 0.25, 0), 16, g.H * 0.05, 2.6, gn)
	_splat_screen(cp, 2.0)

func _ankle_gore(ap: Vector3) -> void:
	var v: Vector3 = player.velocity.normalized() if player.velocity.length() > 1.0 else Vector3.FORWARD
	_blood(ap, (v + Vector3(0, 0.5, 0)).normalized(), 50, 16.0)
	_blood(ap, (-v + Vector3(0, 0.4, 0)).normalized(), 30, 12.0)
	_steam(ap, 10, 0.8, 3.0)
	_splat_screen(ap, 1.2)
	slash_arc_t = 0.3
	slash_arc_a = randf_range(-0.6, 0.6)

func _splat_tick(dt: float) -> void:
	slash_arc_t = maxf(0.0, slash_arc_t - dt)
	for sp in splats.duplicate():
		sp["t"] = float(sp["t"]) - dt
		if float(sp["t"]) <= 0.0:
			splats.erase(sp)

# ------------------------------------------------------------------ camera

func _update_camera(real_dt: float) -> void:
	if camera == null:
		return
	behind_cue = maxf(0.0, behind_cue - real_dt * 1.5)
	nape_cam_t = maxf(0.0, nape_cam_t - real_dt)
	if nape_cam_t > 0.0 and nape_cam_g != null and is_instance_valid(nape_cam_g) and not nape_cam_g.is_dead() and nape_cam_g.nape_core() != null:
		var pv: Vector3 = player.global_position + Vector3(0, 1.6, 0)
		var dn: Vector3 = nape_cam_g.core_pos(nape_cam_g.nape_core()) - pv
		if dn.length() > 3.0:
			dn = dn.normalized()
			var kn := 1.0 - exp(-7.0 * real_dt)
			yaw = lerp_angle(yaw, atan2(-dn.x, -dn.z), kn)
			pitch = lerpf(pitch, clampf(asin(clampf(dn.y, -1.0, 1.0)) - 0.1, -1.0, 1.0), kn)
	elif lock_cam and lock_giant != null and is_instance_valid(lock_giant) and look_idle > 0.5 and phase == "play" and grab_giant == null:
		var pivot0: Vector3 = player.global_position + Vector3(0, 1.6, 0)
		var tgt: Vector3 = lock_giant.core_pos(lock_core) if lock_core != null else lock_giant.chest()
		var d0: Vector3 = tgt - pivot0
		if d0.length() > 4.0:
			d0 = d0.normalized()
			var k0 := 1.0 - exp(-5.0 * real_dt)
			yaw = lerp_angle(yaw, atan2(-d0.x, -d0.z), k0)
			pitch = lerpf(pitch, clampf(asin(clampf(d0.y, -1.0, 1.0)) - 0.1, -1.0, 1.0), k0)
	var b := cam_basis()
	var spd := speed()
	var pivot: Vector3 = player.global_position + Vector3(0, 1.7, 0)
	var dist := lerpf(6.0, 9.5, clampf(spd / 45.0, 0.0, 1.0))
	if grab_giant != null:
		dist = 11.0
	dist *= 1.0 - 0.3 * _focus_s
	var want := pivot + b.z * dist + Vector3(0, 0.9, 0)
	var hit := _ray_len(pivot, (want - pivot).normalized(), pivot.distance_to(want), 1)
	if not hit.is_empty():
		want = (hit["position"] as Vector3) + (pivot - want).normalized() * 0.5
	_cam_pos = _cam_pos.lerp(want, 1.0 - exp(-18.0 * real_dt))
	if _cam_pos.distance_to(want) > 12.0:
		_cam_pos = want
	_shake = maxf(0.0, _shake - real_dt * 2.2)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 0.6
	# lean into the swing
	var roll_t := 0.0
	if not player.is_on_floor() and spd > 12.0:
		roll_t = clampf(-player.velocity.dot(b.x) / 75.0, -0.32, 0.32)
	_roll = lerpf(_roll, roll_t, 1.0 - exp(-4.0 * real_dt))
	camera.global_transform = Transform3D(b * Basis(Vector3(0, 0, 1), _roll), _cam_pos + sh)
	var fov_t := 72.0 + clampf((spd - 12.0) * 0.55, 0.0, 22.0) - _focus_s * 16.0
	_fov_base = lerpf(_fov_base, fov_t, 1.0 - exp(-5.0 * real_dt))
	fov_punch = maxf(0.0, fov_punch - real_dt * 18.0)
	camera.fov = _fov_base + fov_punch
