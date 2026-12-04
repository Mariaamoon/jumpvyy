
extends Node3D

@export var jump_obstacle: PackedScene
@export var slide_obstacle: PackedScene
@export var block_obstacle: PackedScene

@export var spawn_distance: float = 35.0
@export var spawn_interval: float = 2.5
@export var move_speed: float = 12.0

var spawn_timer: float = 0.0
var obstacles: Array[Node3D] = []

var lanes = [-2.0, 0.0, 2.0]

func _ready():
	randomize()


func _process(delta):
	spawn_timer += delta

	if spawn_timer >= spawn_interval:
		spawn_pattern()
		spawn_timer = 0.0

	move_obstacles(delta)


func spawn_pattern():
	var available_lanes = lanes.duplicate()
	available_lanes.shuffle()

	var obstacle_count = randi_range(1, 2)

	for i in range(obstacle_count):
		var obstacle_type = randi_range(0, 2)
		var obstacle_scene: PackedScene

		match obstacle_type:
			0:
				obstacle_scene = jump_obstacle
			1:
				obstacle_scene = slide_obstacle
			2:
				obstacle_scene = block_obstacle

		if obstacle_scene == null:
			continue

		var obstacle = obstacle_scene.instantiate() as Node3D

		add_child(obstacle)

		obstacle.position = Vector3(
			available_lanes[i],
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
