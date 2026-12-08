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
@export var min_obstacle_distance: float = 10
@export var base_spawn_interval: float = 10
@export var base_speed: float = 12.0

@export var difficulty_start_time: float = 0
@export var difficulty_end_time: float = 40

@export var speed_increase: float = 0.2
@export var interval_decrease: float = 0.3
@export var max_speed: float = 22.0
@export var min_spawn_interval: float = 0.4
@export var start_in_hard_mode: bool = false
@export var pass_points: int = 100
@export var perfect_points: int = 100
@export var good_points: int = 50
@export var bad_points: int = 20

var score: int = 0
var score_label: Label
var player_z: float = 5.0           
var current_pattern_id: int = 0
var scored_patterns: Dictionary = {}
var spawn_timer: float = 0.0
var elapsed_time: float = 0.0

var move_speed: float
var spawn_interval: float

var obstacles: Array[Node3D] = []
var timing_cues: Array[Dictionary] = []
var judgement_label: Label
var judgement_time_left: float = 0.0

var lanes = [-2.0, 0.0, 2.0]

var pattern_bag: Array[int] = []


func _ready():
	randomize()
	create_score_label()

	move_speed = base_speed
	spawn_interval = base_spawn_interval

	if start_in_hard_mode:
		elapsed_time = difficulty_end_time

	update_difficulty()
	create_judgement_label()
	spawn_pattern()


func _process(delta):
	elapsed_time += delta

	update_difficulty()

	spawn_timer += delta

	if spawn_timer >= spawn_interval and can_spawn():
		spawn_pattern()
		spawn_timer = 0.0

	move_obstacles(delta)
	move_timing_cues(delta)

	if judgement_time_left > 0.0:
		judgement_time_left -= delta
		if judgement_time_left <= 0.0:
			judgement_label.visible = false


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
			create_timing_cue("up", Color(1.0, 1.0, 0.0))

		1:
			for lane in lanes:
				create_obstacle(slide_obstacle, lane)
			create_timing_cue("down", Color(0.0, 1.0, 1.0))

		2:
			var empty_lane = randi_range(0, 2)

			for i in range(3):
				if i != empty_lane:
					create_obstacle(block_obstacle, lanes[i])
			create_timing_cue("side", Color(1.0, 0.0, 0.0))


func create_obstacle(scene: PackedScene, lane_x: float):

	if scene == null:
		return

	var obstacle = scene.instantiate() as Node3D

	if obstacle == null:
		return

	add_child(obstacle)

	obstacle.position = Vector3(
		lane_x,
		0,
		-spawn_distance
	)

	obstacles.append(obstacle)
	obstacle.set_meta("pattern_id", current_pattern_id)


func create_timing_cue(expected_action: String, beat_color: Color) -> void:
	var marker := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(5.2, 0.06, 0.16)
	marker.mesh = bar
	marker.position = Vector3(0.0, 0.04, -spawn_distance + cue_lead_distance)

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
			show_judgement("MISS", Color(1.0, 0.25, 0.25))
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
	var judgement := "OFF BEAT"
	var judgement_color := Color(1.0, 0.25, 0.25)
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
		var action_matches := expected_action == action
		if expected_action == "side":
			action_matches = action == "left" or action == "right"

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
				judgement = "EARLY" if signed_error < 0.0 else "LATE"
				judgement_color = Color(1.0, 0.45, 0.15)
				add_score(bad_points)
		else:
			judgement = "WRONG MOVE"

		timing_cues.erase(best_cue)
		marker.queue_free()
	else:
		show_judgement(judgement, judgement_color)

	AudioManager.play_sound(note, sound_name, quality)
	show_judgement(judgement, judgement_color)


func create_judgement_label() -> void:
	var layer := CanvasLayer.new()
	judgement_label = Label.new()
	judgement_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	judgement_label.offset_left = -180.0
	judgement_label.offset_top = 90.0
	judgement_label.offset_right = 180.0
	judgement_label.offset_bottom = 145.0
	judgement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	judgement_label.add_theme_font_size_override("font_size", 34)
	judgement_label.add_theme_color_override("font_color", Color.WHITE)
	judgement_label.add_theme_color_override("font_outline_color", Color.BLACK)
	judgement_label.add_theme_constant_override("outline_size", 5)
	judgement_label.visible = false
	layer.add_child(judgement_label)
	add_child(layer)


func show_judgement(message: String, color: Color) -> void:
	judgement_label.text = message
	judgement_label.add_theme_color_override("font_color", color)
	judgement_label.visible = true
	judgement_time_left = 0.65


func move_obstacles(delta):

	for obstacle in obstacles.duplicate():

		if not is_instance_valid(obstacle):
			obstacles.erase(obstacle)
			continue

		obstacle.position.z += move_speed * delta
		var id: int = obstacle.get_meta("pattern_id", -1)
		if id != -1 and not scored_patterns.has(id) and obstacle.global_position.z > player_z + 1.0:
			scored_patterns[id] = true
			add_score(pass_points)
		if obstacle.position.z > 8.0:
			obstacles.erase(obstacle)
			obstacle.queue_free()

func create_score_label() -> void:
	var layer := CanvasLayer.new()
	score_label = Label.new()
	score_label.position = Vector2(30, 20)
	score_label.text = "Score: 0"
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	score_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(score_label)
	add_child(layer)


func add_score(amount: int) -> void:
	score += amount
	score_label.text = "Score: " + str(score)


func reset_score() -> void:
	score = 0
	score_label.text = "Score: 0"
