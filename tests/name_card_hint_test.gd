extends "res://tests/party_guidance_test.gd"

func place_stack(stack: TableSettingStack, table: DiningTable) -> void:
	while not stack.is_empty():
		var item := stack.top()
		for slot in table.slots:
			if slot.accepts(stack.kind) and (stack.kind != "placecard" or slot.expected_guest == item.variant):
				check(table.place(slot, item), "Place %s at the correct setting" % stack.kind)
				stack.pop_top()
				break
	stack.free()
	player.table_setting_interaction.held_stack = null

func wait_for_line(fragment: String) -> void:
	for frame in 180:
		if Dialogic.Text.dialog_text.contains(fragment):
			break
		await get_tree().physics_frame
	check(Dialogic.Text.dialog_text.contains(fragment), "The seating recollection displays: %s" % fragment)
	await get_tree().create_timer(0.2).timeout
	if Dialogic.current_state == Dialogic.States.REVEALING_TEXT:
		Dialogic.Inputs.handle_input()
	await get_tree().create_timer(0.2).timeout

func run() -> void:
	setup_kitchen(false)
	player.set_physics_process(false)
	hints = player.get_node("KitchenGuidance") as KitchenGuidance
	var reminders := REMINDERS.new()
	kitchen.add_child(reminders)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cabinet := kitchen.get_node("DiningTableSetting/ChinaCabinet") as ChinaCabinet
	var table := kitchen.get_node("DiningTableSetting/DiningTable") as DiningTable
	for kind in TableSettingItem.TAKE_ORDER:
		look_at_target(cabinet, Vector3(0, 0.2, 2.2))
		click()
		var stack: TableSettingStack = player.table_setting_interaction.held_stack
		check(is_instance_valid(stack) and stack.kind == kind, "A real cabinet click picks up %s" % kind)
		await get_tree().create_timer(0.5).timeout
		if kind != "placecard":
			check(Dialogic.current_timeline == null and not reminders.name_card_hint_shown, "Earlier tableware does not trigger the seating memory")
			place_stack(stack, table)
			continue
		check(reminders.name_card_hint_shown and player.task_reminder_open and Dialogic.current_timeline == reminders.NAME_CARD_HINT, "First name-card pickup opens the seating-memory dialogue")
		check(stack.items.size() == 4 and stack.get_parent() == player.hand_socket and stack.top().held_name.visible, "All four cards remain held with their guest labels")
		await wait_for_line("my granddaughter Amber sat nearest the kitchen")
		check(Dialogic.Text.dialog_text.contains("I sat across from her"), "The first line establishes Diane opposite Amber")
		await capture("name-card-memory-1")
		click()
		check(player.table_setting_interaction.held_stack == stack and stack.items.size() == 4, "Dialogue clicks cannot place or replace held cards")
		Dialogic.Inputs.handle_input()
		await wait_for_line("Lindsay was on my left, and Clay sat beside Amber")
		await capture("name-card-memory-2")
		await close_dialogue()
		check(reminders.reminders_shown == 0, "The seating hint does not count as task completion")
		place_stack(stack, table)
		await get_tree().create_timer(0.8).timeout
		check(table.check_completion() and reminders.reminders_shown == 1, "Placing the hinted arrangement succeeds and still gets its ordinary task reminder")
		await close_dialogue()
	# Pick a placed card back up through the normal interaction dispatcher.
	var slot: TableSettingSlot = table.slots[0]
	var card: TableSettingItem = slot.layers["placecard"]
	look_at_target(card, slot.global_basis.z.normalized() * 2.2 + Vector3.UP * 0.6)
	click()
	check(player.table_setting_interaction.is_holding() and player.table_setting_interaction.held_stack.top() == card, "A placed card can still be picked up after the hint")
	await get_tree().create_timer(0.8).timeout
	check(Dialogic.current_timeline == null and not player.task_reminder_open, "Rearranging a card does not repeat the memory")
	# The relative left/right clue agrees with Diane's own seated orientation.
	var diane: TableSettingSlot
	var lindsay: TableSettingSlot
	for seat in table.slots:
		if seat.expected_guest == "Diane":
			diane = seat
		if seat.expected_guest == "Lindsey":
			lindsay = seat
	check((lindsay.global_position - diane.global_position).dot(-diane.global_basis.x) > 0, "Lindsay is actually to Diane's left when seated")
	print("Name-card seating hint: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures else 0)
