extends Node3D

@export var ground_speed: float = 12.0

@onready var ground1 = $Ground
@onready var ground2 = $Ground2

var spawner: Node3D

func _ready() -> void:
	spawner = find_spawner()

func _process(delta):
	var current_speed = ground_speed
	if is_instance_valid(spawner) and "move_speed" in spawner:
		current_speed = spawner.move_speed

	ground1.position.z += current_speed * delta
	ground2.position.z += current_speed * delta

	if ground1.position.z > 50:
		ground1.position.z -= 100

	if ground2.position.z > 50:
		ground2.position.z -= 100

func find_spawner() -> Node3D:
	for n in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if "obstacles" in n:
			return n
	return null
