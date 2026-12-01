extends CanvasLayer


@onready var pause_button: Button = $PauseButton
@onready var pause_menu: Control = $PauseMenu


func _ready() -> void:
	# Keep this UI active even when the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Keep global UI above the game
	layer = 100
	visible = true

	# Make sure pause button is active
	pause_button.visible = true
	pause_button.disabled = false
	pause_button.mouse_filter = Control.MOUSE_FILTER_STOP

	# Make sure it has a clickable area
	pause_button.custom_minimum_size = Vector2(80, 80)

	# Hide pause menu when game starts
	pause_menu.visible = false

	# Pause menu must continue processing while paused
	pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:

	# Detect left mouse click
	if event is InputEventMouseButton:

		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:

			# Get the actual rectangle of your pause button
			var button_rect := pause_button.get_global_rect()

			# Check if the mouse clicked inside the button
			if button_rect.has_point(event.position):

				open_pause_menu()

				# Stop this click from going to anything underneath
				get_viewport().set_input_as_handled()


func open_pause_menu() -> void:

	print("PAUSE ICON CLICKED")

	# SHOW THE PAUSE MENU
	pause_menu.visible = true
	pause_menu.show()

	print("PAUSE MENU VISIBLE: ", pause_menu.visible)

	# Pause the game
	get_tree().paused = true
