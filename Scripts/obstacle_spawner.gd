extends Node3D

@export var jump_obstacle: PackedScene
@export var slide_obstacle: PackedScene
@export var block_obstacle: PackedScene

@export var spawn_distance: float = 55.0
@export var min_obstacle_distance: float = 5
@export var base_spawn_interval: float = 5
@export var base_speed: float = 12.0

@export var difficulty_start_time: float = 0
@export var difficulty_end_time: float = 40

@export var speed_increase: float = 0.2
@export var interval_decrease: float = 0.3
@export var max_speed: float = 22.0
@export var min_spawn_interval: float = 0.4

@export var start_in_hard_mode: bool = false

var spawn_timer: float = 0.0
var elapsed_time: float = 0.0

var move_speed: float
var spawn_interval: float

var obstacles: Array[Node3D] = []

var lanes = [-2.0, 0.0, 2.0]

var pattern_bag: Array[int] = []


func _ready():
	randomize()

	move_speed = base_speed
	spawn_interval = base_spawn_interval

	if start_in_hard_mode:
		elapsed_time = difficulty_end_time

	update_difficulty()
	spawn_pattern()


func _process(delta):
	elapsed_time += delta

	update_difficulty()

	spawn_timer += delta

	if spawn_timer >= spawn_interval and can_spawn():
		spawn_pattern()
		spawn_timer = 0.0

	move_obstacles(delta)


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

	var pattern_type = get_next_pattern()

	match pattern_type:

		0:
			for lane in lanes:
				create_obstacle(jump_obstacle, lane)

		1:
			for lane in lanes:
				create_obstacle(slide_obstacle, lane)

		2:
			var empty_lane = randi_range(0, 2)

			for i in range(3):
				if i != empty_lane:
					create_obstacle(block_obstacle, lanes[i])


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


func move_obstacles(delta):

	for obstacle in obstacles.duplicate():

		if not is_instance_valid(obstacle):
			obstacles.erase(obstacle)
			continue

		obstacle.position.z += move_speed * delta

		if obstacle.position.z > 8.0:
			obstacles.erase(obstacle)
			obstacle.queue_free()
