extends SceneTree
## Fast logic checks for the 3D game (no rendering):
##   godot --headless --path . -s res://tests/unit3d.gd
const Perks = preload("res://src/proto3d/perks3d.gd")
const DreamWorld = preload("res://src/proto3d/world3d.gd")
const Giant3D = preload("res://src/proto3d/giant3d.gd")
const Story = preload("res://src/story/story_data.gd")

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
	# story data: every chapter is playable and every line has a known speaker
	for i in Story.CHAPTERS.size():
		var ch: Dictionary = Story.CHAPTERS[i]
		check(String(ch["hero"]) == "" or Story.HEROES.has(ch["hero"]), "chapter %d hero exists" % i)
		check((ch["waves"] as Array).size() >= 3, "chapter %d has at least 3 waves" % i)
		for wv in ch["waves"]:
			for grp in wv:
				check(Giant3D.KINDS.has(grp[0]) and int(grp[1]) > 0, "chapter %d spawns real giants" % i)
		for part in ["pre", "post"]:
			check((ch[part] as Array).size() >= 4, "chapter %d has a %s scene" % [i, part])
			for ln in ch[part]:
				var who := String(ln[0])
				check(who == "" or who == "@bg" or Story.CAST.has(who), "chapter %d speaker %s exists" % [i, who])
				check(String(ln[1]).length() <= 46, "chapter %d line fits the dialogue box: %s" % [i, ln[1]])
		for wi in ch["radio"].keys():
			check(int(wi) < (ch["waves"] as Array).size(), "chapter %d radio wave %d exists" % [i, wi])
			for ln in ch["radio"][wi]:
				check(Story.CAST.has(ln[0]), "chapter %d radio speaker exists" % i)
		for id in ch["unlock"]:
			check(Story.CAST.has(id), "chapter %d unlocks a real archive entry" % i)
	for id in Story.HEROES.keys():
		check(Story.CAST.has(id), "hero %s has a portrait and bio" % id)
	print("==== TESTS: %d passed, %d failed ====" % [passed, failed])
	quit(0 if failed == 0 else 1)
