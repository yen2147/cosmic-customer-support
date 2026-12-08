extends RefCounted
## A simulated player for balance tests. `think` = seconds per tap (a human manages ~0.35–0.6),
## `err` = chance a tap hits a wrong button. Selecting another customer costs a tap too.

const Rng = preload("res://src/core/rng.gd")

static func play(sh, think: float = 0.45, err: float = 0.06, seed_value: int = 7) -> Dictionary:
	var r := Rng.new(seed_value)
	var wait := think
	var guard := 0
	while sh.phase != "done" and guard < 200000:
		guard += 1
		if sh.phase == "rewrite":
			sh.choose_rewrite(_pick_rule(sh.rewrite_choices))
			continue
		sh.tick(0.05)
		wait -= 0.05
		if wait > 0.0:
			continue
		wait = think * (0.8 + 0.4 * r.randf())
		_act(sh, r, err)
	sh.events.clear()
	return sh.result

static func _pick_rule(choices: Array) -> String:
	for want in ["mass_resolve", "double_pay", "auto_reply", "freeze", "calm", "wild_stamp"]:
		if choices.has(want):
			return want
	return String(choices[0])

static func _ready_need(sh, c: Dictionary) -> String:
	var needs: Array = c["needs"]
	if needs.is_empty():
		return ""
	if c["ordered"]:
		return String(needs[0]) if sh.tool_ready(String(needs[0])) else ""
	for n in needs:
		if sh.tool_ready(String(n)):
			return String(n)
	return ""

static func _act(sh, r: Rng, err: float) -> void:
	var cs: Array = sh.customers()
	if cs.is_empty():
		return
	# Emergencies: someone about to explode.
	for c in cs:
		if sh.patience_frac(c) < 0.18:
			if _ready_need(sh, c) == "" or c["needs"].size() > 1:
				if sh.tool_ready("coffee") and not c["vip"]:
					if int(c["uid"]) != sh.selected:
						sh.select(int(c["uid"]))
						return
					sh.use_tool("coffee")
					return
				if sh.tool_ready("transfer") and not c["vip"] and not c["needs"].has("transfer"):
					if int(c["uid"]) != sh.selected:
						sh.select(int(c["uid"]))
						return
					sh.use_tool("transfer")
					return
	var cur = sh.find(sh.selected)
	if cur == null or _ready_need(sh, cur) == "":
		# Switch to the most urgent customer we can actually serve.
		var best = null
		for c in cs:
			if _ready_need(sh, c) != "" and (best == null or sh.patience_frac(c) < sh.patience_frac(best)):
				best = c
		if best == null:
			return
		sh.select(int(best["uid"]))
		return
	var tool := _ready_need(sh, cur)
	if r.chance(err):
		tool = "form" if tool == "stamp" else "stamp"
	sh.use_tool(tool)
