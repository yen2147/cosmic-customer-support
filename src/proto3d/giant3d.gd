extends Node3D
## A giant nightmare for the 3D prototype. Walks to the lighthouse, telegraphs attacks on the
## player with a red danger bubble, and carries glowing weak points (cores) on its back.

const Kit = preload("res://src/proto3d/kit3d.gd")

const KINDS := {
	"sheep": {"name": "失眠羊", "h": 22.0, "speed": 3.4, "hp": 100, "windup": 1.1, "dmg": 20, "tower": 4, "turn": 1.0,
		"body": Color(0.62, 0.48, 0.52), "rim": Color(0.75, 0.6, 1.0), "eye": Color(1.0, 0.85, 0.3)},
	"clock": {"name": "遲到鬧鐘", "h": 17.0, "speed": 5.8, "hp": 70, "windup": 0.85, "dmg": 15, "tower": 3, "turn": 1.45,
		"body": Color(0.66, 0.42, 0.34), "rim": Color(1.0, 0.55, 0.25), "eye": Color(1.0, 0.3, 0.2)},
	"king": {"name": "永夜之王", "h": 38.0, "speed": 2.4, "hp": 150, "windup": 1.25, "dmg": 30, "tower": 9, "turn": 0.7,
		"body": Color(0.42, 0.44, 0.58), "rim": Color(0.35, 0.55, 1.0), "eye": Color(0.4, 0.9, 1.0)},
}

var world = null
var kind := "sheep"
var info: Dictionary
var H := 16.0
var speed := 3.0
var state := "walk"          # walk | windup | strike | recover | stun | tower | dead
var st_t := 0.0
var attack_cd := 2.0
var tower_cd := 2.0
var attack_kind := "swipe"   # swipe | stomp | grab
var windup_k := 1.0
var cur_windup := 1.0
var fell_done := false
var guard_cd := 3.0
var ankle_cd := 0.0
var can_guard := false
var warned := false
var force_kind := ""
var track_target := false
var leg_len := 1.0
var target_point := Vector3.ZERO
var danger_r := 5.0
var cores: Array = []        # [{node, hp, max, alive, order}]
var mat: ShaderMaterial
var flash := 0.0
var walk_ph := 0.0
var dead_t := 0.0
var body: StaticBody3D
var danger: MeshInstance3D
var danger_mat: ShaderMaterial
var zone_back: MeshInstance3D
var zone_front: MeshInstance3D
var beam: MeshInstance3D
var exposed := false         # back of the neck is open to you right now (behind it, or kneeling)

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var strike_arm: Node3D

func setup(w, k: String) -> void:
	world = w
	kind = k
	info = KINDS[k]
	H = float(info["h"]) * randf_range(0.92, 1.1)
	speed = float(info["speed"]) * randf_range(0.9, 1.1)
	attack_cd = randf_range(1.5, 3.0)
	_build()

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = m if m != null else mat
	parent.add_child(mi)
	return mi

func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0 + 0.01)
	c.radial_segments = 14
	c.rings = 4
	return c

