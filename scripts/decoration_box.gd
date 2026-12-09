class_name DecorationBox
extends StaticBody3D

signal inventory_changed

@export var wall_path: NodePath

var banner_bag: Array[DecorationSlot] = []
var returned_items: Dictionary[DecorationSlot, DecorationItem] = {}
var drawn_banners: int = 0
var has_been_used: bool = false
var wall: DecorationWall
var _hovered: bool = false


func _ready() -> void:
	wall = get_node(wall_path) as DecorationWall
	for slot in wall.slots:
		if slot.kind == "banner":
			banner_bag.append(slot)
	banner_bag.shuffle()
	wall.decoration_placed.connect(func(_item: DecorationItem): inventory_changed.emit())


func draw_item() -> DecorationItem:
	# Balloons are supplied separately by the weight beside this box.
	var slot: DecorationSlot
	if not banner_bag.is_empty():
		slot = banner_bag.pop_back()
		drawn_banners += 1
	else:
		return null
	has_been_used = true
	var item: DecorationItem = returned_items.get(slot)
	returned_items.erase(slot)
	if item == null:
		item = DecorationItem.new()
		item.setup(slot.kind, slot.item_id, slot.tint)
		item.source_box = self
		item.inventory_slot = slot
		add_child(item)
	item.show()
	inventory_changed.emit()
	return item


func return_item(item: DecorationItem) -> bool:
	if not is_instance_valid(item) or item.kind != "banner" or item.placed or item.source_box != self:
		return false
	if not is_instance_valid(item.inventory_slot) or banner_bag.has(item.inventory_slot):
		return false
	banner_bag.append(item.inventory_slot)
	banner_bag.shuffle()
	drawn_banners -= 1
	# Keep the exact pennant, including its current revealed/alternate artwork.
	item.reparent(self)
	item.hide()
	returned_items[item.inventory_slot] = item
	inventory_changed.emit()
	return true


func set_hovered(active: bool) -> void:
	_hovered = active
