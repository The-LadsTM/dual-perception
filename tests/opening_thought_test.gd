extends Node

var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func close_dialogue() -> void:
	for frame in 360:
		if Dialogic.current_timeline == null:
			break
		if frame % 12 == 0:
			Dialogic.Inputs.handle_input()
		await get_tree().physics_frame
	check(Dialogic.current_timeline == null, "Dialogue closes through its normal advance controls")

func run() -> void:
	var kitchen := load("res://scenes/kitchen.tscn").instantiate() as Node3D
	get_tree().root.add_child(kitchen)
	get_tree().current_scene = kitchen
	var player := kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var opening: DialogicTimeline = Dialogic.current_timeline
	check(opening.resource_path.ends_with("opening.dtl") and not opening.as_text().contains("three things to do"), "The three-things line is no longer part of the opening dialogue")
	await close_dialogue()
	var reminders := kitchen.get_node("TaskReminders")
	check(not player.task_reminder_open and player.camera.is_current(), "Closing the opening immediately returns control to normal play")
	player.global_position = Vector3(-44, 1.65, -16)
	player.set_physics_process(true)
	var start := player.global_position
	Input.action_press("right")
	await get_tree().create_timer(0.25).timeout
	Input.action_release("right")
	check(player.global_position.distance_to(start) > 0.1, "The player can actually walk during the three-second gap")
	await get_tree().create_timer(2.35).timeout
	check(Dialogic.current_timeline == null and not player.task_reminder_open, "The inner thought does not appear before three seconds of free play")
	await get_tree().create_timer(0.6).timeout
	check(Dialogic.current_timeline == reminders.PARTY_THOUGHT and player.task_reminder_open, "The separate inner thought starts after three seconds")
	for frame in 180:
		if Dialogic.Text.dialog_text.begins_with("(I've got three things to do"):
			break
		await get_tree().physics_frame
	var text: String = Dialogic.Text.dialog_text
	check(text.begins_with("(I've got three things to do before the party:") and text.ends_with("balloons.)"), "The full party reminder is enclosed in parentheses")
	check(Dialogic.Text.get_current_speaker() == null, "The inner thought does not show a character name")
	start = player.global_position
	Input.action_press("right")
	await get_tree().create_timer(0.2).timeout
	Input.action_release("right")
	check(player.global_position.is_equal_approx(start), "Only the displayed thought pauses movement")
	if Dialogic.current_state == Dialogic.States.REVEALING_TEXT:
		Dialogic.Inputs.handle_input()
	await get_tree().create_timer(0.2).timeout
	if "--capture-thought" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-opening-inner-thought.png")
	await close_dialogue()
	check(not player.task_reminder_open, "Closing the thought returns movement and interactions")
	await get_tree().create_timer(3.3).timeout
	check(Dialogic.current_timeline == null and not player.task_reminder_open, "The opening thought does not repeat")
	print("Opening inner thought: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures else 0)
