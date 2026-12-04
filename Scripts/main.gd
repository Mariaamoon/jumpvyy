
extends Node3D

@export var ground_speed: float = 12.0

@onready var ground1 = $Ground
@onready var ground2 = $Ground2

func _process(delta):
	ground1.position.z += ground_speed * delta
	ground2.position.z += ground_speed * delta

	if ground1.position.z > 50:
		ground1.position.z -= 100

	if ground2.position.z > 50:
		ground2.position.z -= 100
