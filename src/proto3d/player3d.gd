extends CharacterBody3D
## 星羽 in 3D: runs, jumps, swings on a moonlight thread, boosts with stardust and dashes.
## The world calls step() every frame with the input state and the camera basis.

const Kit = preload("res://src/proto3d/kit3d.gd")

const GRAVITY := 24.0
const RUN := 14.0
const JUMP := 11.0
const MAX_SPEED := 62.0
const AIR_STEER := 9.0
const SWING_STEER := 15.0
const GAS_THRUST := 26.0
const REEL_PASSIVE := 5.0
const REEL_GAS := 24.0
const PULL_GAS := 30.0
const DASH_V := 23.0
const DASH_COST := 10.0
const GAS_COST := 11.0
const GAS_REGEN := 6.0
const HOOK_RANGE := 90.0

var hp := 100.0
var hp_max := 100.0
# multipliers set by sigils (perks3d.gd)
var speed_k := 1.0
var look := {}                 # hero colours: cape, scarf, hair
var gas_cost_k := 1.0
var gas_regen_k := 1.0
var dash_cd_k := 1.0
var gas := 100.0
var hooked := false
var anchor := Vector3.ZERO
var anchor_giant = null          # giant node when the thread is in a giant
var anchor_local := Vector3.ZERO
var anchor_node: Node3D = null
var rope_len := 0.0
var dash_cd := 0.0
var invuln := 0.0
var since_dash := 9.0
var slash_t := 0.0
var slash_side := 1.0
var boosting := false
var face_yaw := 0.0
var homing := false
var home_cap := 60.0
var grabbed := false
var last_impact := 0.0
var home_pos := Vector3.ZERO

var model: Node3D
var cloak: MeshInstance3D
var cape_segs: Array = []
var scarf_tail: MeshInstance3D
var blade_l: MeshInstance3D
var blade_r: MeshInstance3D
var arm_l: Node3D
var arm_r: Node3D
var rope: MeshInstance3D
var trail: MeshInstance3D
var trail_pts: Array = []
var _trail_im: ImmediateMesh
var jets: CPUParticles3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.3
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)
	_build_model()

