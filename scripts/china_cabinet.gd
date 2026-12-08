class_name ChinaCabinet
extends StaticBody3D

# Invisible collider over the house model's china cabinet. One click hands the
# player a full stack (one item per place setting) of the next layer, in
# TableSettingItem.KIND_ORDER. The next layer unlocks once the previous one is
# fully set on the table.

signal stock_changed

@export var table_path: NodePath

var table: DiningTable
var taken: Dictionary = {}
var _hovered: bool = false


func _ready() -> void:
	table = get_node(table_path) as DiningTable


func next_kind() -> String:
	for kind in TableSettingItem.TAKE_ORDER:
		if not taken.get(kind, false):
			return kind
	return ""


func can_take() -> bool:
	var kind := next_kind()
	if kind.is_empty() or not is_instance_valid(table):
		return false
	var first_kind := "napkin" if kind == "cutlery" else kind
	var index := TableSettingItem.KIND_ORDER.find(first_kind)
	return index == 0 or table.is_kind_complete(TableSettingItem.KIND_ORDER[index - 1])


func take_stack() -> TableSettingStack:
	if not can_take():
		return null
	var kind := next_kind()
	taken[kind] = true
	if kind == "cutlery":
		for piece_kind in TableSettingItem.CUTLERY_KINDS:
			taken[piece_kind] = true
	var stack := TableSettingStack.new()
	add_child(stack)
	stack.setup(kind, table.slots.size(), table)
	stock_changed.emit()
	return stack


func set_hovered(active: bool) -> void:
	_hovered = active
