extends Node

var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func dismiss_task_reminder(player: Player) -> void:
	for frame in 300:
		if Dialogic.current_timeline == null:
			break
		if frame % 12 == 0:
			Dialogic.Inputs.handle_input()
		await get_tree().physics_frame
	check(not player.task_reminder_open and Dialogic.current_timeline == null, "The task reminder closes before the next activity or gallery submission")

func run() -> void:
	var all_failed := "--all-failed" in OS.get_cmdline_user_args()
	var expect_good := not all_failed and not "--bad-ending" in OS.get_cmdline_user_args()
	var expected_timeline := "good_end.dtl" if expect_good else "bad_end.dtl"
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
	var recipe: Dictionary = SceneManager.recipes["Yellow Sponge Cake"].duplicate()
	if not expect_good:
		recipe["flour"] = 2
	cake.decorate("cakePan_Baked", recipe)
	for bag in ["pipingBag_White", "pipingBag_Pink", "pipingBag_Red"]:
		cake.decorate(bag)
	await get_tree().create_timer(0.8).timeout
	check(starts[0] == 0, "One complete task does not start the real cutscene")
	check(player.task_reminder_open, "Finishing the cake opens a remaining-tasks reminder")
	await dismiss_task_reminder(player)

	# Keep the recipe open while the second task finishes.
	player.recipe_card_view.show()
	var wall := kitchen.get_node("DecorationStation/DecorationWall") as DecorationWall
	var box := kitchen.get_node("DecorationStation/DecorationBox") as DecorationBox
	for index in 13:
		var banner := box.draw_item()
		for slot in wall.slots:
			if slot.item_id == banner.camera_letter() and slot.accepts(banner):
				wall.try_place(banner, slot.global_position)
				break
	if all_failed:
		var first := wall.take_item(wall.slots[0].occupant)
		var second := wall.take_item(wall.slots[1].occupant)
		wall.try_place(first, wall.slots[1].global_position)
		wall.try_place(second, wall.slots[0].global_position)
	await get_tree().create_timer(0.6).timeout
	check(not SceneManager.check_correct() and starts[0] == 0, "Unfinished table setting blocks both ending outcomes")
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
	await dismiss_task_reminder(player)
	player.recipe_card_view.show()
	wall.try_place_balloon(last_balloon, wall.to_global(Vector3(1.5, -1, front)))
	player.decoration_interaction.held_item = null
	player.decoration_interaction.held_wall = null
	await get_tree().create_timer(0.6).timeout
	check(SceneManager.all_tasks_finished() and SceneManager.check_correct() == expect_good and starts[0] == 0, "All ten balloons finish decoration; an open card still delays either ending")
	player.recipe_card_view.hide()
	player.enter_wall_interaction(wall)
	await get_tree().create_timer(0.6).timeout
	check(starts[0] == 0, "Finishing every task and closing the card still wait for G")
	var diagnostic := InputEventAction.new()
	diagnostic.action = "test"
	diagnostic.pressed = true
	kitchen._input(diagnostic)
	SceneManager.check_correct()
	check(starts[0] == 0, "T and direct status checks cannot bypass gallery submission")
	var gallery_input := InputEventKey.new()
	gallery_input.keycode = KEY_G
	gallery_input.physical_keycode = KEY_G
	gallery_input.unicode = 103
	gallery_input.pressed = true
	Input.parse_input_event(gallery_input)
	gallery_input = gallery_input.duplicate()
	gallery_input.pressed = false
	Input.parse_input_event(gallery_input)
	await get_tree().process_frame
	check(starts[0] == 0 and SceneManager.get_node("photobook").visible and Dialogic.current_timeline == null, "G first opens the gallery without starting dialogue in the same frame")
	if "--capture-ending" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-ending-gallery-before-dialogue-%s.png" % expected_timeline)
	await get_tree().create_timer(0.2).timeout
	check(starts[0] == 0 and Dialogic.current_timeline == null, "The opened gallery remains visible before its dialogue begins")
	# Closing before the delay must cancel this opening's submission.
	var book := SceneManager.get_node("photobook")
	book.toggle_book_visible()
	await get_tree().create_timer(0.5).timeout
	check(starts[0] == 0 and not book.visible and Dialogic.current_timeline == null, "Closing the book cancels the pending ending")
	book.toggle_book_visible()
	await get_tree().create_timer(0.7).timeout
	check(starts[0] == 1 and animation.current_animation == "check_scrapbook", "Pressing G opens the gallery and starts the real completion sequence")
	check(player.active_wall == null and SceneManager.get_node("photobook").visible, "G opens the actual gallery and keeps it visible for the scrapbook dialogue")
	if "--capture-ending" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-ending-open-gallery-%s.png" % expected_timeline)
	check(not SceneManager.check_table() and SceneManager.good_end == expect_good, "The chosen ending reflects the majority result, even with wrong name positions")

	# Follow the real AnimationPlayer signals, without manually calling them.
	await get_tree().create_timer(5.9 if "--capture-ending" in OS.get_cmdline_user_args() else 7.4).timeout
	check(animation.current_animation == "hover_on_job" and kitchen.get_node("kitchen").is_current(), "Scrapbook animation hands off to the kitchen camera")
	check(not SceneManager.get_node("photobook").visible, "The book closes when the camera leaves the scrapbook for the room")
	await get_tree().create_timer(10.2).timeout
	check(kitchen.get_node("banners").is_current(), "Kitchen animation hands off to the banner camera")
	await get_tree().create_timer(10.2).timeout
	check(kitchen.get_node("dining").is_current(), "Banner animation hands off to the dining camera")
	await get_tree().create_timer(10.2).timeout
	check(player.camera.is_current() and Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with("photo.dtl"), "Dining animation returns to the player for the final photo")
	check(SceneManager.ending_reached, "The photo prompt enables the final reveal without an extra dialogue click")
	if DisplayServer.get_name() == "headless":
		SceneManager.reveal_final.emit()
	else:
		var photo_count: int = SceneManager.photo_gallery.size()
		var photo_input := InputEventAction.new()
		photo_input.action = "photo"
		photo_input.pressed = true
		player._input(photo_input)
		await get_tree().create_timer(0.65).timeout
		check(SceneManager.photo_gallery.size() == photo_count + 1, "Pressing C takes the actual final photo")
	for frame in 90:
		if Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with(expected_timeline):
			break
		await get_tree().physics_frame
	check(Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with(expected_timeline), "Final photo enters the selected success or failure timeline")
	await get_tree().create_timer(1.5).timeout
	check(Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path.ends_with(expected_timeline), "Selected ending persists after the photo timeline cleanup")
	SceneManager.check_correct()
	check(starts[0] == 1, "Later checks never restart the cutscene")
	if "--capture-ending" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-ending-active-%s.png" % expected_timeline)
	# Advance the real ending dialogue to its end signal and credits scene.
	for frame in 1800:
		var current := get_tree().current_scene
		if current != null and current.scene_file_path.ends_with("credits.tscn"):
			break
		if frame % 12 == 0:
			Dialogic.Inputs.handle_input()
		await get_tree().physics_frame
	check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("credits.tscn"), "Selected ending reaches the actual credits screen")
	if "--capture-ending" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-ending-credits-%s.png" % expected_timeline)
	SceneManager.set_process(false)
	await Dialogic.end_timeline(true)
	if is_instance_valid(kitchen):
		kitchen.free()
	print("Completion cutscene (%s): %s (%d failures)" % [expected_timeline, "PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
