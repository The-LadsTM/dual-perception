extends Node

# Integration test for the dining-table setting task: six cabinet trips, bundled cutlery, and editable name cards.

var failures: int = 0

@onready var root: Window = get_tree().root


func _ready() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func click(player: Node3D) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		player._unhandled_input(event)


# Aim from a standing eye height a couple of metres away, like a player would.
func aim(player: Node3D, point: Vector3, from_offset: Vector3) -> void:
	player.camera.global_position = point + from_offset
	player.camera.look_at(point)
	player.interaction_raycast.force_raycast_update()


func settle(interaction: Node, frames: int = 40) -> void:
	for _i in frames:
		interaction._physics_process(1.0 / 60.0)


func run() -> void:
	var kitchen := load("res://scenes/kitchen.tscn").instantiate() as Node3D
	kitchen.set_script(null)
	root.add_child(kitchen)
	get_tree().current_scene = kitchen
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player := kitchen.get_node("Player") as Node3D
	player.set_physics_process(false)
	var interaction: Node = player.get_node("TableSettingInteraction")
	interaction.set_physics_process(false)
	var setting := kitchen.get_node("DiningTableSetting")
	var table := setting.get_node("DiningTable") as DiningTable
	var cabinet := setting.get_node("ChinaCabinet") as ChinaCabinet

	check(table.slots.size() == 4, "Table has four place-setting markers (got %d)" % table.slots.size())
	for slot in table.slots:
		check(slot.get_child_count() == 0, "Marker %s is invisible (no visuals)" % slot.name)

	var cabinet_view := Vector3(0, 0.2, 2.2)
	# Plates are locked until all chargers are set.
	check(cabinet.next_kind() == "charger" and cabinet.can_take(), "Cabinet offers chargers first")
	check(cabinet.get_node_or_null("Display") == null, "Nothing is shown outside the cabinet before taking it")

	var completed := [0]
	table.completed.connect(func(): completed[0] += 1)

	for kind in TableSettingItem.TAKE_ORDER:
		aim(player, cabinet.global_position, cabinet_view)
		check(player.interaction_raycast.get_collider() == cabinet, "Cabinet is reachable by the player's ray")
		interaction._physics_process(1.0 / 60.0)
		check(cabinet._hovered, "Looking at the cabinet tracks hover")
		check(player._get_interaction_reticle_target() == cabinet, "Reticle opens its hand over the cabinet")
		click(player)
		var stack: TableSettingStack = interaction.held_stack
		check(is_instance_valid(stack), "One click on the cabinet takes a stack of %ss" % kind)
		if not is_instance_valid(stack):
			break
		check(stack.kind == kind and stack.items.size() == 4, "Stack holds four %ss (got %s x%d)" % [kind, stack.kind, stack.items.size()])
		check(stack.get_parent() == player.hand_socket, "Stack is held in the shared hand socket")
		if kind == "cutlery" and "--capture-table" in OS.get_cmdline_user_args():
			settle(interaction)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/dual-held-cutlery.png")
		# Clicking the cabinet again while holding does nothing.
		aim(player, cabinet.global_position, cabinet_view)
		click(player)
		check(interaction.held_stack == stack and stack.items.size() == 4, "Holding a stack blocks another cabinet draw")
		var kind_index := TableSettingItem.TAKE_ORDER.find(kind)
		if kind_index < TableSettingItem.TAKE_ORDER.size() - 1:
			check(not cabinet.can_take(), "Next layer stays locked until every %s is placed" % kind)

		# Aiming at the table away from any marker: nothing floats, click does nothing.
		aim(player, table.global_position + Vector3(0.05, 0, 0.12), Vector3(0, 0.4, 2.6))
		interaction._physics_process(1.0 / 60.0)
		check(interaction.target_slot == null, "Table centre is not near any marker")
		click(player)
		check(stack.items.size() == 4, "Clicking away from markers places nothing")

		var order := table.slots.duplicate()
		order.reverse()
		if kind == "placecard":
			order.clear()
			var cards := stack.items.duplicate()
			cards.reverse()
			for card in cards:
				for slot in table.slots:
					if slot.expected_guest == card.variant:
						order.append(slot)
						break
		for slot in order:
			var item: TableSettingItem = stack.top()
			var spot: Vector3 = slot.global_transform * TableSettingItem.offset_for(kind)
			spot.y = slot.global_position.y
			aim(player, spot + Vector3(0.05, 0, 0.04), Vector3(0, 0.4, 2.6) if slot.global_position.z > table.global_position.z else Vector3(0, 0.4, -2.6))
			check(player.interaction_raycast.get_collider() == table, "%s on table is reachable" % slot.name)
			settle(interaction)
			check(interaction.target_slot == slot, "Ray near %s targets it (got %s)" % [slot.name, interaction.target_slot])
			check(player._get_interaction_reticle_target() == table, "Reticle opens over a free marker")
			var hover_gap: float = item.global_position.distance_to(slot.global_transform * item.layer_transform().origin + Vector3.UP * TableSettingStack.HOVER_HEIGHT)
			check(hover_gap < 0.03, "%s floats over %s (gap %.3f)" % [kind, slot.name, hover_gap])
			check(item.get_parent() == stack, "Floating item stays in the stack until clicked")
			click(player)
			var expected_parent: Node = slot.layers.get("placecardStand") if kind == "placecard" else slot
			if kind == "cutlery":
				for piece_kind in TableSettingItem.CUTLERY_KINDS:
					check(slot.has_kind(piece_kind), "One click sets %s with the entire cutlery bundle" % piece_kind)
			else:
				check(item.get_parent() == expected_parent and slot.layers.get(kind) == item, "Click sets the %s on %s" % [kind, slot.name])
			# The same marker can't take a second item of this kind.
			settle(interaction, 2)
			check(interaction.target_slot != slot, "Filled %s no longer targeted for %s" % [slot.name, kind])
		await get_tree().create_timer(0.2).timeout
		check(not is_instance_valid(interaction.held_stack), "Hands are empty after setting all four %ss" % kind)
		var placed_kinds: Array = TableSettingItem.CUTLERY_KINDS if kind == "cutlery" else [kind]
		for placed_kind in placed_kinds:
			check(table.is_kind_complete(placed_kind), "All four %ss are on the table" % placed_kind)
			for slot in table.slots:
				var item: TableSettingItem = slot.layers.get(placed_kind)
				var rest_gap: float = item.global_position.distance_to(slot.global_transform * item.layer_transform().origin)
				check(rest_gap < 0.002, "%s rests in place on %s (gap %.4f)" % [placed_kind, slot.name, rest_gap])

	var names: Array[String] = []
	for slot in table.slots:
		check(slot.layers.size() == TableSettingItem.KIND_ORDER.size(), "%s has all %d pieces" % [slot.name, TableSettingItem.KIND_ORDER.size()])
		var charger: TableSettingItem = slot.layers.get("charger")
		var plate: TableSettingItem = slot.layers.get("plate")
		check(plate.global_position.y > charger.global_position.y, "Plate sits above charger on %s" % slot.name)
		check(plate.sprite.render_priority > charger.sprite.render_priority, "Plate draws over charger")
		var napkin: TableSettingItem = slot.layers.get("napkin")
		var fork: TableSettingItem = slot.layers.get("fork")
		check(fork.global_position.y > napkin.global_position.y and fork.sprite.render_priority > napkin.sprite.render_priority, "Fork lies on the napkin at %s" % slot.name)
		# Diner's left/right in the slot's own frame.
		var local := func(kind: String) -> Vector3: return slot.to_local(slot.layers.get(kind).global_position)
		check(local.call("napkin").x < 0 and local.call("knife").x > 0 and local.call("spoon").x > local.call("knife").x, "Napkin left, knife then spoon right at %s" % slot.name)
		check(local.call("glass").z < 0 and local.call("glass").x > 0, "Glass sits above-right at %s" % slot.name)
		check(slot.layers.get("glass").sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y, "Glass stands upright facing the player")
		var stand: TableSettingItem = slot.layers.get("placecardStand")
		var card: TableSettingItem = slot.layers.get("placecard")
		check(stand.sprite.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y, "Card stand always faces the player")
		check(card.get_parent() == stand, "Card and stand become one item at %s" % slot.name)
		check(card.sprite.billboard == BaseMaterial3D.BILLBOARD_DISABLED and card.back_sprite != null, "Card is two-sided and does not turn")
		check(local.call("placecard").z < 0 and absf(local.call("placecard").x) < 0.01, "Card sits in front of the plate at %s" % slot.name)
		check(local.call("placecard").y > local.call("placecardStand").y, "Card rests on top of its stand")
		# Name side faces out toward the diner's chair (+Z) and leans back a little.
		var front_normal: Vector3 = (slot.global_basis.inverse() * card.sprite.global_basis.z).normalized()
		check(front_normal.z > 0.9 and front_normal.y > 0.1, "Name faces outward, tilted up, at %s (%s)" % [slot.name, front_normal])
		var back_normal: Vector3 = (slot.global_basis.inverse() * card.back_sprite.global_basis.z).normalized()
		check(back_normal.z < -0.9, "Blank back faces the table centre at %s" % slot.name)
		names.append(card.variant)
	names.sort()
	check(names == ["Amber", "Clay", "Diane", "Lindsey"], "One card for each guest (got %s)" % [names])
	check(completed[0] == 1, "Table completion fires once")

	# Empty-hand clicks pick cards up after completion. The stand and dishes stay.
	for slot in table.slots:
		var card: TableSettingItem = slot.layers["placecard"]
		var facing: Vector3 = slot.global_basis.z.normalized()
		aim(player, card.global_position, facing * 2.2 + Vector3.UP * 0.6)
		check(TableSettingItem.from_collider(player.interaction_raycast.get_collider()) == card, "Ray reaches %s's card" % card.variant)
		click(player)
		check(interaction.is_holding() and interaction.held_stack.top() == card, "Click picks %s back up after success" % card.variant)
		check(not slot.has_kind("placecard") and slot.has_kind("placecardStand") and not table.check_completion(), "Taking a card clears success but keeps the place setting")
		check(card.held_name.visible and card.held_name.text == ("Lindsay" if card.variant == "Lindsey" else card.variant), "Held card has a readable guest label")
		check(card.get_node("ClickBody").collision_layer == 0, "Held cards cannot block the player's ray")
		check(not player.is_card_view_open(), "Picking up cards keeps gameplay active")
		settle(interaction)
		if "--capture-table" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/dual-held-card-%s.png" % card.variant)
		var spot := slot.global_transform * TableSettingItem.offset_for("placecard")
		spot.y = slot.global_position.y
		aim(player, spot, facing * 2.2 + Vector3.UP * 0.6)
		settle(interaction)
		click(player)
		await get_tree().create_timer(0.2).timeout
		check(slot.layers.get("placecard") == card and not card.held_name.visible, "Card can be placed back and its hand label hides")
		check(table.check_completion(), "Returning the correct card restores success")

	# Exchange occupied cards, then correct the wrong arrangement by exchanging back.
	var first: TableSettingSlot = table.slots[0]
	var second: TableSettingSlot = table.slots[1]
	var first_card: TableSettingItem = first.layers["placecard"]
	var second_card: TableSettingItem = second.layers["placecard"]
	for step in 2:
		var starting: TableSettingItem = first.layers["placecard"]
		aim(player, starting.global_position, first.global_basis.z.normalized() * 2.2 + Vector3.UP * 0.6)
		click(player)
		await get_tree().physics_frame
		var other: TableSettingItem = second.layers["placecard"]
		aim(player, other.global_position, second.global_basis.z.normalized() * 2.2 + Vector3.UP * 0.6)
		settle(interaction)
		click(player)
		check(interaction.is_holding() and interaction.held_stack.top() == other, "Clicking an occupied position exchanges cards without losing either guest")
		check(second.layers.get("placecard") == starting, "Incoming card takes the occupied position")
		await get_tree().physics_frame
		var empty_spot := first.global_transform * TableSettingItem.offset_for("placecard")
		empty_spot.y = first.global_position.y
		aim(player, empty_spot, first.global_basis.z.normalized() * 2.2 + Vector3.UP * 0.6)
		settle(interaction)
		click(player)
		await get_tree().create_timer(0.2).timeout
		check(not interaction.is_holding(), "Repositioning finishes with empty hands")
		check(table.check_completion() == (step == 1), "Wrong guest positions fail; corrected positions succeed")
	check(first.layers["placecard"] == first_card and second.layers["placecard"] == second_card, "Cards and identities survive repeated exchanges")
	check(cabinet.next_kind() == "" and not cabinet.can_take(), "Cabinet is empty when all layers are taken")

	print("Table setting flow: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures > 0 else 0)
