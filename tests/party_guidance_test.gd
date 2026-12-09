extends "res://tests/kitchen_usability_test.gd"

const REMINDERS = preload("res://scripts/task_reminders.gd")
var hints: KitchenGuidance

func click() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		player._unhandled_input(event)

func look_at_target(target: Node3D, offset := Vector3(0, 0.5, -2.2)) -> void:
	var point := target.global_position
	if target is BalloonSupply:
		point = target.sprite.global_position
	if target is BalloonPump:
		point = target.to_global(Vector3(0.1, 0.55, 0.05))
	player.camera.global_position = point + offset
	player.camera.look_at(point)
	player.interaction_raycast.force_raycast_update()
	hints._physics_process(0.016)

func capture(file: String) -> void:
	if "--capture-party-guides" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-party-%s.png" % file)

func run_room_hints() -> void:
	setup_kitchen(false)
	player.set_physics_process(false)
	hints = player.get_node("KitchenGuidance") as KitchenGuidance
	hints.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cabinet := kitchen.get_node("DiningTableSetting/ChinaCabinet") as ChinaCabinet
	var box := kitchen.get_node("DecorationStation/DecorationBox") as DecorationBox
	var supply := kitchen.get_node("DecorationStation/BalloonWeight") as BalloonSupply
	var pump := kitchen.get_node("DecorationStation/BalloonPump") as BalloonPump
	player.global_position = Vector3(-44, 1.65, -16)
	look_at_target(cabinet, Vector3(0, 0.2, 2.2))
	check(not hints.cabinet_arrow.visible and not hints.banner_box_arrow.visible, "Kitchen does not show other rooms' supply arrows")
	player.global_position = Vector3(-35, 1.65, -24)
	look_at_target(cabinet, Vector3(0, 0.2, 2.2))
	check(hints.cabinet_arrow.visible and not hints.banner_box_arrow.visible, "Dining area highlights the China Cabinet")
	check(player.interaction_raycast.get_collider() == cabinet and hints.hover_name.text == "China Cabinet" and hints.hover_name.visible, "Cabinet has a clickable English hover name")
	check(get_viewport().get_visible_rect().has_point(player.camera.unproject_position(hints.cabinet_arrow.global_position)), "The cabinet arrow stays on screen when collecting dishes up close")
	await capture("china-cabinet")
	player.photo.make_current()
	hints._physics_process(0.016)
	check(not hints.cabinet_arrow.visible and not hints.hover_name.visible, "Photo view hides room arrows and labels")
	player.camera.make_current()
	click()
	check(player.table_setting_interaction.is_holding(), "Real cabinet click hands out a stack")
	hints._physics_process(0.016)
	check(not hints.cabinet_arrow.visible, "The cabinet cue stops after the first collection")
	if player.table_setting_interaction.is_holding():
		player.table_setting_interaction.held_stack.free()
		player.table_setting_interaction.held_stack = null
	player.global_position = Vector3(-35, 1.65, -16)
	look_at_target(box)
	check(hints.banner_box_arrow.visible and not hints.cabinet_arrow.visible, "Living room highlights the banner box")
	for target in [box, supply, pump]:
		look_at_target(target)
		var expected: String = {box: "Banner Box", supply: "Balloon Bag", pump: "Balloon Pump"}[target]
		check(player.interaction_raycast.get_collider() == target and hints.hover_name.visible and hints.hover_name.text == expected, "%s's name appears above its clickable artwork" % expected)
		await capture(expected.to_snake_case())
	look_at_target(box)
	click()
	check(is_instance_valid(player.decoration_interaction.held_item) and box.has_been_used, "Real box click takes a banner and records first use")
	look_at_target(box)
	click()
	check(player.decoration_interaction.held_item == null and box.drawn_banners == 0, "Return the first banner to the box")
	hints._physics_process(0.016)
	check(not hints.banner_box_arrow.visible, "Returning the banner does not restart the introductory box arrow")
	player.global_position = Vector3(-35, 1.65, -24)
	look_at_target(cabinet, Vector3(0, 0.2, 2.2))
	check(not hints.cabinet_arrow.visible, "Reentering dining does not restart the introductory cabinet arrow")
	kitchen.free()