func _build_model() -> void:
	model = Node3D.new()
	add_child(model)
	var who: String = look.get("id", "xingyu")
	# Camera-side fill light: the chase camera sits behind the hero while the moon is
	# usually in front, so without this the back (cape, hair, features) turns black.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.6, 2.1, 2.6)
	fill.omni_range = 5.5
	fill.light_energy = 1.3
	fill.light_color = Color(0.85, 0.88, 1.0)
	fill.light_cull_mask = 2
	fill.shadow_enabled = false
	model.add_child(fill)
	var navy := Kit.flat(look.get("jacket", Color(0.14, 0.17, 0.32)), 0.0, 0.7)
	var cloth := Kit.flat(Color(0.82, 0.78, 0.7), 0.0, 0.9)
	var skin := Kit.flat(look.get("skin", Color(0.98, 0.84, 0.72)), 0.0, 0.6)
	var hair := Kit.flat(look.get("hair", Color(0.16, 0.1, 0.08)), 0.0, 0.8)
	var leather := Kit.flat(Color(0.32, 0.2, 0.12), 0.0, 0.6)
	var metal := Kit.flat(Color(0.72, 0.76, 0.82), 0.0, 0.25)
	var scarf_m := Kit.flat(look.get("scarf", Color(0.75, 0.12, 0.16)), 0.0, 0.8)
	var cape_m := Kit.flat(look.get("cape", Color(0.18, 0.36, 0.3)), 0.0, 0.9)
	cape_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gold := Kit.glow(Color(1.0, 0.82, 0.35), 1.4)
	var add := func(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = pos
		mi.layers = 1 | 2  # layer 2 = lit by the hero's own fill light
		(parent if parent != null else model).add_child(mi)
		return mi
	var cap := func(r: float, h: float) -> CapsuleMesh:
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		c.radial_segments = 10
		c.rings = 3
		return c
	var sph := func(r: float) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 12
		s.rings = 6
		return s
	var boxm := func(sz: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = sz
		return b
	# legs and boots
	for side in [-1, 1]:
		add.call(cap.call(0.11, 0.62), cloth, Vector3(side * 0.13, 0.45, 0))
		add.call(cap.call(0.12, 0.34), leather, Vector3(side * 0.13, 0.17, -0.02))
	# torso: jacket, belt, harness, stardust canisters
	var jacket: MeshInstance3D = add.call(cap.call(0.27, 0.72), navy, Vector3(0, 1.0, 0))
	jacket.scale = Vector3(1.1, 1.0, 0.85)
	add.call(boxm.call(Vector3(0.6, 0.08, 0.46)), leather, Vector3(0, 0.74, 0))
	for side in [-1, 1]:
		var strap: MeshInstance3D = add.call(boxm.call(Vector3(0.05, 0.62, 0.05)), leather, Vector3(side * 0.1, 1.03, -0.24))
		strap.rotation.z = side * 0.35
		var can: MeshInstance3D = add.call(CylinderMesh.new(), metal, Vector3(side * 0.34, 0.72, 0.08))
		(can.mesh as CylinderMesh).top_radius = 0.09
		(can.mesh as CylinderMesh).bottom_radius = 0.09
		(can.mesh as CylinderMesh).height = 0.46
		can.rotation.x = PI / 2.0
		add.call(sph.call(0.05), gold, Vector3(side * 0.34, 0.72, -0.17))
	var star: MeshInstance3D = add.call(Kit.star_mesh(0.07, 0.02), gold, Vector3(0, 1.12, -0.25))
	star.rotation.x = 0.0
	# head, hair, scarf
	add.call(cap.call(0.07, 0.16), skin, Vector3(0, 1.38, 0))
	var head: MeshInstance3D = add.call(sph.call(0.2), skin, Vector3(0, 1.56, 0))
	head.scale = Vector3(0.95, 1.05, 1.0)
	var hr: MeshInstance3D = add.call(sph.call(0.215), hair, Vector3(0, 1.62, 0.03))
	hr.scale = Vector3(1.0, 0.8, 1.05)
	var fringe: MeshInstance3D = add.call(boxm.call(Vector3(0.34, 0.08, 0.1)), hair, Vector3(0, 1.67, -0.17))
	fringe.rotation.x = 0.3
	# per-hero features, matching the story portraits
	match who:
		"xingyu":
			# messy fringe tufts and a cowlick
			for i in 3:
				var tuft: MeshInstance3D = add.call(boxm.call(Vector3(0.09, 0.14, 0.05)), hair, Vector3(-0.1 + i * 0.1, 1.63, -0.2))
				tuft.rotation = Vector3(0.4, 0.0, (i - 1) * 0.35)
			var lick: MeshInstance3D = add.call(boxm.call(Vector3(0.05, 0.16, 0.05)), hair, Vector3(0.04, 1.82, 0.0))
			lick.rotation.z = -0.5
		"tieyan":
			# broad build, cropped grey hair, full beard, long coat, metal shoulder plate
			model.scale = Vector3(1.12, 1.05, 1.12)
			hr.scale = Vector3(0.98, 0.62, 1.0)
			hr.position.y = 1.64
			fringe.visible = false
			var beard: MeshInstance3D = add.call(sph.call(0.16), hair, Vector3(0, 1.47, -0.08))
			beard.scale = Vector3(1.05, 0.85, 0.8)
			# long coat tails behind and at the sides (legs stay visible in front)
			var tail_b: MeshInstance3D = add.call(boxm.call(Vector3(0.56, 0.46, 0.05)), navy, Vector3(0, 0.5, 0.2))
			tail_b.rotation.x = -0.18
			for side in [-1, 1]:
				var tail_s: MeshInstance3D = add.call(boxm.call(Vector3(0.05, 0.42, 0.34)), navy, Vector3(side * 0.29, 0.52, 0.04))
				tail_s.rotation.z = side * 0.1
			for side in [-1, 1]:
				var collar: MeshInstance3D = add.call(boxm.call(Vector3(0.05, 0.18, 0.2)), navy, Vector3(side * 0.13, 1.42, 0.02))
				collar.rotation.z = side * 0.3
			var plate: MeshInstance3D = add.call(sph.call(0.16), metal, Vector3(0.36, 1.3, 0.0))
			plate.scale = Vector3(1.25, 0.55, 1.3)
		"xiaoling":
			# smaller, orange twin tails with yellow ties, goggles on the forehead
			model.scale = Vector3(0.93, 0.93, 0.93)
			for side in [-1, 1]:
				# tails swing out past the cape edges so they read from the chase camera
				var tail: MeshInstance3D = add.call(cap.call(0.09, 0.5), hair, Vector3(side * 0.36, 1.5, 0.04))
				tail.rotation.z = side * 0.55
				add.call(sph.call(0.06), scarf_m, Vector3(side * 0.24, 1.68, 0.04))
				var lens: MeshInstance3D = add.call(CylinderMesh.new(), Kit.glow(Color(0.5, 0.92, 1.0), 0.9), Vector3(side * 0.08, 1.74, -0.15))
				(lens.mesh as CylinderMesh).top_radius = 0.055
				(lens.mesh as CylinderMesh).bottom_radius = 0.055
				(lens.mesh as CylinderMesh).height = 0.04
				lens.rotation.x = PI / 2.0 - 0.5
			var strap: MeshInstance3D = add.call(CylinderMesh.new(), leather, Vector3(0, 1.71, 0.02))
			(strap.mesh as CylinderMesh).top_radius = 0.215
			(strap.mesh as CylinderMesh).bottom_radius = 0.215
			(strap.mesh as CylinderMesh).height = 0.04
	var scarf: MeshInstance3D = add.call(CylinderMesh.new(), scarf_m, Vector3(0, 1.38, 0))
	(scarf.mesh as CylinderMesh).top_radius = 0.13
	(scarf.mesh as CylinderMesh).bottom_radius = 0.16
	(scarf.mesh as CylinderMesh).height = 0.14
	scarf_tail = add.call(boxm.call(Vector3(0.12, 0.5, 0.03)), scarf_m, Vector3(0.08, 1.15, 0.2))
	# cape: three hinged panels that billow with speed
	cloak = add.call(boxm.call(Vector3(0.62, 0.42, 0.03)), cape_m, Vector3(0, 1.32, 0.26))
	var seg_parent: Node3D = cloak
	cape_segs = []
	for i in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3(0, -0.21, 0)
		seg_parent.add_child(hinge)
		var seg: MeshInstance3D = add.call(boxm.call(Vector3(0.66 + i * 0.06, 0.42, 0.03)), cape_m, Vector3(0, -0.21, 0), hinge)
		cape_segs.append(hinge)
		seg_parent = seg
	add.call(Kit.star_mesh(0.09, 0.02), gold, Vector3(0, 0.02, 0.025), cloak)
	var blade_m := Kit.flat(Color(0.86, 0.9, 0.95), 0.0, 0.15)
	var edge_m := Kit.glow(Color(0.55, 0.95, 1.0), 2.4)
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.34, 1.24, 0)
		model.add_child(arm)
		add.call(cap.call(0.085, 0.36), navy, Vector3(0, -0.16, 0), arm)
		add.call(cap.call(0.075, 0.3), cloth, Vector3(0, -0.4, 0), arm)
		add.call(sph.call(0.07), leather, Vector3(0, -0.56, 0), arm)
		add.call(boxm.call(Vector3(0.06, 0.06, 0.22)), leather, Vector3(0, -0.58, -0.08), arm)
		var bl: MeshInstance3D = add.call(boxm.call(Vector3(0.025, 0.11, 1.15)), blade_m, Vector3(0, -0.58, -0.75), arm)
		add.call(boxm.call(Vector3(0.012, 0.02, 1.15)), edge_m, Vector3(0, -0.055, 0), bl)
		if side < 0:
			arm_l = arm
			blade_l = bl
		else:
			arm_r = arm
			blade_r = bl
	# thread
	rope = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.035
	rm.bottom_radius = 0.035
	rm.height = 1.0
	rm.radial_segments = 4
	rope.mesh = rm
	rope.material_override = Kit.glow(Color(0.55, 0.95, 1.0), 2.5)
	rope.top_level = true
	rope.visible = false
	add_child(rope)
	# ribbon trail
	trail = MeshInstance3D.new()
	trail.top_level = true
	_trail_im = ImmediateMesh.new()
	trail.mesh = _trail_im
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = tm
	add_child(trail)
	# stardust jets
	jets = CPUParticles3D.new()
	jets.amount = 40
	jets.lifetime = 0.45
	jets.emitting = false
	jets.local_coords = false
	jets.direction = Vector3(0, 0, 1)
	jets.spread = 18.0
	jets.initial_velocity_min = 6.0
	jets.initial_velocity_max = 10.0
	jets.gravity = Vector3.ZERO
	jets.scale_amount_min = 0.5
	jets.scale_amount_max = 1.0
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	pm.radial_segments = 4
	pm.rings = 2
	jets.mesh = pm
	jets.material_override = Kit.glow(Color(0.6, 0.95, 1.0), 2.0)
	jets.position = Vector3(0, 0.9, 0.35)
	model.add_child(jets)

func hand() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)

