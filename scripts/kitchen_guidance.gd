class_name KitchenGuidance
extends Node3D

const ITEM_NAMES := {
	"sugar": "Sugar", "flour": "Flour", "milkCarton": "Milk",
	"saltShaker": "Salt", "pepperShaker": "Pepper", "eggCarton": "Eggs",
	"butter": "Butter", "vanillaExtract": "Vanilla Extract", "bakingPowder": "Baking Powder",
	"pipingBag_White": "White Frosting", "pipingBag_Pink": "Pink Frosting", "pipingBag_Red": "Red Piping",
}
const FROSTING_BAGS := ["PipingBagWhite", "PipingBagPink", "PipingBagRed"]

# Room bounds in the kitchen scene's local X/Z plane; only the introductory
# recipe/mixer cues depend on being inside this room.
@export var kitchen_region := Rect2(Vector2(-51.5, -21.0), Vector2(12.0, 11.0))
@export var dining_region := Rect2(Vector2(-47.0, -30.0), Vector2(19.0, 9.0))
@export var living_region := Rect2(Vector2(-40.0, -20.5), Vector2(12.0, 11.5))

@onready var player: Player = get_parent()
var hover_name: Label3D
var cake_arrow: Node3D
var recipe_arrow: Node3D
var mixer_arrow: Node3D
var pan_arrow: Node3D
var oven_arrow: Node3D
var cabinet_arrow: Node3D
var banner_box_arrow: Node3D
var bag_arrows: Array[Node3D] = []
var elapsed := 0.0


func _ready() -> void:
	hover_name = Label3D.new()
	hover_name.name = "IngredientName"
	hover_name.font_size = 40
	hover_name.outline_size = 7
	hover_name.pixel_size = 0.0025
	hover_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hover_name.no_depth_test = true
	hover_name.hide()
	add_child(hover_name)
	var mesh := _arrow_mesh()
	cake_arrow = _make_arrow("CakePlateArrow", mesh)
	recipe_arrow = _make_arrow("RecipeTinArrow", mesh)
	mixer_arrow = _make_arrow("MixerPourArrow", _curved_arrow_mesh(), true)
	pan_arrow = _make_arrow("CakePanArrow", mesh)
	oven_arrow = _make_arrow("OvenArrow", mesh)
	cabinet_arrow = _make_arrow("ChinaCabinetArrow", mesh)
	banner_box_arrow = _make_arrow("BannerBoxArrow", mesh)
	for bag in FROSTING_BAGS:
		bag_arrows.append(_make_arrow(bag + "Arrow", mesh))
	# This child readies before the player's @onready references are assigned.
	var card := player.get_node("RecipeCardView") as RecipeCardView
	card.opened.connect(_on_recipe_opened)


func _physics_process(delta: float) -> void:
	elapsed += delta
	hover_name.hide()
	cake_arrow.hide()
	recipe_arrow.hide()
	mixer_arrow.hide()
	pan_arrow.hide()
	oven_arrow.hide()
	cabinet_arrow.hide()
	banner_box_arrow.hide()
	for arrow in bag_arrows:
		arrow.hide()
	# Hints belong to normal play, so photos and story cameras stay clear.
	if not player.camera.is_current() or player.is_card_view_open() or player.active_wall != null:
		return
	if Dialogic.current_timeline != null or SceneManager._completion_cutscene_started or SceneManager.ending_reached:
		return
	player.interaction_raycast.force_raycast_update()
	var target := player.interaction_raycast.get_collider() as Node3D
	var item_name := _name_for(target)
	if not item_name.is_empty():
		hover_name.text = item_name
		hover_name.global_transform = Transform3D(Basis.IDENTITY, _visual_top(target) + Vector3.UP * 0.12)
		hover_name.show()

	var kitchen := player.get_parent()
	_update_room_guidance(kitchen)
	var cake := kitchen.get_node_or_null("DecorationCake") as DecoratableCake
	if cake == null:
		return
	var baked_pan_held := is_instance_valid(player.held_consumable) and player.held_consumable.item == "cakePan_Baked"
	var bag_held := player.held_reusable_item
	var unused_bag_held := is_instance_valid(bag_held) and bag_held.is_piping_bag() and not _bag_used(cake, bag_held.true_item)
	if baked_pan_held or (cake.baked and unused_bag_held):
		_point_arrow(cake_arrow, _visual_top(cake) + Vector3.UP * 0.18)
		return
	if not cake.baked:
		_update_baking_guidance(kitchen)
		return
	if cake.is_complete():
		return
	for index in FROSTING_BAGS.size():
		var bag := kitchen.get_node_or_null(FROSTING_BAGS[index]) as ReusableItem
		if bag != null and not bag.is_held and not _bag_used(cake, bag.true_item):
			_point_arrow(bag_arrows[index], _visual_top(bag) + Vector3.UP * 0.12)


