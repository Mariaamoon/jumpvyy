class_name UIManager
extends CanvasLayer

var score_label: Label
var hp_label: Label
var judgement_label: Label
var judgement_time_left: float = 0.0

var win_overlay: Control
var death_label: Label
var death_time_left: float = 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	create_score_label()
	create_hp_label()
	create_judgement_label()
	create_death_label()
	create_win_screen()
	
	if GameManager:
		GameManager.score_changed.connect(_on_score_changed)
		GameManager.game_won.connect(_on_game_won)
		_on_score_changed(GameManager.score)

func _process(delta: float) -> void:
	if judgement_time_left > 0.0:
		judgement_time_left -= delta
		if judgement_time_left <= 0.0:
			if judgement_label:
				judgement_label.visible = false

	if death_time_left > 0.0:
		death_time_left -= delta
		if death_time_left <= 0.0:
			if death_label:
				death_label.visible = false

func create_score_label() -> void:
	score_label = Label.new()
	score_label.position = Vector2(30, 20)
	score_label.text = "Score: 0"
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	score_label.add_theme_constant_override("outline_size", 6)
	add_child(score_label)

func create_hp_label() -> void:
	hp_label = Label.new()
	hp_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hp_label.offset_left = -220.0
	hp_label.offset_top = 20.0
	hp_label.offset_right = -30.0
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_label.add_theme_font_size_override("font_size", 40)
	hp_label.add_theme_color_override("font_color", Color.RED)
	hp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hp_label.add_theme_constant_override("outline_size", 6)
	add_child(hp_label)

func create_judgement_label() -> void:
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
	add_child(judgement_label)

func create_death_label() -> void:
	death_label = Label.new()
	death_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.add_theme_font_size_override("font_size", 42)
	death_label.add_theme_color_override("font_color", Color(0.8, 0.1, 0.1, 1.0))
	death_label.add_theme_color_override("font_outline_color", Color.BLACK)
	death_label.add_theme_constant_override("outline_size", 5)
	death_label.visible = false
	death_label.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(death_label)

func create_win_screen() -> void:
	win_overlay = Control.new()
	win_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_overlay.visible = false
	win_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0, 0, 0, 0.8)
	bg.process_mode = Node.PROCESS_MODE_ALWAYS
	win_overlay.add_child(bg)
	
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -200
	vbox.offset_top = -100
	vbox.offset_right = 200
	vbox.offset_bottom = 100
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.process_mode = Node.PROCESS_MODE_ALWAYS
	
	var title = Label.new()
	title.text = "YOU WIN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_color_override("font_color", Color(0.2, 1.0, 0.3))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 8)
	title.process_mode = Node.PROCESS_MODE_ALWAYS
	vbox.add_child(title)
	
	var btn = Button.new()
	btn.text = "Play Again"
	btn.custom_minimum_size = Vector2(200, 60)
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.pressed.connect(_on_play_again_pressed)
	
	var center_container = CenterContainer.new()
	center_container.process_mode = Node.PROCESS_MODE_ALWAYS
	center_container.add_child(btn)
	vbox.add_child(center_container)
	
	win_overlay.add_child(vbox)
	add_child(win_overlay)

func show_score(val: int) -> void:
	if score_label:
		score_label.text = "Score: " + str(val)

func show_hp(val: int) -> void:
	if hp_label:
		hp_label.text = "HP: " + str(val)

func show_judgement(text: String, color: Color) -> void:
	if judgement_label:
		judgement_label.text = text
		judgement_label.add_theme_color_override("font_color", color)
		judgement_label.visible = true
		judgement_time_left = 0.65

func show_death_message(text: String) -> void:
	if death_label:
		death_label.text = text
		death_label.visible = true
		death_time_left = 1.4

func _on_score_changed(val: int) -> void:
	show_score(val)

func _on_game_won() -> void:
	if win_overlay:
		win_overlay.visible = true
	get_tree().paused = true

func _on_play_again_pressed() -> void:
	if GameManager:
		GameManager.reset_all()
	get_tree().paused = false
	get_tree().reload_current_scene()