func attach(point: Vector3, giant = null, node: Node3D = null) -> void:
	anchor_node = node
	hooked = true
	anchor = point
	anchor_giant = giant
	if giant != null:
		anchor_local = (giant as Node3D).to_local(point)
	rope_len = maxf(2.0, hand().distance_to(point) * 0.97)

func release() -> void:
	hooked = false
	anchor_node = null
	anchor_giant = null
	rope.visible = false

func can_dash() -> bool:
	return dash_cd <= 0.0

func dash(dir: Vector3) -> void:
	gas = maxf(0.0, gas - DASH_COST)
	dash_cd = 0.8 * dash_cd_k
	invuln = maxf(invuln, 0.5)
	since_dash = 0.0
	velocity += dir.normalized() * DASH_V
	if hooked and anchor_giant == null:
		rope_len = maxf(2.0, hand().distance_to(anchor))

## inp: {move: Vector2, gas: bool}; cam_basis: camera orientation (for camera-relative steering).
func step(dt: float, inp: Dictionary, cam_basis: Basis) -> void:
	last_impact = 0.0
	if grabbed:
		velocity = Vector3.ZERO
		dash_cd -= dt
		_update_visuals(dt, cam_basis)
		return
	dash_cd -= dt
	invuln -= dt
	since_dash += dt
	slash_t = maxf(0.0, slash_t - dt)
	if hooked and anchor_giant != null:
		if not is_instance_valid(anchor_giant) or anchor_giant.is_dead():
			release()
		else:
			anchor = (anchor_giant as Node3D).to_global(anchor_local)
			if anchor_node != null and is_instance_valid(anchor_node) and anchor_node.visible:
				anchor = anchor_node.global_position
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var fwd := -cam_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0, fwd.x)
	var wish := (fwd * mv.y + right * mv.x)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var want_gas: bool = inp.get("gas", false)
	boosting = false
	var on_floor := is_on_floor()
	if hooked:
		var to_a := anchor - hand()
		var dist := to_a.length()
		var dir := to_a / maxf(dist, 0.001)
		velocity.y -= GRAVITY * dt
		if want_gas and gas > 0.0:
			boosting = true
			gas -= GAS_COST * gas_cost_k * dt
			velocity += dir * PULL_GAS * dt
			rope_len = maxf(2.0, rope_len - REEL_GAS * dt)
		else:
			rope_len = maxf(2.0, rope_len - REEL_PASSIVE * dt)
		if anchor_node != null and want_gas and gas > 0.0:
			# reeling onto a weak point you hooked: the thread drags you straight in
			var spd1 := clampf(velocity.length(), 26.0, clampf(dist * 1.4 + 18.0, 30.0, 45.0))
			velocity = velocity.lerp(dir * spd1, 1.0 - exp(-5.0 * dt))
		if homing and want_gas:
			# dive at the weak point: bend velocity toward it, never slower than 30 m/s
			var to_c := home_pos - global_position - Vector3(0, 0.9, 0)
			var spd0 := clampf(velocity.length(), 30.0, home_cap)
			velocity = velocity.lerp(to_c.normalized() * spd0, 1.0 - exp(-4.0 * dt))
		var steer := wish - dir * wish.dot(dir)
		velocity += steer * (SWING_STEER * 1.8 if anchor_giant != null else SWING_STEER) * dt
		if anchor_giant != null and anchor_node == null and dist < 30.0:
			# closing in on a giant: bleed off speed so you don't overshoot it
			var cap := clampf(dist * 1.3 + 14.0, 24.0, MAX_SPEED)
			if velocity.length() > cap:
				velocity = velocity.move_toward(velocity.normalized() * cap, 70.0 * dt)
		if dist > rope_len:
			var radial := velocity.dot(dir)
			if radial < 0.0:
				velocity -= dir * radial
			velocity += dir * (dist - rope_len) * 30.0 * dt
		if dist < 4.5 and anchor_giant == null:
			release()
	elif on_floor:
		var hv := Vector3(velocity.x, 0, velocity.z)
		var target := wish * RUN
		hv = hv.move_toward(target, 70.0 * dt)
		velocity.x = hv.x
		velocity.z = hv.z
		if want_gas:
			velocity.y = JUMP
		gas = minf(100.0, gas + GAS_REGEN * gas_regen_k * 2.0 * dt)
	else:
		velocity.y -= GRAVITY * dt
		velocity += wish * AIR_STEER * dt
		if want_gas and gas > 0.0:
			boosting = true
			gas -= GAS_COST * gas_cost_k * dt
			var thrust := -cam_basis.z
			velocity += (thrust * 0.75 + Vector3.UP * 0.35).normalized() * GAS_THRUST * dt
	if not boosting:
		gas = minf(100.0, gas + GAS_REGEN * gas_regen_k * dt)
	gas = maxf(gas, 0.0)
	velocity *= 1.0 - 0.04 * dt
	if velocity.length() > MAX_SPEED * speed_k:
		velocity = velocity.normalized() * MAX_SPEED * speed_k
	var pre := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if absf(n.y) < 0.6:
			last_impact = maxf(last_impact, -pre.dot(n))
	_update_visuals(dt, cam_basis)

