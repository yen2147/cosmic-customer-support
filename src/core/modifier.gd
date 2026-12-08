extends RefCounted
## Base class for every battle-rule modifier: Reality Rewrite rules and Relics.
## The battle engine calls these hooks; subclasses override only what they need.
## Keeps rule logic out of the battle script so new rules are added as new classes.

var id: String = ""
var kind: String = ""  # "rewrite" | "relic"
var counter: int = 0   # free per-battle counter for subclasses (shown in UI if > 0 and show_counter)
var show_counter: bool = false

func card_cost(_b, _card: Dictionary, _def: Dictionary, cost: int) -> int:
	return cost

func outgoing_damage(_b, _def: Dictionary, amount: int) -> int:
	return amount

func incoming_damage(_b, amount: int) -> int:
	return amount

func draw_bonus(_b) -> int:
	return 0

func energy_bonus(_b) -> int:
	return 0

func block_retain(_b) -> float:
	return 0.0

func device_multiplier(_b) -> int:
	return 1

func combo_shift(_b) -> int:
	return 0

func rewrite_choice_bonus() -> int:
	return 0

func replay_first_card(_b) -> bool:
	return false

func on_battle_start(_b) -> void:
	pass

func on_turn_start(_b) -> void:
	pass

func on_turn_end(_b) -> void:
	pass

func on_card_played(_b, _card: Dictionary, _def: Dictionary) -> void:
	pass

func on_block_gained(_b, _amount: int, _def) -> void:
	pass

func on_glitch_gained(_b, _amount: int) -> void:
	pass

func on_status_applied(_b, _target: Dictionary, _status: String, _amount: int) -> void:
	pass

func on_shuffle(_b) -> void:
	pass

func on_rewrite(_b) -> void:
	pass
