
extends Node3D

@export var jump_obstacle: PackedScene
@export var slide_obstacle: PackedScene
@export var block_obstacle: PackedScene

@export var jump_note: AudioStream = preload("res://assets/snare.wav")
@export var slide_note: AudioStream = preload("res://assets/hi-hat.wav")
@export var block_note: AudioStream = preload("res://assets/kick.wav")

@export var cue_lead_distance: float = 3.0
@export var perfect_window: float = 0.08
@export var good_window: float = 0.16
@export var bad_window: float = 0.30

@export var spawn_distance: float = 55.0
@export var min_obstacle_distance: float = 10.0
@export var base_spawn_interval: float = 10.0
@export var base_speed: float = 12.0

@export var difficulty_start_time: float = 0.0
@export var difficulty_end_time: float = 40.0

@export var speed_increase: float = 0.2
@export var interval_decrease: float = 0.3
@export var max_speed: float = 22.0
@export var min_spawn_interval: float = 0.4
@export var start_in_hard_mode: bool = false

@export var pass_points: int = 100
@export var perfect_points: int = 100
@export var good_points: int = 50
@export var bad_points: int = 20


var player_z: float = 5.0
var player_lane_index: int = 1

var current_pattern_id: int = 0
var scored_patterns: Dictionary = {}

var spawn_timer: float = 0.0
var elapsed_time: float = 0.0

var move_speed: float
var spawn_interval: float

var obstacles: Array[Node3D] = []
var timing_cues: Array[Dictionary] = []


var lanes = [-2.0, 0.0, 2.0]
var pattern_bag: Array[int] = []



func _ready() -> void:
	randomize()
	move_speed = base_speed
	spawn_interval = base_spawn_interval
	var force_base := false
	if GameManager:
		force_base = GameManager.force_base_speed
		GameManager.score_changed.connect(_on_game_score_changed)
	if start_in_hard_mode and not force_base:
		elapsed_time = difficulty_end_time
	if force_base and GameManager:
		GameManager.force_base_speed = false
	update_difficulty()
	spawn_pattern()
	_on_game_score_changed(GameManager.score if GameManager else 0)

func _on_game_score_changed(value: int) -> void:
	var ui = _find_ui_manager()
	if ui and ui.has_method("show_score"):
		ui.show_score(value)

func _find_ui_manager() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var root := tree.root
	var direct := root.get_node_or_null("UIManager")
	if direct:
		return direct
	if tree.current_scene:
		for node in tree.current_scene.find_children("*", "CanvasLayer", true, false):
			if node.has_method("show_judgement"):
				return node
	return null

func _show_judgement(message: String, color: Color) -> void:
	var ui := _find_ui_manager()
	if ui and ui.has_method("show_judgement"):
		ui.show_judgement(message, color)


func _process(delta):
	elapsed_time += delta

	update_difficulty()

	spawn_timer += delta

	if spawn_timer >= spawn_interval and can_spawn():
		spawn_pattern()
		spawn_timer = 0.0

	move_obstacles(delta)
	move_timing_cues(delta)


func update_difficulty():

	var difficulty_time = clamp(
		elapsed_time - difficulty_start_time,
		0.0,
		difficulty_end_time - difficulty_start_time
	)

	move_speed = min(
		base_speed + difficulty_time * speed_increase,
		max_speed
	)

	spawn_interval = max(
		base_spawn_interval - difficulty_time * interval_decrease,
		min_spawn_interval
	)


func get_speed_multiplier() -> float:
	return move_speed / base_speed


func can_spawn() -> bool:

	var min_spawn_z = -spawn_distance + min_obstacle_distance

	for obstacle in obstacles:

		if not is_instance_valid(obstacle):
			continue

		if obstacle.position.z < min_spawn_z:
			return false

	return true


func get_next_pattern() -> int:

	if pattern_bag.is_empty():
		pattern_bag = [0, 1, 2]
		pattern_bag.shuffle()

	return pattern_bag.pop_back()


func spawn_pattern():

	current_pattern_id += 1

	var pattern_type = get_next_pattern()

	match pattern_type:

		0:
			for lane in lanes:
				create_obstacle(jump_obstacle, lane)

			create_timing_cue(
				"up",
				Color(1.0, 1.0, 0.0)
			)

		1:
			for lane in lanes:
				create_obstacle(slide_obstacle, lane)

			create_timing_cue(
				"down",
				Color(0.0, 1.0, 1.0)
			)

		2:
			var empty_lane = randi_range(0, 2)

			for i in range(3):
				if i != empty_lane:
					create_obstacle(block_obstacle, lanes[i])

			create_timing_cue(
				"side",
				Color(1.0, 0.0, 0.0),
				empty_lane
			)


