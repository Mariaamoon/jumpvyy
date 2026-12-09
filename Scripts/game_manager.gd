extends Node

signal score_changed(score: int)
signal death_counted(deaths: int)
signal game_won
signal game_reset

const WIN_SCORE := 10000

var score: int = 0
var death_count: int = 0
var force_base_speed: bool = false
var is_won: bool = false

func add_score(points: int) -> void:
	if is_won:
		return
	score += points
	emit_signal("score_changed", score)
	check_win()

func check_win() -> void:
	if not is_won and score >= WIN_SCORE:
		is_won = true
		emit_signal("game_won")

func register_death() -> void:
	death_count += 1
	emit_signal("death_counted", death_count)
	
	score = 0
	if death_count >= 3:
		death_count = 0
		force_base_speed = true
	
	emit_signal("score_changed", score)

func reset_all() -> void:
	score = 0
	death_count = 0
	force_base_speed = false
	is_won = false
	emit_signal("game_reset")
	emit_signal("score_changed", score)
