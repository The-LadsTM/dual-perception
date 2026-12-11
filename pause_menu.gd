
extends Control

const SETTINGS_SCENE = preload("res://settings_menu.tscn")
const MAIN_MENU_PATH = "res://main_menu.tscn"

var settings_instance: Control

@onready var resume_button = get_node_or_null("CenterContainer/VBoxContainer/Resume Button2")
@onready var controls_button = get_node_or_null("CenterContainer/VBoxContainer/Controls")
@onready var settings_button = get_node_or_null("CenterContainer/VBoxContainer/Settings")
@onready var quit_button = get_node_or_null("CenterContainer/VBoxContainer/QuitButton")
@onready var controls_popup = get_node_or_null("ControlsPopup")


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Connect Resume button
	if resume_button:
		resume_button.pressed.connect(_on_resume_pressed)
	else:
		push_error("Resume Button2 not found!")

	# Connect Controls button
	if controls_button:
		controls_button.pressed.connect(_on_controls_pressed)
	else:
		push_error("Controls button not found!")

	# Connect Settings button
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
	else:
		push_error("Settings button not found!")

	# Connect Quit button
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)
	else:
		push_error("QuitButton not found!")

	# Hide Controls popup
	if controls_popup:
		controls_popup.process_mode = Node.PROCESS_MODE_ALWAYS
		controls_popup.hide()


# RESUME GAME
func _on_resume_pressed():
	print("RESUME PRESSED")

	get_tree().paused = false
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# OPEN CONTROLS
func _on_controls_pressed():
	print("CONTROLS PRESSED")

	if settings_instance:
		settings_instance.hide()

	if controls_popup:
		controls_popup.show()
		controls_popup.move_to_front()


# OPEN SETTINGS
func _on_settings_pressed():
	print("SETTINGS PRESSED")

	if settings_instance == null:
		settings_instance = SETTINGS_SCENE.instantiate()
		settings_instance.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(settings_instance)

	if controls_popup:
		controls_popup.hide()

	settings_instance.show()
	settings_instance.move_to_front()


# QUIT TO MAIN MENU
func _on_quit_pressed():
	print("QUIT PRESSED")

	get_tree().paused = false
	hide()
	Dialogic.end_timeline()
	SceneManager.quit_game()
	var error = get_tree().change_scene_to_file(MAIN_MENU_PATH)

	if error != OK:
		push_error("Could not load main_menu.tscn")


# ESC KEY
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("escape") and not event.is_echo():
		if get_tree().current_scene.name != "kitchen":
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().paused = true
			show()
			SceneManager.play_audio("pause")
		elif Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			if settings_instance and settings_instance.visible:
				settings_instance.hide()
				get_viewport().set_input_as_handled()
				return

			if controls_popup and controls_popup.visible:
				controls_popup.hide()
				get_viewport().set_input_as_handled()
				return

			get_tree().paused = false
			SceneManager.play_audio("resume")
			hide()

			get_viewport().set_input_as_handled()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			
		


func _on_pause_button_pressed() -> void:
	pass # Replace with function body.
