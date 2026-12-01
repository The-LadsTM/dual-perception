extends Control

const SAVE_PATH := "user://audio_settings.cfg"

@onready var volume_slider: HSlider = $CenterContainer/Background/VolumeSlider
@onready var volume_percent: Label = $CenterContainer/Background/VolumePercent
@onready var mute_button: Button = $CenterContainer/Background/MuteButton
@onready var back_button: Button = $CenterContainer/Background/BackButton


func _ready() -> void:
	# Settings menu is a UI overlay
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Slider setup
	volume_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	volume_slider.focus_mode = Control.FOCUS_ALL

	# Connect slider
	if not volume_slider.value_changed.is_connected(_on_volume_slider_value_changed):
		volume_slider.value_changed.connect(_on_volume_slider_value_changed)

	# Connect mute button
	if not mute_button.pressed.is_connected(_on_mute_button_pressed):
		mute_button.pressed.connect(_on_mute_button_pressed)

	# Connect back button
	if not back_button.pressed.is_connected(_on_back_button_pressed):
		back_button.pressed.connect(_on_back_button_pressed)

	# Starting volume
	volume_slider.value = 75.0
	update_volume(75.0)


func _shortcut_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _on_volume_slider_value_changed(value: float) -> void:
	update_volume(value)


func update_volume(value: float) -> void:
	volume_percent.text = str(roundi(value)) + "%"

	var db := linear_to_db(value / 100.0)

	if value <= 0:
		db = -80.0

	var master_bus := AudioServer.get_bus_index("Master")

	if master_bus != -1:
		AudioServer.set_bus_volume_db(master_bus, db)


func _on_mute_button_pressed() -> void:
	var master_bus := AudioServer.get_bus_index("Master")

	if master_bus != -1:
		var currently_muted := AudioServer.is_bus_mute(master_bus)

		AudioServer.set_bus_mute(
			master_bus,
			not currently_muted
		)


func _on_back_button_pressed() -> void:
	hide()
