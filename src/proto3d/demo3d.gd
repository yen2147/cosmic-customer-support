extends RefCounted
## Watch-me demo for the 3D prototype: the game plays one giant by itself and stops time at
## every key move with a big caption (fly, dodge, ankle cut, bullet time, perfect slash).

var w = null
var stage := "intro"          # intro | travel | dodge | ankle | nape | end
var t := 0.0
var stage_t := 0.0
var caption := ""
var sub := ""
var cap_t := 0.0
var step := 0
var giant = null
var _cool := 0
var _stall := 0
var _yaw := 0.0
var _pitch := 0.0
var _seen := {}
var finished := false

func _init(world) -> void:
	w = world

func say(n: int, text: String, s: String = "", slow: bool = true) -> void:
	step = n
	caption = text
	sub = s
	cap_t = 0.0
	if slow:
		w._slowmo(0.22, 1700)

func on_event(e: String) -> void:
	if _seen.has(e):
		return
	_seen[e] = true
	match e:
		"hook":
			say(1, "按住「飛」", "月光絲會射向畫面中央的準心，把你拉過去")
		"warn":
			say(2, "畫面變慢、變紅 ＝ 攻擊要打到你了！", "這時按「閃避」", false)
		"perfect_dodge":
			say(2, "完美閃避！", "巨夢暈眩了，趁現在反擊")
		"ankle":
			say(3, "砍腳踝 → 巨夢跪下", "飛到腳邊「放開」，牠就會跪下、露出後頸")
		"focus":
			say(4, "從背後衝向金色夢核 → 子彈時間", "外圈慢慢縮小……等它變綠", false)
		"strike":
			say(5, "外圈變綠時「放開」＝ 完美斬擊！", "")
		"kill":
			stage = "end"
			stage_t = 0.0

func tick(dt: float) -> void:
	var real_dt := dt / maxf(Engine.time_scale, 0.04)
	t += real_dt
	stage_t += real_dt
	cap_t += real_dt
	w.player.hp = 100.0
	w.tower_hp = 100.0
	w.inp["move"] = Vector2.ZERO
	w.inp["hook"] = false
	if giant == null or not is_instance_valid(giant):
		giant = null
	var p = w.player
	var pp: Vector3 = p.global_position + Vector3(0, 0.9, 0)
	match stage:
		"intro":
			if stage_t < 0.1:
				say(0, "示範：先看我打一隻！", "隨時可以按「跳過」", false)
			if giant != null:
				_look(giant.chest())
			if stage_t > 2.6:
				stage = "travel"
				stage_t = 0.0
		"travel":
			if giant == null:
				return
			var d := pp.distance_to(giant.chest())
			if d > 70.0:
				_travel(giant.chest())
			else:
				_look(giant.ankle_pos(1) + Vector3(0, giant.H * 0.15, 0))
				w.inp["hook"] = true
			if d < 34.0:
				stage = "dodge"
				stage_t = 0.0
		"dodge":
			if giant == null:
				return
			_look(giant.chest())
			if stage_t > 0.3 and stage_t < 0.4 and not _seen.has("warn") and giant.state != "windup":
				giant.force_swipe(p.global_position)
			# hang in the air near it so the swing is easy to see
			w.inp["hook"] = p.hooked and p.anchor.distance_to(p.hand()) > 14.0
			if not p.hooked and stage_t < 0.4:
				w.inp["hook"] = true
			if _seen.has("perfect_dodge") and stage_t > 1.5 or stage_t > 7.0:
				stage = "ankle"
				stage_t = 0.0
		"ankle":
			if giant == null:
				return
			if giant.state == "kneel" or stage_t > 9.0:
				stage = "nape"
				stage_t = 0.0
				return
			var best := Vector3.ZERO
			var bd := INF
			for side: int in [-1, 1]:
				var ap: Vector3 = giant.ankle_pos(side)
				if pp.distance_to(ap) < bd:
					bd = pp.distance_to(ap)
					best = ap
			_look(best + Vector3(0, 0.5, 0))
			w.inp["hook"] = true
			if bd < 4.5 and w.speed() > 15.0:
				_cool = 6
		"nape":
			if giant == null:
				return
			if w.lock_core == null:
				return
			var core: Vector3 = giant.core_pos(w.lock_core)
			_look(core)
			w.inp["hook"] = true
			if p.hooked and p.anchor_node == null and w.aim_core:
				w.inp["hook"] = false
			if w.strike_zone == "perfect":
				_cool = 6
		"end":
			if stage_t > 2.4 and step != 6:
				say(6, "換你了！", "記住：按住飛、放開斬、畫面變紅就閃避", false)
			if stage_t > 5.6:
				finished = true
	# dodge exactly when the slow-down shows (the move we want the player to copy)
	if w.danger_on > 0.5:
		for g in w.alive_giants():
			if g.state == "windup" and g.st_t < 0.28:
				w.inp["dash"] = true
	if p.hooked and p.anchor_node == null and p.anchor.distance_to(p.hand()) < 7.0 and w.speed() < 25.0:
		_stall += 1
		if _stall > 40:
			_stall = 0
			_cool = 4
	else:
		_stall = 0
	if _cool > 0:
		_cool -= 1
		w.inp["hook"] = false
	if t > 75.0:
		finished = true

## Smooth camera turn toward a point (so the demo is easy to follow).
func _look(target: Vector3) -> void:
	var pivot: Vector3 = w.player.global_position + Vector3(0, 1.6, 0)
	var d := (target - pivot).normalized()
	var ty := atan2(-d.x, -d.z)
	var tp := clampf(asin(clampf(d.y, -1.0, 1.0)), -1.25, 1.2)
	w.yaw = lerp_angle(w.yaw, ty, 0.25)
	w.pitch = lerpf(w.pitch, tp, 0.25)

func _travel(goal: Vector3) -> void:
	var p = w.player
	w.inp["hook"] = true
	if p.hooked and p.anchor.distance_to(p.global_position) > 12.0:
		return
	var hand: Vector3 = p.hand()
	var tdir := Vector3(goal.x - hand.x, 0, goal.z - hand.z).normalized()
	for elev: float in [0.3, 0.5, 0.15, 0.8]:
		for off: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
			var dir := (tdir.rotated(Vector3.UP, off) + Vector3.UP * elev).normalized()
			var h: Dictionary = w._ray_len(hand, dir, 85.0, 1)
			if not h.is_empty() and hand.distance_to(h["position"]) > 18.0 and (h["position"] as Vector3).y > 3.0:
				w.aim_at(h["position"])
				if p.hooked:
					w.inp["hook"] = false
				return
	_look(goal + Vector3(0, 30, 0))
