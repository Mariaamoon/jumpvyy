
extends Node3D

signal crashed

@export var spawner: Node3D

@export var radius: float = 0.5
@export var ground_y: float = 0.0

@export var lanes: Array[float] = [-2.0, 0.0, 2.0]

@export var lane_change_speed: float = 15.0
@export var jump_force: float = 9.0
@export var gravity: float = 25.0

@export var restart_delay: float = 1.5
@export var slide_time: float = 0.5

@export var squash_y: float = 0.4
@export var squash_xz: float = 1.3
@export var squash_speed: float = 20.0

@export var slam_speed: float = 18.0

@export var jump_speed_factor: float = 1.0
@export var gravity_speed_factor: float = 1.0

@export var max_hp: int = 3
@export var invincible_time: float = 1.5

var hp: int = 3
var invincible_left: float = 0.0

var hp_label: Label

var lane_index: int = 1
var velocity_y: float = 0.0

var dead: bool = false

var slide_left: float = 0.0
var grounded: bool = true

var base_scale: Vector3

const HIT_NOTE: AudioStream = preload("res://assets/hit.wav")


func _ready():

	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("move_jump", KEY_W)
	_add_key("move_down", KEY_S)

	base_scale = scale

	if spawner == null:
		spawner = find_spawner()

	if is_instance_valid(spawner):
		spawner.player_z = global_position.z
		spawner.player_lane_index = lane_index

	hp = max_hp

	update_hp_label.call_deferred()

	position = Vector3(
		lanes[lane_index],
		ground_y + radius,
		position.z
	)


func _process(delta):

	if dead:
		return

	if invincible_left > 0.0:

		invincible_left -= delta

		visible = int(invincible_left * 10) % 2 == 0

		if invincible_left <= 0.0:
			visible = true

	var speed_multiplier = 1.0

	if is_instance_valid(spawner):
		speed_multiplier = spawner.get_speed_multiplier()

	var current_lane_speed = lane_change_speed * speed_multiplier

	var current_jump_force = jump_force * speed_multiplier

	var current_gravity = gravity * speed_multiplier * speed_multiplier

	var current_slam_speed = slam_speed * speed_multiplier

	if Input.is_action_just_pressed("move_left"):

		var previous_lane = lane_index

		lane_index = max(lane_index - 1, 0)

		if lane_index != previous_lane:
			register_movement("left")

	if Input.is_action_just_pressed("move_right"):

		var previous_lane = lane_index

		lane_index = min(lane_index + 1, lanes.size() - 1)

		if lane_index != previous_lane:
			register_movement("right")

	position.x = move_toward(
		position.x,
		lanes[lane_index],
		current_lane_speed * delta
	)

	if Input.is_action_just_pressed("move_down"):

		slide_left = slide_time

		register_movement("down")

		if not grounded:
			velocity_y = -current_slam_speed

	slide_left = max(
		slide_left - delta * speed_multiplier,
		0.0
	)

	var sliding = slide_left > 0.0

	var target = base_scale * (
		Vector3(squash_xz, squash_y, squash_xz)
		if sliding else Vector3.ONE
	)

	scale = scale.lerp(
		target,
		clamp(squash_speed * delta * speed_multiplier, 0.0, 1.0)
	)

	var floor_y = ground_y + radius * (scale.y / base_scale.y)

	if grounded:
		position.y = floor_y

	if grounded and Input.is_action_just_pressed("move_jump"):

		velocity_y = current_jump_force

		slide_left = 0.0
		grounded = false

		register_movement("up")

	if not grounded:

		velocity_y -= current_gravity * delta

		position.y += velocity_y * delta

		if position.y <= floor_y:

			position.y = floor_y
			velocity_y = 0.0
			grounded = true

	if is_instance_valid(spawner):
		spawner.player_lane_index = lane_index

	check_crash()


func find_spawner() -> Node3D:

	for n in get_tree().current_scene.find_children(
		"*",
		"Node3D",
		true,
		false
	):

		if "obstacles" in n:
			return n

	return null


func register_movement(action: String) -> void:

	if is_instance_valid(spawner):

		spawner.player_lane_index = lane_index

		if spawner.has_method("register_player_action"):
			spawner.register_player_action(action)


func _add_key(action: String, key: Key):

	if not InputMap.has_action(action):

		InputMap.add_action(action)

		var ev = InputEventKey.new()

		ev.physical_keycode = key

		InputMap.action_add_event(action, ev)


func check_crash():

	if not is_instance_valid(spawner):
		return

	if invincible_left > 0.0:
		return

	var center = global_position

	for obstacle in spawner.obstacles:

		if not is_instance_valid(obstacle):
			continue

		for box in get_boxes(obstacle):

			var closest = center.clamp(box.position, box.end)

			var diff = center - closest

			var axes = radius * (scale / base_scale)

			var normalized = Vector3(
				diff.x / axes.x,
				diff.y / axes.y,
				diff.z / axes.z
			)

			if normalized.length() < 1.0:

				take_hit(obstacle)
				return


func take_hit(obstacle: Node3D):

	hp -= 1

	update_hp_label()
	var ui := _find_ui_manager()
	if ui and ui.has_method("show_judgement"):
		ui.show_judgement("MISS", Color(1.0, 0.25, 0.25))

	if is_instance_valid(spawner):

		var id: int = obstacle.get_meta("pattern_id", -1)

		if id != -1:
			spawner.scored_patterns[id] = true

	if hp <= 0:

		crash()

	else:

		AudioManager.play_sound(HIT_NOTE, "hit")

		invincible_left = invincible_time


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
			if node.has_method("show_hp"):
				return node
	return null


func update_hp_label():
	var ui = _find_ui_manager()
	if ui and ui.has_method("show_hp"):
		ui.show_hp(hp)


func crash():

	if dead:
		return

	dead = true

	AudioManager.play_sound(HIT_NOTE, "hit")

	crashed.emit()

	if GameManager:
		GameManager.register_death()

	var ui = _find_ui_manager()
	if ui and ui.has_method("show_death_message"):
		ui.show_death_message("GAME OVER")

	get_tree().paused = true

	await get_tree().create_timer(restart_delay, true).timeout

	get_tree().paused = false

	get_tree().reload_current_scene()

func get_boxes(obstacle: Node) -> Array[AABB]:

	var boxes: Array[AABB] = []

	var nodes = obstacle.find_children("*", "", true, false)

	nodes.append(obstacle)

	for n in nodes:

		if n is VisualInstance3D:

			boxes.append(
				n.global_transform * n.get_aabb()
			)

		elif n is CollisionShape3D and n.shape != null:

			boxes.append(
				n.global_transform * n.shape.get_debug_mesh().get_aabb()
			)

	return boxes

func show_dead_text():

	var layer = CanvasLayer.new()

	var label = Label.new()

	label.text = "DEAD"

	label.set_anchors_preset(Control.PRESET_FULL_RECT)

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.add_theme_font_size_override("font_size", 140)

	label.add_theme_color_override(
		"font_color",
		Color(0.414, 0.017, 0.0, 1.0)
	)

	label.add_theme_color_override(
		"font_outline_color",
		Color.BLACK
	)

	label.add_theme_constant_override("outline_size", 10)

	layer.add_child(label)

	add_child(layer)