func _sphere(r: float, hh: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if hh < 0.0 else hh
	s.radial_segments = 14
	s.rings = 8
	return s

func _build() -> void:
	mat = Kit.shader_mat(Kit.GIANT_SHADER, "giant")
	mat.set_shader_parameter("body", info["body"])
	mat.set_shader_parameter("rim", info["rim"])
	var xr := Kit.shader_mat(Kit.XRAY_SHADER, "xray")
	xr.set_shader_parameter("col", info["rim"])
	xr.render_priority = 1
	mat.next_pass = xr
	leg_len = H * 0.44
	var torso_h := H * 0.34
	var hr := H * 0.085
	hips = Node3D.new()
	hips.position = Vector3(0, leg_len, 0)
	add_child(hips)
	# legs: thigh, knee, shin, calf, foot
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(side * H * 0.09, 0, 0)
		hips.add_child(leg)
		_part(leg, _capsule(H * 0.072, H * 0.25), Vector3(0, -H * 0.11, 0))
		_part(leg, _sphere(H * 0.058), Vector3(0, -H * 0.225, -H * 0.006))
		var shin := _part(leg, _capsule(H * 0.05, H * 0.22), Vector3(0, -H * 0.33, 0))
		shin.scale = Vector3(1.0, 1.0, 0.9)
		var calf := _part(leg, _sphere(H * 0.052), Vector3(0, -H * 0.29, H * 0.022))
		calf.scale = Vector3(0.9, 1.5, 0.9)
		var foot := _part(leg, _sphere(H * 0.06), Vector3(0, -leg_len + H * 0.02, -H * 0.035))
		foot.scale = Vector3(0.85, 0.45, 1.5)
		if side < 0:
			leg_l = leg
		else:
			leg_r = leg
	torso = Node3D.new()
	hips.add_child(torso)
	var pelvis := _part(torso, _sphere(H * 0.12), Vector3(0, H * 0.02, 0))
	pelvis.scale = Vector3(1.15, 0.75, 0.85)
	var belly := _part(torso, _capsule(H * 0.11, H * 0.17), Vector3(0, H * 0.11, 0))
	belly.scale = Vector3(1.0, 1.0, 0.8)
	var chest := _part(torso, _sphere(H * 0.16), Vector3(0, torso_h * 0.72, 0))
	chest.scale = Vector3(1.22, 0.85, 0.78)
	var lats := _part(torso, _sphere(H * 0.14), Vector3(0, torso_h * 0.6, H * 0.03))
	lats.scale = Vector3(1.25, 0.95, 0.7)
	for side in [-1, 1]:
		var pec := _part(torso, _sphere(H * 0.075), Vector3(side * H * 0.075, torso_h * 0.74, -H * 0.1))
		pec.scale = Vector3(1.2, 0.8, 0.55)
		for row in 3:
			var ab := _part(torso, _sphere(H * 0.032), Vector3(side * H * 0.035, H * 0.06 + row * H * 0.045, -H * 0.083))
			ab.scale = Vector3(1.0, 0.8, 0.5)
	var neck := _part(torso, _capsule(H * 0.055, H * 0.09), Vector3(0, torso_h + H * 0.01, H * 0.005))
	neck.rotation.x = 0.15
	var trap := _part(torso, _sphere(H * 0.1), Vector3(0, torso_h * 0.9, H * 0.02))
	trap.scale = Vector3(1.6, 0.55, 0.8)
	var sh_y := torso_h * 0.86
	# arms: deltoid, upper arm, elbow, forearm, hand with fingers
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(side * H * 0.2, sh_y, 0)
		torso.add_child(arm)
		var delt := _part(arm, _sphere(H * 0.072), Vector3(side * H * 0.008, -H * 0.01, 0))
		delt.scale = Vector3(1.0, 1.15, 1.0)
		_part(arm, _capsule(H * 0.052, H * 0.21), Vector3(side * H * 0.012, -H * 0.11, 0))
		_part(arm, _sphere(H * 0.045), Vector3(side * H * 0.016, -H * 0.215, 0))
		var fore := _part(arm, _capsule(H * 0.044, H * 0.2), Vector3(side * H * 0.018, -H * 0.31, 0))
		fore.scale = Vector3(1.0, 1.0, 0.85)
		var palm := _part(arm, _sphere(H * 0.04), Vector3(side * H * 0.02, -H * 0.42, 0))
		palm.scale = Vector3(0.6, 1.1, 1.0)
		for fi in 4:
			var fz := (fi - 1.5) * H * 0.016
			_part(arm, _capsule(H * 0.0085, H * 0.055), Vector3(side * H * 0.02, -H * 0.465, fz))
		var thumb := _part(arm, _capsule(H * 0.01, H * 0.045), Vector3(side * H * 0.01, -H * 0.43, -H * 0.035))
		thumb.rotation.x = 0.6
		if side < 0:
			arm_l = arm
		else:
			arm_r = arm
	head = Node3D.new()
	head.position = Vector3(0, torso_h + hr * 0.8, -H * 0.01)
	torso.add_child(head)
	var skull := _part(head, _sphere(hr), Vector3.ZERO)
	skull.scale = Vector3(0.92, 1.05, 1.0)
	var jaw := _part(head, _sphere(hr * 0.78), Vector3(0, -hr * 0.5, -hr * 0.12))
	jaw.scale = Vector3(0.95, 0.62, 0.92)
	var brow := _part(head, _capsule(hr * 0.16, hr * 1.4), Vector3(0, hr * 0.33, -hr * 0.82))
	brow.rotation.z = PI / 2.0
	var nose := _part(head, _sphere(hr * 0.15), Vector3(0, hr * 0.02, -hr * 0.98))
	nose.scale = Vector3(0.8, 1.3, 0.9)
	var mouth_m := Kit.flat(Color(0.08, 0.02, 0.05), 0.0, 1.0)
	var mouth := _part(head, BoxMesh.new(), Vector3(0, -hr * 0.45, -hr * 0.8), mouth_m)
	(mouth.mesh as BoxMesh).size = Vector3(hr * 0.95, hr * 0.16, hr * 0.12)
	var tooth_m := Kit.flat(Color(0.95, 0.9, 0.82), 0.0, 0.5)
	for ti in 8:
		var tooth := _part(head, BoxMesh.new(), Vector3((ti - 3.5) * hr * 0.11, -hr * 0.42, -hr * 0.85), tooth_m)
		(tooth.mesh as BoxMesh).size = Vector3(hr * 0.09, hr * 0.11, hr * 0.05)
	var eye_m := Kit.glow(info["eye"], 3.0)
	var socket_m := Kit.flat(Color(0.05, 0.02, 0.06), 0.0, 1.0)
	for side in [-1, 1]:
		_part(head, _sphere(hr * 0.22), Vector3(side * hr * 0.38, hr * 0.13, -hr * 0.8), socket_m)
		_part(head, _sphere(hr * 0.13), Vector3(side * hr * 0.38, hr * 0.13, -hr * 0.92), eye_m)
		var ear := _part(head, _sphere(hr * 0.22), Vector3(side * hr * 0.92, 0, 0))
		ear.scale = Vector3(0.4, 1.0, 0.7)
	match kind:
		"sheep":
			var wool := Kit.shader_mat(Kit.GIANT_SHADER, "giant")
			wool.set_shader_parameter("body", Color(0.42, 0.38, 0.55))
			wool.set_shader_parameter("rim", Color(0.9, 0.85, 1.0))
			for i in 9:
				var a := TAU * i / 9.0
				_part(torso, _sphere(H * 0.09), Vector3(cos(a) * H * 0.13, torso_h * (0.35 + 0.5 * fmod(i * 0.37, 1.0)), sin(a) * H * 0.09), wool)
			for side in [-1, 1]:
				var horn := _part(head, _capsule(hr * 0.22, hr * 1.2), Vector3(side * hr * 0.9, hr * 0.5, 0), wool)
				horn.rotation = Vector3(0.4, 0, side * 0.9)
		"clock":
			var brass := Kit.flat(Color(0.8, 0.6, 0.25), 0.4, 0.4)
			for side in [-1, 1]:
				_part(head, _sphere(hr * 0.45), Vector3(side * hr * 0.75, hr * 0.95, 0), brass)
			var face := _part(torso, CylinderMesh.new(), Vector3(0, torso_h * 0.55, -H * 0.11), Kit.glow(Color(0.95, 0.9, 0.7), 1.2))
			var cm: CylinderMesh = face.mesh
			cm.top_radius = H * 0.09
			cm.bottom_radius = H * 0.09
			cm.height = H * 0.01
			face.rotation = Vector3(PI / 2, 0, 0)
		"king":
			var gold := Kit.glow(Color(1.0, 0.8, 0.35), 1.6)
			for i in 7:
				var a := TAU * i / 7.0
				var cmesh := CylinderMesh.new()
				cmesh.top_radius = 0.0
				cmesh.bottom_radius = hr * 0.16
				cmesh.height = hr * 0.8
				cmesh.radial_segments = 5
				_part(head, cmesh, Vector3(cos(a) * hr * 0.7, hr * 0.95, sin(a) * hr * 0.7), gold)
			var cape := _part(torso, BoxMesh.new(), Vector3(0, torso_h * 0.45, H * 0.12))
			var bm: BoxMesh = cape.mesh
			bm.size = Vector3(H * 0.36, torso_h * 1.25, H * 0.02)
			cape.rotation = Vector3(-0.15, 0, 0)
	# weak points (cores) on the back
	var star := Kit.star_mesh(H * 0.045, H * 0.012)
	var core_m := Kit.glow(Color(1.0, 0.82, 0.3), 3.5)
	var spots := [[head, Vector3(0, -hr * 0.55, hr * 0.95), 1]]
	if kind == "king":
		spots = [[arm_l, Vector3(0, H * 0.02, H * 0.06), 0], [arm_r, Vector3(0, H * 0.02, H * 0.06), 0], [head, Vector3(0, -hr * 0.55, hr * 0.95), 1]]
	for s in spots:
		var cn := MeshInstance3D.new()
		cn.mesh = star
		cn.material_override = core_m
		cn.position = s[1]
		(s[0] as Node3D).add_child(cn)
		var hp := int(info["hp"]) if s[2] == 1 or kind != "king" else 120
		cores.append({"node": cn, "hp": hp, "max": hp, "alive": true, "order": int(s[2])})
	_merge_parts()
	# hook / aim collider
	body = StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = H * 0.2
	cap.height = H
	cs.shape = cap
	cs.position = Vector3(0, H * 0.5, 0)
	body.add_child(cs)
	body.set_meta("giant", self)
	add_child(body)
	# danger bubble (top level so it stays where the attack lands)
	danger = MeshInstance3D.new()
	danger.top_level = true
	danger_mat = Kit.shader_mat(Kit.DANGER_SHADER, "danger")
	danger.material_override = danger_mat
	danger.visible = false
	add_child(danger)
	# ground fans: green = its back (where you can strike), red = its front (blocked)
	var zr := engage_r()
	var half := acos(-0.2)
	zone_back = _fan(-half, half, zr, Color(0.35, 1.0, 0.5))
	zone_front = _fan(half, TAU - half, zr, Color(1.0, 0.3, 0.3))
	# golden beam that marks an open nape from anywhere in the city
	beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.15
	bm.bottom_radius = 0.9
	bm.height = 70.0
	bm.radial_segments = 8
	bm.rings = 1
	bm.cap_top = false
	bm.cap_bottom = false
	beam.mesh = bm
	var beam_m := StandardMaterial3D.new()
	beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_m.albedo_color = Color(1.0, 0.8, 0.3, 0.55)
	beam.material_override = beam_m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level = true
	beam.visible = false
	add_child(beam)

func engage_r() -> float:
	return H * 0.9 + 14.0

## Flat ground fan from angle a0 to a1 (measured from the giant's back, +Z), fading inward.
func _fan(a0: float, a1: float, r1: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := H * 0.22
	var rb := r1 - 1.6
	var n := 28
	for i in n:
		var t0 := lerpf(a0, a1, float(i) / n)
		var t1 := lerpf(a0, a1, float(i + 1) / n)
		var d0 := Vector3(sin(t0), 0, cos(t0))
		var d1 := Vector3(sin(t1), 0, cos(t1))
		for band in [[r0, rb, 0.05, 0.22], [rb, r1, 0.6, 0.6]]:
			var ra: float = band[0]
			var rbb: float = band[1]
			var ca := Color(1, 1, 1, band[2])
			var cb := Color(1, 1, 1, band[3])
			st.set_color(ca); st.add_vertex(d0 * ra)
			st.set_color(cb); st.add_vertex(d0 * rbb)
			st.set_color(cb); st.add_vertex(d1 * rbb)
			st.set_color(ca); st.add_vertex(d0 * ra)
			st.set_color(cb); st.add_vertex(d1 * rbb)
			st.set_color(ca); st.add_vertex(d1 * ra)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.12, 0)
	mi.visible = false
	add_child(mi)
	return mi

## The nape core (the one on the head), if still alive.
func nape_core():
	for c in active_cores():
		if (c["node"] as Node3D).get_parent() == head:
			return c
	var ac := active_cores()
	return ac[0] if not ac.is_empty() else null

func _zone_tick(dt: float) -> void:
	var dead := state == "dead"
	var p: Vector3 = world.player.global_position
	var hd := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	var near: bool = not dead and world.player_alive() and hd < engage_r() + 45.0
	zone_back.visible = near
	zone_front.visible = near
	if near:
		var a := clampf(1.0 - (hd - engage_r()) / 45.0, 0.25, 1.0)
		var kneel := state == "kneel"
		var fm: StandardMaterial3D = zone_front.material_override
		fm.albedo_color = (Color(0.35, 1.0, 0.5) if kneel else Color(1.0, 0.3, 0.3)) * Color(1, 1, 1, a)
		var bm: StandardMaterial3D = zone_back.material_override
		var pulse := 1.0 + (0.35 * sin(Time.get_ticks_msec() * 0.012) if exposed else 0.0)
		bm.albedo_color = Color(0.35, 1.0, 0.5, a * pulse)
	var engaged: bool = world.player_alive() and hd < engage_r() + 6.0
	exposed = not dead and (state == "kneel" or (engaged and is_behind(p)))
	var nc = nape_core() if not dead else null
	beam.visible = exposed and nc != null
	if beam.visible:
		var cp := core_pos(nc)
		beam.global_position = cp + Vector3(0, 35.0, 0)
		var bmm: StandardMaterial3D = beam.material_override
		bmm.albedo_color.a = (0.7 if state == "kneel" else 0.45) + 0.15 * sin(Time.get_ticks_msec() * 0.015)
	for c in cores:
		if c["alive"]:
			var big := 1.0
			if exposed and c == nc:
				big = 1.9 if state == "kneel" else 1.5
			c["big"] = lerpf(float(c.get("big", 1.0)), big, 1.0 - exp(-8.0 * dt))

## Fold the many body parts on each moving piece into one mesh per material
## (hundreds of draw calls → a handful; matters a lot on phones).
func _merge_parts() -> void:
	var core_nodes := {}
	for c in cores:
		core_nodes[c["node"]] = true
	for node: Node3D in [leg_l, leg_r, torso, arm_l, arm_r, head]:
		var groups := {}
		for ch in node.get_children():
			if ch is MeshInstance3D and not core_nodes.has(ch) and ch.get_child_count() == 0:
				var m: Material = ch.material_override
				if not groups.has(m):
					groups[m] = []
				groups[m].append(ch)
		for m in groups.keys():
			var list: Array = groups[m]
			if list.size() < 2:
				continue
			var st := SurfaceTool.new()
			for mi: MeshInstance3D in list:
				st.append_from(mi.mesh, 0, mi.transform)
			var merged := MeshInstance3D.new()
			merged.mesh = st.commit()
			merged.material_override = m
			node.add_child(merged)
			for mi: MeshInstance3D in list:
				node.remove_child(mi)
				mi.free()

func is_dead() -> bool:
	return state == "dead"

func is_boss() -> bool:
	return kind == "king"

## Cores that can be struck right now (the king's neck opens after both shoulders break).
func active_cores() -> Array:
	var out := []
	var min_order := 99
	for c in cores:
		if c["alive"]:
			min_order = mini(min_order, int(c["order"]))
	for c in cores:
		if c["alive"] and int(c["order"]) == min_order:
			out.append(c)
	return out

func core_pos(c: Dictionary) -> Vector3:
	return (c["node"] as Node3D).global_position

func chest() -> Vector3:
	return global_position + Vector3(0, H * 0.62, 0)

## Returns "hit", "core" (one core broke) or "kill".
func hit_core(c: Dictionary, dmg: int) -> String:
	c["hp"] = int(c["hp"]) - dmg
	flash = 1.0
	if int(c["hp"]) > 0:
		return "hit"
	c["alive"] = false
	(c["node"] as Node3D).visible = false
	if active_cores().is_empty():
		_die()
		return "kill"
	if state == "windup":
		_cancel_attack()
	state = "stun"
	st_t = 1.2
	return "core"

func stun(t: float) -> void:
	if state == "dead":
		return
	_cancel_attack()
	state = "stun"
	st_t = t

func _cancel_attack() -> void:
	danger.visible = false

func _die() -> void:
	state = "dead"
	dead_t = 0.0
	danger.visible = false
	body.collision_layer = 0

func danger_left() -> float:
	return st_t if state == "windup" else 99.0

func tick(dt: float) -> void:
	_zone_tick(dt)
	flash = maxf(0.0, flash - dt * 4.0)
	mat.set_shader_parameter("flash", flash * 0.3)
	for c in cores:
		if c["alive"]:
			var n: Node3D = c["node"]
			n.rotate_object_local(Vector3.FORWARD, dt * 2.5)
			var k := (1.0 + 0.18 * sin(Time.get_ticks_msec() * 0.008)) * float(c.get("big", 1.0))
			n.scale = Vector3(k, k, k)
	if state == "dead":
		dead_t += dt
		rotation.x = minf(1.35, dead_t * dead_t * 0.9)
		position.y = -dead_t * 2.0
		mat.set_shader_parameter("dissolve", clampf((dead_t - 0.9) / 1.7, 0.0, 1.0))
		if dead_t > 1.1 and not fell_done:
			fell_done = true
			world.on_giant_fall(self)
		if dead_t > 2.6:
			queue_free()
		return
	var p: Vector3 = world.player.global_position
	var to_tower := Vector3(-global_position.x, 0, -global_position.z)
	var stop_r := 22.0 + H * 0.35
	attack_cd -= dt
	guard_cd -= dt
	ankle_cd -= dt
	match state:
		"walk", "tower":
			var hd := Vector2(p.x - global_position.x, p.z - global_position.z).length()
			var engaged: bool = world.player_alive() and hd < H * 0.9 + 14.0 and p.y < H * 1.5
			if engaged and can_guard and guard_cd <= 0.0 and _threat_behind(p):
				state = "guard"
				st_t = 1.1
				guard_cd = randf_range(5.0, 8.0)
			elif engaged and attack_cd <= 0.0 and hd < H * 0.8 + 8.0:
				_start_attack(p)
			elif engaged:
				# fighting stance: stop and turn to keep the weak point away from you
				state = "walk"
				var tp := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
				if tp.length() > 0.5:
					_face(tp.normalized(), dt, float(info["turn"]))
			elif to_tower.length() > stop_r:
				state = "walk"
				var dir := to_tower.normalized()
				if not _blocked_ahead(to_tower.length()):
					global_position += dir * speed * dt
					walk_ph += dt * speed * 0.55
				_face(dir, dt)
			else:
				state = "tower"
				_face(to_tower.normalized(), dt)
				tower_cd -= dt
				if tower_cd <= 0.0:
					tower_cd = 3.0
					strike_arm = arm_r
					st_t = 0.0
					world.on_tower_hit(self, int(info["tower"]))
		"windup":
			st_t -= dt
			if (attack_kind == "grab" and st_t > 0.28) or (track_target and st_t > 0.3):
				target_point = target_point.lerp(p + Vector3(0, 0.9, 0), 1.0 - exp(-6.0 * dt))
				danger.global_position = target_point
			var dir := Vector3(target_point.x - global_position.x, 0, target_point.z - global_position.z)
			if dir.length() > 0.5:
				_face(dir.normalized(), dt, float(info["turn"]) * 0.7)
			var fill := 1.0 - st_t / cur_windup
			danger_mat.set_shader_parameter("fill", fill)
			if st_t <= 0.0:
				state = "strike"
				st_t = 0.25
				world.on_giant_strike(self, target_point, danger_r, int(info["dmg"]), attack_kind)
				danger.visible = false
		"strike":
			st_t -= dt
			if st_t <= 0.0:
				state = "recover"
				st_t = 0.7
		"hold":
			pass
		"guard":
			st_t -= dt
			var tp2 := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
			if tp2.length() > 0.5:
				_face(tp2.normalized(), dt, float(info["turn"]) * 0.6)
			if st_t <= 0.0:
				state = "walk"
		"recover", "stun", "kneel":
			st_t -= dt
			if st_t <= 0.0:
				state = "walk"
	_animate(dt)

## Queue behind a giant further down the same avenue instead of walking into it.
func _blocked_ahead(my_r: float) -> bool:
	for o in world.giants:
		if o == self or not is_instance_valid(o) or o.is_dead():
			continue
		var orr := Vector2(o.global_position.x, o.global_position.z).length()
		if orr < my_r and global_position.distance_to(o.global_position) < (H + o.H) * 0.42:
			return true
	return false

## Someone is diving at the back of the neck: cover it (later waves).
func _threat_behind(p: Vector3) -> bool:
	for c in active_cores():
		var cp := core_pos(c)
		var d := p.distance_to(cp)
		if d < 22.0 and d > 7.0 and is_behind(p) and world.speed() > 14.0:
			return randf() < 0.04
	return false

## Demo: make the giant swing at the player right now.
func force_swipe(p: Vector3) -> void:
	if state == "dead":
		return
	force_kind = "swipe"
	_start_attack(p)
	track_target = true

func _start_attack(p: Vector3) -> void:
	warned = false
	track_target = false
	state = "windup"
	cur_windup = float(info["windup"]) * windup_k
	st_t = cur_windup
	attack_cd = randf_range(2.2, 3.4) * (0.8 if kind == "clock" else 1.0)
	danger_mat.set_shader_parameter("col", Color(1.0, 0.15, 0.2))
	var low: bool = p.y < 6.0
	var to_p := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var front: float = -global_basis.z.dot(to_p.normalized())
	var forced := force_kind
	force_kind = ""
	if forced == "" and front > 0.35 and to_p.length() < H * 0.6 + 7.0 and randf() < 0.55:
		attack_kind = "grab"
		cur_windup = maxf(0.6, cur_windup * 0.8)
		st_t = cur_windup
		target_point = p + Vector3(0, 0.9, 0)
		danger_r = clampf(H * 0.2, 3.5, 6.0)
		var gm := SphereMesh.new()
		gm.radius = danger_r
		gm.height = danger_r * 2.0
		gm.radial_segments = 20
		gm.rings = 10
		danger.mesh = gm
		danger.global_position = target_point
		danger_mat.set_shader_parameter("col", Color(1.0, 0.55, 0.1))
		var lp := to_local(target_point)
		strike_arm = arm_r if lp.x >= 0.0 else arm_l
	elif forced == "" and kind == "king" and low and randf() < 0.6:
		attack_kind = "stomp"
		target_point = Vector3(global_position.x, 0.0, global_position.z)
		danger_r = H * 0.6
		var cm := CylinderMesh.new()
		cm.top_radius = danger_r
		cm.bottom_radius = danger_r
		cm.height = 5.0
		cm.radial_segments = 32
		danger.mesh = cm
		danger.global_position = target_point + Vector3(0, 2.5, 0)
	else:
		attack_kind = "swipe"
		var vel: Vector3 = world.player.velocity
		target_point = p + vel * 0.3
		target_point.y = maxf(target_point.y, 1.0)
		danger_r = clampf(H * 0.3, 5.0, 9.0)
		var sm := SphereMesh.new()
		sm.radius = danger_r
		sm.height = danger_r * 2.0
		sm.radial_segments = 24
		sm.rings = 12
		danger.mesh = sm
		danger.global_position = target_point
		var local := to_local(target_point)
		strike_arm = arm_r if local.x >= 0.0 else arm_l
	danger.visible = true
	danger_mat.set_shader_parameter("fill", 0.0)

## Turns at a capped angular speed (rad/s), so a fast enough flier can get around behind.
func _face(dir: Vector3, dt: float, rate: float = 1.5) -> void:
	var want := atan2(-dir.x, -dir.z)
	rotation.y = rotate_toward(rotation.y, want, rate * dt)

## True when p is on the giant's back side (where the weak points are).
func is_behind(p: Vector3) -> bool:
	if state == "kneel":
		return true
	var to_p := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	if to_p.length() < 0.5:
		return true
	return global_basis.z.dot(to_p.normalized()) > -0.2

func ankle_pos(side: int) -> Vector3:
	var leg: Node3D = leg_l if side < 0 else leg_r
	return leg.to_global(Vector3(0, -leg_len + H * 0.05, 0))

## Slashing an ankle drops the giant to its knees: it can't turn or attack, and its nape is open.
func cut_ankle() -> bool:
	if state == "dead" or ankle_cd > 0.0 or state == "hold":
		return false
	_cancel_attack()
	state = "kneel"
	st_t = 3.4
	ankle_cd = 7.0
	flash = 1.0
	return true

func guarding() -> bool:
	return state == "guard"

func back_dir() -> Vector3:
	var b := global_basis.z
	b.y = 0
	return b.normalized()

func hand_pos() -> Vector3:
	var a: Node3D = strike_arm if strike_arm != null else arm_r
	return a.to_global(Vector3(0, -H * 0.42, 0))

func _animate(dt: float) -> void:
	var walking := state == "walk"
	var sw := sin(walk_ph) if walking else 0.0
	leg_l.rotation.x = lerpf(leg_l.rotation.x, sw * 0.5, 1.0 - exp(-8.0 * dt))
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -sw * 0.5, 1.0 - exp(-8.0 * dt))
	if state != "kneel":
		hips.position.y = H * 0.44 + absf(cos(walk_ph)) * H * 0.015 * (1.0 if walking else 0.0)
	torso.rotation.z = sin(walk_ph) * 0.04
	var t := Time.get_ticks_msec() * 0.001
	var idle_l := Vector3(-sw * 0.35, 0, -0.08 + sin(t * 1.3) * 0.03)
	var idle_r := Vector3(sw * 0.35, 0, 0.08 - sin(t * 1.3) * 0.03)
	var tl := idle_l
	var tr := idle_r
	match state:
		"windup":
			var raise := Vector3(-2.6, 0, 0)
			if attack_kind == "stomp":
				tl = Vector3(-2.8, 0, -0.3)
				tr = Vector3(-2.8, 0, 0.3)
				hips.position.y += H * 0.04 * (1.0 - st_t / cur_windup)
			elif strike_arm == arm_l:
				tl = raise + Vector3(0, 0, -0.5)
			else:
				tr = raise + Vector3(0, 0, 0.5)
		"strike":
			if attack_kind == "stomp":
				tl = Vector3(-0.3, 0, -0.4)
				tr = Vector3(-0.3, 0, 0.4)
				hips.position.y -= H * 0.03
			elif strike_arm == arm_l:
				tl = Vector3(-0.6, 0, 0.9)
			else:
				tr = Vector3(-0.6, 0, -0.9)
		"tower":
			var ph := fposmod(tower_cd, 3.0)
			if ph > 2.2:
				tr = Vector3(-2.4, 0, 0.3)
			elif ph > 1.8:
				tr = Vector3(-0.7, 0, -0.5)
		"hold":
			if strike_arm == arm_l:
				tl = Vector3(-1.5, 0, -0.3)
			else:
				tr = Vector3(-1.5, 0, 0.3)
		"guard":
			tl = Vector3(-3.0, 0, 0.9)
			tr = Vector3(-3.0, 0, -0.9)
		"kneel":
			hips.position.y = lerpf(hips.position.y, H * 0.44 - H * 0.2, 1.0 - exp(-10.0 * dt))
			torso.rotation.x = lerpf(torso.rotation.x, -0.85, 1.0 - exp(-6.0 * dt))
			head.rotation.x = lerpf(head.rotation.x, -0.6, 1.0 - exp(-6.0 * dt))
			tl = Vector3(-0.3, 0, -0.2)
			tr = Vector3(-0.3, 0, 0.2)
			leg_l.rotation.x = lerpf(leg_l.rotation.x, -1.2, 1.0 - exp(-10.0 * dt))
			leg_r.rotation.x = lerpf(leg_r.rotation.x, -1.2, 1.0 - exp(-10.0 * dt))
		"stun":
			tl = Vector3(0.4, 0, -0.7)
			tr = Vector3(0.4, 0, 0.7)
			torso.rotation.x = lerpf(torso.rotation.x, 0.35, 1.0 - exp(-6.0 * dt))
	if state != "stun" and state != "kneel":
		torso.rotation.x = lerpf(torso.rotation.x, 0.0, 1.0 - exp(-4.0 * dt))
	if state != "kneel":
		head.rotation.x = lerpf(head.rotation.x, 0.0, 1.0 - exp(-4.0 * dt))
	var k := 1.0 - exp(-(18.0 if state == "strike" else 7.0) * dt)
	arm_l.rotation = arm_l.rotation.lerp(tl, k)
	arm_r.rotation = arm_r.rotation.lerp(tr, k)
