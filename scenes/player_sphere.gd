extends Node3D
signal crashed

@export var spawner: Node3D                 
@export var radius: float = 0.5             
@export var ground_y: float = 0.0           
@export var lanes: Array[float] = [-2.0, 0.0, 2.0]
@export var lane_change_speed: float = 15.0
@export var jump_force: float = 9.0
@export var gravity: float = 25.0
@export var restart_delay: float = 1.0
var lane_index: int = 1
var velocity_y: float = 0.0
var dead: bool = false
var debug_timer: float = 0.0
@export var debug: bool = true

func _ready():
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("move_jump", KEY_W)
	if spawner == null:
		spawner = find_spawner()
	if spawner == null:
		print("PLAYER: !!! NO SPAWNER FOUND ")
	else:
		print("PLAYER: spawner found", spawner.get_path())
	position = Vector3(lanes[lane_index], ground_y + radius, position.z)


func _process(delta):
	if dead:
		return

	if Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("move_left"):
		lane_index = max(lane_index - 1, 0)
	if Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("move_right"):
		lane_index = min(lane_index + 1, lanes.size() - 1)

	position.x = move_toward(position.x, lanes[lane_index], lane_change_speed * delta)

	var floor_y = ground_y + radius
	var on_ground = position.y <= floor_y + 0.01

	if on_ground and (Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("move_jump")):
		velocity_y = jump_force

	velocity_y -= gravity * delta
	position.y += velocity_y * delta

	if position.y <= floor_y:
		position.y = floor_y
		velocity_y = 0.0

	check_crash()

func find_spawner() -> Node3D:
	for n in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if "obstacles" in n:
			return n
	return null

func _add_key(action: String, key: Key):
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var ev = InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)

func check_crash():
	if spawner == null:
		return
	var center = global_position
	var closest_dist = INF
	for obstacle in spawner.obstacles:
		if not is_instance_valid(obstacle):
			continue
		for box in get_boxes(obstacle):
			var closest = center.clamp(box.position, box.end)
			var d = center.distance_to(closest)
			closest_dist = min(closest_dist, d)
			if d < radius:
				crash()
				return

	if debug and Time.get_ticks_msec() - debug_timer > 500:
		debug_timer = Time.get_ticks_msec()
		print("player pos: ", global_position, " | obstacles: ", spawner.obstacles.size(), " | closest dist: ", closest_dist)

func get_boxes(obstacle: Node) -> Array[AABB]:
	var boxes: Array[AABB] = []
	var nodes = obstacle.find_children("*", "", true, false)
	nodes.append(obstacle)
	for n in nodes:
		if n is VisualInstance3D:
			boxes.append(n.global_transform * n.get_aabb())
		elif n is CollisionShape3D and n.shape != null:
			boxes.append(n.global_transform * n.shape.get_debug_mesh().get_aabb())
	return boxes

func crash():
	dead = true
	crashed.emit()
	print("Crashed!")
	await get_tree().create_timer(restart_delay).timeout
	get_tree().reload_current_scene()