func _on_recipe_opened() -> void:
	if is_instance_valid(player.active_recipe_tin):
		player.active_recipe_tin.has_been_read = true


func _update_room_guidance(kitchen: Node3D) -> void:
	# When carrying something, keep the focus on placing/using that item.
	if is_instance_valid(player.held_consumable) or is_instance_valid(player.held_reusable_item) or is_instance_valid(player.pickup_controller.holding) or player.table_setting_interaction.is_holding() or is_instance_valid(player.decoration_interaction.held_item):
		return
	var position_in_room := kitchen.to_local(player.global_position)
	var floor_position := Vector2(position_in_room.x, position_in_room.z)
	var cabinet := kitchen.get_node_or_null("DiningTableSetting/ChinaCabinet") as ChinaCabinet
	if cabinet != null and cabinet.taken.is_empty() and dining_region.has_point(floor_position):
		_point_arrow(cabinet_arrow, _visual_top(cabinet) + Vector3.UP * 0.15)
	var box := kitchen.get_node_or_null("DecorationStation/DecorationBox") as DecorationBox
	if box != null and not box.has_been_used and living_region.has_point(floor_position):
		_point_arrow(banner_box_arrow, _visual_top(box) + Vector3.UP * 0.15)


func _update_baking_guidance(kitchen: Node) -> void:
	var tin := kitchen.get_node_or_null("RecipeTin") as RecipeTin
	var mixer := kitchen.get_node_or_null("mixer") as ToolSprite
	var pan := kitchen.get_node_or_null("cakePan") as ToolSprite
	var oven := kitchen.get_node_or_null("oven") as ToolSprite
	if tin == null or mixer == null or pan == null or oven == null:
		return
	var held := player.held_consumable
	if is_instance_valid(held) and held.item == "cakePan_Full":
		_point_oven_arrow(oven)
		return
	if is_instance_valid(held) and held.item.begins_with("mixerBowl"):
		_point_arrow(pan_arrow, _visual_top(pan) + Vector3.UP * 0.18)
		return
	if pan.full > 0 and not pan.bowl_taken:
		_point_arrow(pan_arrow, _visual_top(pan) + Vector3.UP * 0.18)
		return
	if oven.on:
		return
	if oven.baked and oven.full > 0:
		_point_oven_arrow(oven)
		return
	if mixer.bowl_taken_once:
		_point_arrow(pan_arrow, _visual_top(pan) + Vector3.UP * 0.18)
		return
	var room := kitchen as Node3D
	if room == null:
		return
	var local_position := room.to_local(player.global_position)
	if not kitchen_region.has_point(Vector2(local_position.x, local_position.z)):
		return
	if not tin.has_been_read:
		_point_arrow(recipe_arrow, _visual_top(tin) + Vector3.UP * 0.28)
	else:
		_point_mixer_arrow(mixer)


func _point_oven_arrow(oven: ToolSprite) -> void:
	# Mark the upper door, where the player inserts the pan. The full oven
	# texture extends much higher and would put a top-edge cue off screen.
	_point_arrow(oven_arrow, oven.sprite.global_position + Vector3.UP * 0.65)


func _point_mixer_arrow(mixer: ToolSprite) -> void:
	var tip := mixer.get_pour_position() - Vector3.UP * 0.36
	var distance: float = player.camera.global_position.distance_to(tip)
	var size := clampf(distance * 0.15, 0.65, 1.4)
	var facing: Basis = player.camera.global_basis.orthonormalized()
	var origin := tip - facing * Vector3(0.18, -0.10, 0) * size
	origin.y += sin(elapsed * 2.0) * 0.012
	mixer_arrow.global_transform = Transform3D(facing.scaled(Vector3.ONE * size), origin)
	mixer_arrow.show()


func _name_for(target: Node3D) -> String:
	if target is DecorationBox:
		return "Banner Box"
	if target is BalloonSupply:
		return "Balloon Bag"
	if target is BalloonPump:
		return "Balloon Pump"
	if target is ChinaCabinet:
		return "China Cabinet"
	if target is RecipeTin:
		return "Recipe Tin"
	if target is StaticSprite or target is ReusableItem:
		return ITEM_NAMES.get(target.random_item, "")
	return ""


