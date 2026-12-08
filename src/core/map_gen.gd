extends RefCounted
## Seeded branching map generator. Same seed -> same map on every platform.

const Rng = preload("res://src/core/rng.gd")

const ROWS := 10         # rows 0..9, boss at row 10
const LANES := 4
const PATHS := 4

## Returns {rows: ROWS+1, nodes: {"r:c": {row,col,type,next:[col]}}, boss: "10:x"}
static func generate(seed_value: int) -> Dictionary:
	var rng = Rng.new(Rng.derive(seed_value, "map"))
	var nodes := {}
	var edges := {}  # row -> [[a,b]]
	var starts := [0, LANES - 1, rng.randi_range(0, LANES - 1), rng.randi_range(0, LANES - 1)]
	for p in PATHS:
		var lane: int = starts[p]
		_ensure(nodes, 0, lane)
		for r in range(0, ROWS - 1):
			var options := []
			for d in [-1, 0, 1]:
				var nl: int = lane + int(d)
				if nl < 0 or nl >= LANES:
					continue
				if _crosses(edges.get(r, []), lane, nl):
					continue
				options.append(nl)
			var nxt: int = lane if options.is_empty() else rng.pick(options)
			if not edges.has(r):
				edges[r] = []
			if not [lane, nxt] in edges[r]:
				edges[r].append([lane, nxt])
			_ensure(nodes, r + 1, nxt)
			var key := "%d:%d" % [r, lane]
			if not nxt in nodes[key]["next"]:
				nodes[key]["next"].append(nxt)
			lane = nxt
	# boss
	var boss_col := int(LANES / 2.0)
	nodes["%d:%d" % [ROWS, boss_col]] = {"row": ROWS, "col": boss_col, "type": "boss", "next": []}
	for key in nodes.keys():
		var n: Dictionary = nodes[key]
		if n["row"] == ROWS - 1:
			n["next"] = [boss_col]
	_assign_types(nodes, rng)
	return {"rows": ROWS + 1, "lanes": LANES, "nodes": nodes, "boss": "%d:%d" % [ROWS, boss_col]}

static func _ensure(nodes: Dictionary, r: int, c: int) -> void:
	var key := "%d:%d" % [r, c]
	if not nodes.has(key):
		nodes[key] = {"row": r, "col": c, "type": "battle", "next": []}

static func _crosses(row_edges: Array, a: int, b: int) -> bool:
	for e in row_edges:
		var c: int = e[0]
		var d: int = e[1]
		if (a < c and b > d) or (a > c and b < d):
			return true
	return false

static func _parents(nodes: Dictionary, key: String) -> Array:
	var n: Dictionary = nodes[key]
	var out := []
	for k in nodes.keys():
		var p: Dictionary = nodes[k]
		if p["row"] == n["row"] - 1 and n["col"] in p["next"]:
			out.append(p)
	return out

static func _assign_types(nodes: Dictionary, rng) -> void:
	var keys := nodes.keys()
	keys.sort_custom(func(a, b): return _row_of(a) < _row_of(b) or (_row_of(a) == _row_of(b) and a < b))
	for key in keys:
		var n: Dictionary = nodes[key]
		var r: int = n["row"]
		if r == ROWS:
			continue
		if r == 0:
			n["type"] = "battle"
			continue
		if r == ROWS - 1:
			n["type"] = "rest"
			continue
		var weights := {"battle": 44, "event": 24}
		if r >= 2:
			weights["shop"] = 9
			weights["special"] = 5
		if r >= 4:
			weights["elite"] = 11
			weights["rest"] = 10
		if r == ROWS - 2:
			weights.erase("rest")
		var t: String = "battle"
		for attempt in 8:
			t = rng.weighted(weights)
			var clash := false
			if t in ["elite", "rest", "shop", "special"]:
				for p in _parents(nodes, key):
					if p["type"] == t:
						clash = true
			if not clash:
				break
			t = "battle"
		n["type"] = t
	# guarantees: at least one shop and one elite
	for need in ["shop", "elite"]:
		var found := false
		for key in keys:
			if nodes[key]["type"] == need:
				found = true
		if not found:
			var candidates := []
			for key in keys:
				var rr: int = nodes[key]["row"]
				if nodes[key]["type"] == "battle" and rr >= 4 and rr <= ROWS - 2:
					candidates.append(key)
			if not candidates.is_empty():
				nodes[rng.pick(candidates)]["type"] = need

static func _row_of(key: String) -> int:
	return int(key.split(":")[0])
