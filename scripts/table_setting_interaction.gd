extends Node

signal name_cards_taken

# Player-side dispatcher for the dining-table setting task: take a stack from the
# china cabinet, then aim at the table to float the top item onto the nearest
# free place setting and click to set it down.

var held_stack: TableSettingStack
var target_slot: TableSettingSlot
var hovered_cabinet: ChinaCabinet

@onready var player: Player = get_parent()


func _physics_process(delta: float) -> void:
	if player.is_card_view_open():
		_set_hovered_cabinet(null)
		return
	var ray := player.interaction_raycast
	ray.force_raycast_update()
	_set_hovered_cabinet(ray.get_collider() as ChinaCabinet)
	target_slot = null
	if not is_holding():
		return
	target_slot = _aimed_slot(ray)
	held_stack.update_hover(target_slot, delta)


func is_holding() -> bool:
	return is_instance_valid(held_stack)


func is_reticle_target(target: Node3D) -> bool:
	if target is ChinaCabinet:
		return not is_holding() and target.can_take() and _other_hands_empty()
	if target is DiningTable:
		return is_holding() and is_instance_valid(target_slot)
	return _pickable_card(target) != null or (is_holding() and held_stack.kind == "placecard" and TableSettingItem.from_collider(target) != null)


func handle_input(event: InputEvent) -> bool:
	if not event.is_action("interact"):
		return false
	if event.is_action_released("interact"):
		return is_holding()
	if not event.is_action_pressed("interact"):
		return false
	var ray := player.interaction_raycast
	ray.force_raycast_update()
	if is_holding():
		var slot := _aimed_slot(ray)
		if slot != null:
			var table := held_stack.table
			var exchanged: TableSettingItem
			if held_stack.kind == "placecard" and slot.has_kind("placecard"):
				exchanged = slot.take_card()
			if table.place(slot, held_stack.top()):
				held_stack.pop_top()
				if exchanged != null:
					held_stack.adopt_item(exchanged)
				target_slot = null
				if held_stack.is_empty():
					held_stack.queue_free()
					held_stack = null
			elif exchanged != null:
				table.place(slot, exchanged)
		return true
	var card := _pickable_card(ray.get_collider())
	if card != null:
		if not _free_hands():
			return true
		var table := _table_of(card)
		var taken := table.take_card(card)
		if taken != null:
			held_stack = TableSettingStack.new()
			add_child(held_stack)
			held_stack.setup("placecard", 0, table)
			held_stack.adopt_item(taken)
			held_stack.hold(player.hand_socket)
		return true
	var cabinet := ray.get_collider() as ChinaCabinet
	if cabinet == null:
		return false
	if not cabinet.can_take() or not _free_hands():
		return true
	held_stack = cabinet.take_stack()
	if is_holding():
		held_stack.hold(player.hand_socket)
		if held_stack.kind == "placecard":
			name_cards_taken.emit()
	return true


# Cards remain editable both during setup and after success.
func _pickable_card(collider: Object) -> TableSettingItem:
	if is_holding() or not _other_hands_empty():
		return null
	var card := TableSettingItem.from_collider(collider)
	if card == null or not card.placed:
		return null
	var table := _table_of(card)
	if table == null:
		return null
	return card


func _aimed_slot(ray: RayCast3D) -> TableSettingSlot:
	var card := TableSettingItem.from_collider(ray.get_collider())
	if card != null and held_stack.kind == "placecard" and _table_of(card) == held_stack.table:
		for slot in held_stack.table.slots:
			if slot.layers.get("placecard") == card:
				return slot
	var table := ray.get_collider() as DiningTable
	if table != null and table == held_stack.table:
		return table.find_slot(held_stack.kind, ray.get_collision_point())
	return null


func _table_of(node: Node) -> DiningTable:
	while node != null:
		if node is DiningTable:
			return node
		node = node.get_parent()
	return null


func _set_hovered_cabinet(cabinet: ChinaCabinet) -> void:
	if hovered_cabinet == cabinet:
		return
	if is_instance_valid(hovered_cabinet):
		hovered_cabinet.set_hovered(false)
	hovered_cabinet = cabinet
	if is_instance_valid(hovered_cabinet):
		hovered_cabinet.set_hovered(true)


func _other_hands_empty() -> bool:
	return (
		not is_instance_valid(player.decoration_interaction.held_item)
		and not is_instance_valid(player.held_consumable)
		and not is_instance_valid(player.held_tool)
	)


# Put away what can be put away (reusable items go home, physics pickups drop);
# refuse if the player is carrying something that can't simply be set aside.
func _free_hands() -> bool:
	if not _other_hands_empty():
		return false
	if is_instance_valid(player.held_reusable_item):
		player.held_reusable_item.return_home()
		player.held_reusable_item = null
	if is_instance_valid(player.pickup_controller.holding):
		player.pickup_controller.drop_object()
	return true