func finish_task(task: String, correct: bool) -> void:
	match task:
		"cake":
			var cake := kitchen.get_node("DecorationCake") as DecoratableCake
			var recipe: Dictionary = SceneManager.recipes["Yellow Sponge Cake"].duplicate()
			if not correct:
				recipe["flour"] = 2
			cake.decorate("cakePan_Baked", recipe)
			for bag in ["pipingBag_White", "pipingBag_Pink", "pipingBag_Red"]:
				cake.decorate(bag)
		"table":
			var table := kitchen.get_node("DiningTableSetting/DiningTable") as DiningTable
			var cabinet := kitchen.get_node("DiningTableSetting/ChinaCabinet") as ChinaCabinet
			var wrong_names := {"Amber": "Clay", "Clay": "Amber", "Diane": "Lindsey", "Lindsey": "Diane"}
			for kind in TableSettingItem.TAKE_ORDER:
				var stack := cabinet.take_stack()
				while not stack.is_empty():
					var item := stack.pop_top()
					for slot in table.slots:
						if slot.accepts(kind) and (kind != "placecard" or slot.expected_guest == (item.variant if correct else wrong_names[item.variant])):
							check(table.place(slot, item), "Place a table layer")
							break
				stack.free()
		"banners":
			var wall := kitchen.get_node("DecorationStation/DecorationWall") as DecorationWall
			var box := kitchen.get_node("DecorationStation/DecorationBox") as DecorationBox
			for index in 13:
				var banner := box.draw_item()
				for slot in wall.slots:
					if slot.item_id == banner.camera_letter() and slot.accepts(banner):
						check(wall.try_place(banner, slot.global_position), "Place a banner")
						break
			if not correct:
				var first := wall.take_item(wall.slots[0].occupant)
				var second := wall.take_item(wall.slots[1].occupant)
				wall.try_place(first, wall.slots[1].global_position)
				wall.try_place(second, wall.slots[0].global_position)
			var supply := kitchen.get_node("DecorationStation/BalloonWeight") as BalloonSupply
			var balloons: Array[PartyBalloon] = []
			for index in 10:
				var balloon := supply.draw_balloon()
				balloon.inflate()
				balloons.append(balloon)
			await get_tree().create_timer(0.5).timeout
			var front: float = wall.get_node("CollisionShape3D").shape.size.z * 0.5
			for index in balloons.size():
				check(wall.try_place_balloon(balloons[index], wall.to_global(Vector3(-1.8 + index * 0.35, -1, front))), "Attach a balloon")
	check(SceneManager.evaluate_task_completion()[task], "%s counts as finished" % task)
	check(SceneManager.evaluate_tasks()[task] == correct, "%s retains the expected success/failure result" % task)

func close_dialogue() -> void:
	for frame in 240:
		if Dialogic.current_timeline == null:
			break
		if frame % 8 == 0:
			Dialogic.Inputs.handle_input()
		await get_tree().physics_frame
	check(Dialogic.current_timeline == null and not player.task_reminder_open, "Dismissing the reminder returns control to play")
	await get_tree().process_frame

func run_order(order: Array, correct: bool) -> void:
	setup_kitchen(false)
	player.set_physics_process(false)
	var reminders := REMINDERS.new()
	reminders.name = "TaskReminders"
	kitchen.add_child(reminders)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for index in order.size():
		# A close-up must finish before a completion reminder takes over.
		if index == 0:
			player.recipe_card_view.show()
		await finish_task(order[index], correct)
		await get_tree().create_timer(0.8).timeout
		if index == 0:
			check(Dialogic.current_timeline == null and reminders.reminders_shown == 0, "Card close-up delays the first task reminder")
			player.recipe_card_view.hide()
			await get_tree().create_timer(0.3).timeout
		if index < 2:
			# Let the existing dialogue-box opening animation finish before reading it.
			for frame in 180:
				if Dialogic.Text.dialog_text == reminders.last_message and not reminders.last_message.is_empty():
					break
				await get_tree().physics_frame
			check(Dialogic.current_timeline != null and player.task_reminder_open, "Task %s opens a real dialogue regardless of outcome" % order[index])
			var text: String = Dialogic.Text.dialog_text
			for task in reminders.TASK_NAMES:
				check(text.contains(reminders.TASK_NAMES[task]) == (task in order.slice(index + 1)), "Reminder lists only remaining task %s (order %s)" % [task, order])
			check(reminders.reminders_shown == index + 1, "Exactly one reminder appears for each newly finished task")
			var previous: ReusableItem = player.held_reusable_item
			aim_at("milkCarton")
			click()
			check(player.held_reusable_item == previous, "Dismissing dialogue cannot pick up world items behind it")
			await get_tree().create_timer(0.2).timeout
			if Dialogic.current_state == Dialogic.States.REVEALING_TEXT:
				Dialogic.Inputs.handle_input()
			await get_tree().create_timer(0.2).timeout
			await capture("remaining-%d-%s" % [2 - index, "success" if correct else "failure"])
			await close_dialogue()
			await get_tree().create_timer(0.6).timeout
			check(Dialogic.current_timeline == null, "Completed tasks do not repeat their reminders")
		else:
			check(Dialogic.current_timeline == null and reminders.reminders_shown == 2 and not SceneManager._completion_cutscene_started, "Finishing all tasks leaves G/gallery as the ending entry")
	# Removing and replacing a name card must not repeat an earlier reminder.
	var table := kitchen.get_node("DiningTableSetting/DiningTable") as DiningTable
	var slot: TableSettingSlot = table.slots[0]
	var card := table.take_card(slot.layers["placecard"])
	await get_tree().create_timer(0.4).timeout
	table.place(slot, card)
	await get_tree().create_timer(0.8).timeout
	check(reminders.reminders_shown == 2 and Dialogic.current_timeline == null, "Editing a completed task does not repeat completion popups")
	kitchen.free()

func run() -> void:
	await run_room_hints()
	var orders := [["cake", "banners", "table"], ["cake", "table", "banners"], ["banners", "cake", "table"], ["banners", "table", "cake"], ["table", "cake", "banners"], ["table", "banners", "cake"]]
	if "--capture-party-guides" in OS.get_cmdline_user_args():
		orders = [orders[0]]
	for order in orders:
		for correct in [true, false]:
			await run_order(order, correct)
	print("Party guidance flow: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