func _update_visuals(dt: float, cam_basis: Basis) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	var want_yaw := face_yaw
	if hv.length() > 1.5:
		want_yaw = atan2(-hv.x, -hv.z)
	else:
		var f := -cam_basis.z
		want_yaw = atan2(-f.x, -f.z)
	face_yaw = lerp_angle(face_yaw, want_yaw, 1.0 - exp(-10.0 * dt))
	model.rotation.y = face_yaw
	var spd := velocity.length()
	var air := not is_on_floor()
	var lean := clampf(spd / 40.0, 0.0, 1.0) * (0.9 if air else 0.25)
	model.rotation.x = lerpf(model.rotation.x, -lean, 1.0 - exp(-8.0 * dt))
	cloak.rotation.x = lerpf(cloak.rotation.x, clampf(spd / 30.0, 0.0, 1.2), 1.0 - exp(-6.0 * dt))
	var tt := Time.get_ticks_msec() * 0.001
	var flap := clampf(spd / 40.0, 0.0, 1.0)
	for i in cape_segs.size():
		var hinge: Node3D = cape_segs[i]
		hinge.rotation.x = lerpf(hinge.rotation.x, flap * 0.5 + sin(tt * (9.0 + i * 3.0) + i) * (0.08 + 0.25 * flap), 1.0 - exp(-10.0 * dt))
	if scarf_tail != null:
		scarf_tail.rotation.x = lerpf(scarf_tail.rotation.x, flap * 1.3 + sin(tt * 14.0) * 0.2 * flap, 1.0 - exp(-8.0 * dt))
	# arms: slash swing or "wings back" while flying
	var k := 1.0 - exp(-20.0 * dt)
	if slash_t > 0.0:
		var p := 1.0 - slash_t / 0.28
		var sweep := lerpf(-2.2, 1.6, p)
		arm_l.rotation = arm_l.rotation.lerp(Vector3(-1.3, sweep * slash_side, 0), 0.6)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(-1.3, sweep * slash_side, 0), 0.6)
	elif air:
		arm_l.rotation = arm_l.rotation.lerp(Vector3(0.6, 0, -0.7), k)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(0.6, 0, 0.7), k)
	else:
		var sw := sin(Time.get_ticks_msec() * 0.012) * clampf(spd / RUN, 0.0, 1.0)
		arm_l.rotation = arm_l.rotation.lerp(Vector3(sw * 0.8, 0, -0.15), k)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(-sw * 0.8, 0, 0.15), k)
	jets.emitting = boosting
	# thread
	if hooked:
		var a := hand()
		var b := anchor
		var d := b - a
		var ln := d.length()
		if ln > 0.05:
			rope.visible = true
			var up := d / ln
			var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
			var fwd := side.cross(up).normalized()
			rope.global_transform = Transform3D(Basis(side, up * ln, fwd), (a + b) * 0.5)
	else:
		rope.visible = false
	# ribbon trail behind the cloak
	trail_pts.push_front(global_position + Vector3(0, 1.0, 0))
	var maxn := 18
	while trail_pts.size() > maxn:
		trail_pts.pop_back()
	_trail_im.clear_surfaces()
	if trail_pts.size() >= 2 and spd > 6.0:
		_trail_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var a_max := clampf((spd - 6.0) / 25.0, 0.0, 0.7)
		for i in trail_pts.size():
			var t := float(i) / float(trail_pts.size() - 1)
			var w := 0.35 * (1.0 - t)
			var c := Color(0.6, 0.95, 1.0, a_max * (1.0 - t))
			var p: Vector3 = trail_pts[i]
			_trail_im.surface_set_color(c)
			_trail_im.surface_add_vertex(p + Vector3(0, w, 0))
			_trail_im.surface_set_color(c)
			_trail_im.surface_add_vertex(p - Vector3(0, w, 0))
		_trail_im.surface_end()
