class_name TurnManager
extends RefCounted

enum Phase { ROUND_START, PLAYER_ACTION, COMBAT, EFFECT_RESOLUTION, ENEMY_ADVANCE, ROUND_END, REWARD, FINISHED, BOSS_DUEL, CORE_DUEL }
signal phase_changed(phase: Phase)
signal round_started(round_number: int)
signal round_ended(round_number: int)
var round_number := 1
var phase: Phase = Phase.ROUND_START

func reset() -> void:
	round_number = 1
	set_phase(Phase.ROUND_START)

func set_phase(value: Phase) -> void:
	phase = value
	phase_changed.emit(phase)

func next_round() -> void:
	round_number += 1
	set_phase(Phase.ROUND_START)
	round_started.emit(round_number)