func _visual_top(target: Node3D) -> Vector3:
	if target is DecorationBox:
		return target.to_global(Vector3(0, 0.45, 0))
	if target is BalloonPump:
		return target.to_global(Vector3(0, 1.0, 0))
	if target is ChinaCabinet:
		# Above the cabinet's doors, readable when standing close to collect dishes.
		return target.to_global(Vector3(1.0, 0.35, 0))
	var sprite := target.get_node_or_null("Sprite3D") as SpriteBase3D
	if sprite == null:
		sprite = target.get_node_or_null("AnimatedSprite3D") as AnimatedSprite3D
	if target is DecoratableCake:
		sprite = target.base if target.baked else target.get_node("Tray")
	if sprite == null:
		return target.global_position
	var texture: Texture2D
	if sprite is AnimatedSprite3D:
		texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	else:
		texture = (sprite as Sprite3D).texture
	var size := texture.get_size() * sprite.pixel_size * Vector2(sprite.global_basis.x.length(), sprite.global_basis.y.length())
	var angle := 0.0
	var material := sprite.material_override as ShaderMaterial
	if material != null and not target is DecoratableCake:
		var value = material.get_shader_parameter("pour_angle")
		if value != null:
			angle = float(value)
	var height := absf(sin(angle)) * size.x + absf(cos(angle)) * size.y
	var offset_y := sprite.offset.y * sprite.pixel_size * sprite.global_basis.y.length()
	return sprite.global_position + Vector3.UP * (height * 0.5 + offset_y)


func _bag_used(cake: DecoratableCake, bag: String) -> bool:
	match bag:
		"pipingBag_White": return cake.frosted
		"pipingBag_Pink": return cake.top_frosted
		"pipingBag_Red": return cake.ribbon_piped
	return true


func _point_arrow(arrow: Node3D, point: Vector3) -> void:
	var distance: float = player.camera.global_position.distance_to(point)
	var size := clampf(distance * 0.2, 0.75, 3.0)
	# Place the arrow's tip above the item, with a gentle vertical bob.
	point.y += 0.12 * size + sin(elapsed * 3.0) * 0.035
	arrow.global_transform = Transform3D(player.camera.global_basis.orthonormalized().scaled(Vector3.ONE * size), point)
	arrow.show()


func _make_arrow(arrow_name: String, mesh: ArrayMesh, subtle: bool = false) -> Node3D:
	var arrow := Node3D.new()
	arrow.name = arrow_name
	add_child(arrow)
	for outline in ([false] if subtle else [true, false]):
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.no_depth_test = true
		material.render_priority = 115 if outline else 116
		material.albedo_color = Color(1, 1, 1, 0.65) if subtle else (Color(0.16, 0.10, 0.025) if outline else Color(1.0, 0.84, 0.32))
		visual.material_override = material
		visual.scale = Vector3(1.18, 1.12, 1) if outline else Vector3.ONE
		arrow.add_child(visual)
	arrow.hide()
	return arrow


func _arrow_mesh() -> ArrayMesh:
	var polygon := PackedVector2Array([Vector2(-0.032, 0.12), Vector2(0.032, 0.12), Vector2(0.032, -0.015), Vector2(0.10, -0.015), Vector2(0, -0.12), Vector2(-0.10, -0.015), Vector2(-0.032, -0.015)])
	var indices := Geometry2D.triangulate_polygon(polygon)
	var vertices := PackedVector3Array()
	for index in indices:
		vertices.append(Vector3(polygon[index].x, polygon[index].y, 0))
	return _mesh_from_vertices(vertices)


func _curved_arrow_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var start := Vector2(-0.20, 0.24)
	var control := Vector2(0.18, 0.26)
	var end := Vector2(0.18, -0.10)
	var previous := start
	for index in range(1, 25):
		var t := float(index) / 24.0
		var point := start.lerp(control, t).lerp(control.lerp(end, t), t)
		_append_stroke(vertices, previous, point, 0.012)
		previous = point
	_append_stroke(vertices, end, end + Vector2(-0.05, 0.06), 0.012)
	_append_stroke(vertices, end, end + Vector2(0.05, 0.06), 0.012)
	return _mesh_from_vertices(vertices)


func _append_stroke(vertices: PackedVector3Array, start: Vector2, end: Vector2, width: float) -> void:
	var side := (end - start).orthogonal().normalized() * width * 0.5
	for point in [start + side, end + side, start - side, start - side, end + side, end - side]:
		vertices.append(Vector3(point.x, point.y, 0))


func _mesh_from_vertices(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
