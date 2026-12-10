extends SceneTree
## Fast logic checks for the 3D game (no rendering):
##   godot --headless --path . -s res://tests/unit3d.gd
const Perks = preload("res://src/proto3d/perks3d.gd")
const DreamWorld = preload("res://src/proto3d/world3d.gd")
const Giant3D = preload("res://src/proto3d/giant3d.gd")

var passed := 0
var failed := 0

func check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	# sigil draft
	for i in 200:
		var r := Perks.roll({}, 3, rng)
		check(r.size() == 3 and r[0] != r[1] and r[1] != r[2] and r[0] != r[2], "draft offers 3 different sigils")
	var full := {}
	for id in Perks.LIST.keys():
		full[id] = int(Perks.LIST[id]["max"])
	check(Perks.roll(full, 3, rng).is_empty(), "maxed sigils are never offered")
	full.erase("blade")
	check(Perks.roll(full, 3, rng) == ["blade"], "only non-maxed sigils are offered")
	for id in Perks.LIST.keys():
		var p: Dictionary = Perks.LIST[id]
		check(String(p["name"]) != "" and String(p["desc"]) != "" and int(p["max"]) >= 1, "sigil %s is complete" % id)
	# avenues: the giants' walkways are free of buildings
	for a in DreamWorld.avenue_angles():
		for d in [60.0, 120.0, 200.0]:
			var p: Vector2 = Vector2(cos(a), sin(a)) * d
			check(DreamWorld.avenue_dist(p) < 0.01, "avenue centre line is on an avenue")
	check(DreamWorld.avenue_dist(Vector2(cos(DreamWorld.AVENUE_A0 + 0.63), sin(DreamWorld.AVENUE_A0 + 0.63)) * 150.0) > 60.0, "between avenues is far from them")
	check(DreamWorld.avenue_dist(Vector2(-55, -25)) < DreamWorld.AVENUE_HALF, "the demo giant stands on an avenue")
	# upgrades price table
	for id in DreamWorld.UPGRADES.keys():
		var u: Dictionary = DreamWorld.UPGRADES[id]
		check((u["cost"] as Array).size() == int(u["max"]), "upgrade %s has a price per level" % id)
	print("==== TESTS: %d passed, %d failed ====" % [passed, failed])
	quit(0 if failed == 0 else 1)
