extends RefCounted
## Deterministic RNG wrapper. Never use the global RNG or Array.shuffle() in game logic:
## both are unseeded. Every random choice goes through an instance of this class.

var _r := RandomNumberGenerator.new()

func _init(seed_value: int = 0) -> void:
	_r.seed = seed_value

static func derive(base_seed: int, tag: String) -> int:
	# Stable across platforms: String.hash() is deterministic.
	return absi(("%d:%s" % [base_seed, tag]).hash())

func randi_range(a: int, b: int) -> int:
	return _r.randi_range(a, b)

func randf() -> float:
	return _r.randf()

func chance(p: float) -> bool:
	return _r.randf() < p

func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[_r.randi_range(0, arr.size() - 1)]

func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _r.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## n distinct elements (order randomized).
func sample(arr: Array, n: int) -> Array:
	var copy := arr.duplicate()
	shuffle(copy)
	return copy.slice(0, mini(n, copy.size()))

## weights: {key: weight}. Keys are iterated sorted for determinism.
func weighted(weights: Dictionary):
	var keys := weights.keys()
	keys.sort()
	var total := 0.0
	for k in keys:
		total += float(weights[k])
	if total <= 0.0:
		return pick(keys)
	var roll := _r.randf() * total
	for k in keys:
		roll -= float(weights[k])
		if roll < 0.0:
			return k
	return keys[keys.size() - 1]
