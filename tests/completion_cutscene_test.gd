extends Node

var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var kitchen := load("res://scenes/kitchen.tscn").instantiate() as Node3D
	get_tree().root.add_child(kitchen)
	get_tree().current_scene = kitchen
	var player := kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	player.decoration_interaction.set_physics_process(false)
	player.table_setting_interaction.set_physics_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	Dialogic.end_timeline()
	for frame in 180:
		if Dialogic.current_timeline == null:
			break
		await get_tree().physics_frame
	check(Dialogic.current_timeline == null, "Opening dialogue closes before task completion")
	var animation := kitchen.get_node("cutscene_player") as AnimationPlayer
	var starts := [0]
	animation.animation_started.connect(func(name: StringName):
		if name == &"check_scrapbook":
			starts[0] += 1
	)
	var cake := kitchen.get_node("DecorationCake") as DecoratableCake
	cake.decorate("cakePan_Baked", SceneManager.recipes["Yellow Sponge Cake"])
	for bag in ["pipingBag_White", "pipingBag_Pink", "pipingBag_Red"]:
		cake.decorate(bag)
	await get_tree().create_timer(0.6).timeout
	check(starts[0] == 0, "One complete task does not start the real cutscene")

	# Keep the recipe open while the second task finishes.
	player.recipe_card_view.show()
	var wall := kitchen.get_node("DecorationStation/DecorationWall") as DecorationWall
	var box := kitchen.get_node("DecorationStation/DecorationBox") as DecorationBox
	for index in 13:
		var banner := box.draw_item()
		for slot in wall.slots:
			if slot.item_id == banner.displayed_letter() and slot.accepts(banner):
				wall.try_place(banner, slot.global_position)
				break
	await get_tree().create_timer(0.6).timeout
	check(not SceneManager.check_correct() and starts[0] == 0, "Two successful tasks cannot bypass unfinished table setting")
	player.recipe_card_view.hide()
	await get_tree().create_timer(0.6).timeout
	check(starts[0] == 0, "Closing the card cannot bypass unfinished table setting")
	# Finish every place setting, deliberately putting the four names in wrong seats.
	player.recipe_card_view.show()
	var table := kitchen.get_node("DiningTableSetting/DiningTable") as DiningTable
	var cabinet := kitchen.get_node("DiningTableSetting/ChinaCabinet") as ChinaCabinet
	var wrong_seats := {"Amber":"Clay", "Clay":"Amber", "Diane":"Lindsey", "Lindsey":"Diane"}
	for kind in TableSettingItem.TAKE_ORDER:
		var stack := cabinet.take_stack()
		check(stack != null, "Cabinet offers the next setting layer")
		if stack == null:
			break
		while not stack.is_empty():
			var item := stack.pop_top()
			for slot in table.slots:
				if slot.accepts(kind) and (kind != "placecard" or slot.expected_guest == wrong_seats[item.variant]):
					table.place(slot, item)
					break
		stack.free()
	await get_tree().create_timer(0.6).timeout
	check(not SceneManager.all_tasks_finished() and not SceneManager.check_correct(), "Finished banners and table still wait for all balloons")
	var supply := kitchen.get_node("DecorationStation/BalloonWeight") as BalloonSupply
	var front: float = (wall.get_node("CollisionShape3D").shape as BoxShape3D).size.z * 0.5
	var last_balloon: PartyBalloon
	for index in wall.balloon_target_count:
		var balloon := supply.draw_balloon()
		balloon.inflate()
		await get_tree().create_timer(0.5).timeout
		if index < wall.balloon_target_count - 1:
			wall.try_place_balloon(balloon, wall.to_global(Vector3(-1.8 + index * 0.35, -1, front)))
		else:
			last_balloon = balloon
			balloon.hold(player.hand_socket)
			player.decoration_interaction.held_item = balloon
			player.decoration_interaction.held_wall = wall
	player.recipe_card_view.hide()
	await get_tree().create_timer(0.6).timeout
	check(starts[0] == 0 and not SceneManager.all_tasks_finished(), "The actual cutscene waits with nine balloons on the wall and one in hand")
	player.recipe_card_view.show()
	wall.try_place_balloon(last_balloon, wall.to_global(Vector3(1.5, -1, front)))
	player.decoration_interaction.held_item = null
	player.decoration_interaction.held_wall = null
	await get_tree().create_timer(0.6).timeout
	check(SceneManager.all_tasks_finished() and SceneManager.check_correct() and starts[0] == 0, "All ten balloons finish decoration; an open card still delays playback")
	player.recipe_card_view.hide()
	player.enter_wall_interaction(wall)
	SceneManager.get_node("photobook").show()
	await get_tree().create_timer(0.6).timeout
	check(starts[0] == 1 and animation.current_animation == "check_scrapbook", "Closing the card automatically starts the real completion sequence")
	check(player.active_wall == null and not SceneManager.get_node("photobook").visible, "Cutscene exits banner focus and clears the scrapbook overlay")
	check(not SceneManager.check_table() and SceneManager.good_end, "Successful ending allows a finished but incorrectly arranged third task")

	# Follow the real AnimationPlayer signals, without manually calling them.
	await get_tree().create_timer(7.4).timeout
	check(animation.current_animation == "hover_on_job" and kitchen.get_node("kitchen").is_current(), "Scrapbook animation hands off to the kitchen camera")
	await get_tree().create_timer(10.2).timeout
	check(kitchen.get_node("banners").is_current(), "Kitchen animation hands off to the banner camera")
	await get_tree().create_timer(10.2).timeout
	check(kitchen.get_node("dining").is_current(), "Banner animation hands off to the dining camera")
	await get_tree().create_timer(10.2).timeout
	check(player.camera.is_current() and Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with("photo.dtl"), "Dining animation returns to the player for the final photo")
	# Advance the existing one-line photo instruction to its story signal.
	Dialogic.handle_next_event()
	await get_tree().process_frame
	check(SceneManager.ending_reached, "Photo instruction enables the final reveal")
	SceneManager.reveal_final.emit()
	await get_tree().process_frame
	check(Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with("good_end.dtl"), "Final reveal enters the actual successful ending timeline")
	SceneManager.check_correct()
	check(starts[0] == 1, "Later checks never restart the cutscene")
	SceneManager.set_process(false)
	await Dialogic.end_timeline(true)
	kitchen.free()
	print("Completion cutscene: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