func create_obstacle(scene: PackedScene, lane_x: float):

	if scene == null:
		return

	var obstacle = scene.instantiate() as Node3D

	if obstacle == null:
		return

	add_child(obstacle)

	obstacle.position = Vector3(
		lane_x,
		0.0,
		-spawn_distance
	)

	obstacles.append(obstacle)

	obstacle.set_meta("pattern_id", current_pattern_id)


func create_timing_cue(
	expected_action: String,
	beat_color: Color,
	expected_lane: int = -1
) -> void:

	var marker := MeshInstance3D.new()

	var bar := BoxMesh.new()
	bar.size = Vector3(5.2, 0.06, 0.16)

	marker.mesh = bar

	marker.position = Vector3(
		0.0,
		0.04,
		-spawn_distance + cue_lead_distance
	)

	var material := StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.albedo_color = beat_color
	material.emission = beat_color
	material.emission_energy_multiplier = 0.8

	marker.material_override = material

	add_child(marker)

	timing_cues.append({
		"marker": marker,
		"action": expected_action,
		"material": material,
		"color": beat_color,
		"expected_lane": expected_lane
	})


func move_timing_cues(delta: float) -> void:

	for cue in timing_cues.duplicate():

		var marker: MeshInstance3D = cue.marker

		if not is_instance_valid(marker):
			timing_cues.erase(cue)
			continue

		marker.position.z += move_speed * delta

		var seconds_from_target: float = marker.position.z / move_speed

		var glow := 0.8

		if abs(seconds_from_target) <= perfect_window:
			glow = 3.0
		elif abs(seconds_from_target) <= good_window:
			glow = 2.0
		elif abs(seconds_from_target) <= bad_window:
			glow = 1.3

		cue.material.emission_energy_multiplier = glow

		if seconds_from_target > bad_window:
			timing_cues.erase(cue)
			marker.queue_free()


func register_player_action(action: String) -> void:

	var note: AudioStream
	var sound_name: String

	match action:

		"up":
			note = jump_note
			sound_name = "snare"

		"down":
			note = slide_note
			sound_name = "hi_hat"

		_:
			note = block_note
			sound_name = "kick"

	var quality := "miss"
	var judgement := ""
	var judgement_color := Color.WHITE

	var best_cue: Dictionary = {}
	var best_error := INF

	for cue in timing_cues:

		var marker: MeshInstance3D = cue.marker

		if not is_instance_valid(marker):
			continue

		var error_seconds: float = marker.position.z / move_speed

		if abs(error_seconds) < best_error:
			best_error = abs(error_seconds)
			best_cue = cue

	if not best_cue.is_empty() and best_error <= bad_window:

		var marker: MeshInstance3D = best_cue.marker

		var signed_error: float = marker.position.z / move_speed

		var expected_action: String = best_cue.action
		var expected_lane: int = int(best_cue.expected_lane)

		var action_matches := expected_action == action

		if expected_action == "side":
			action_matches = (
				(action == "left" or action == "right")
				and player_lane_index == expected_lane
			)

		if action_matches:

			if best_error <= perfect_window:

				quality = "perfect"
				judgement = "PERFECT"
				judgement_color = Color(0.2, 1.0, 0.35)

				add_score(perfect_points)

			elif best_error <= good_window:

				quality = "good"
				judgement = "GOOD"
				judgement_color = Color(1.0, 0.85, 0.15)

				add_score(good_points)

			else:

				quality = "bad"
				add_score(bad_points)

		timing_cues.erase(best_cue)
		marker.queue_free()

	AudioManager.play_sound(note, sound_name, quality)
	if not judgement.is_empty():
		_show_judgement(judgement, judgement_color)




func move_obstacles(delta):

	for obstacle in obstacles.duplicate():

		if not is_instance_valid(obstacle):
			obstacles.erase(obstacle)
			continue

		obstacle.position.z += move_speed * delta

		var id: int = obstacle.get_meta("pattern_id", -1)

		if (
			id != -1
			and not scored_patterns.has(id)
			and obstacle.global_position.z > player_z + 1.0
		):
			scored_patterns[id] = true
			add_score(pass_points)

		if obstacle.position.z > 8.0:
			obstacles.erase(obstacle)
			obstacle.queue_free()


func add_score(amount: int) -> void:
	if GameManager:
		GameManager.add_score(amount)

func handle_player_death() -> void:
	if GameManager:
		GameManager.register_death()
