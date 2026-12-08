class_name KitchenGuidance
extends Node3D

const ITEM_NAMES := {
	"sugar": "Sugar", "flour": "Flour", "milkCarton": "Milk",
	"saltShaker": "Salt", "pepperShaker": "Pepper", "eggCarton": "Eggs",
	"butter": "Butter", "vanillaExtract": "Vanilla Extract", "bakingPowder": "Baking Powder",
	"pipingBag_White": "White Frosting", "pipingBag_Pink": "Pink Frosting", "pipingBag_Red": "Red Piping",
}
const FROSTING_BAGS := ["PipingBagWhite", "PipingBagPink", "PipingBagRed"]

@onready var player: Player = get_parent()
var hover_name: Label3D
var cake_arrow: Node3D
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
	for bag in FROSTING_BAGS:
		bag_arrows.append(_make_arrow(bag + "Arrow", mesh))


func _physics_process(delta: float) -> void:
	elapsed += delta
	hover_name.hide()
	cake_arrow.hide()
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
	var cake := kitchen.get_node_or_null("DecorationCake") as DecoratableCake
	if cake == null:
		return
	var baked_pan_held := is_instance_valid(player.held_consumable) and player.held_consumable.item == "cakePan_Baked"
	var bag_held := player.held_reusable_item
	var unused_bag_held := is_instance_valid(bag_held) and bag_held.is_piping_bag() and not _bag_used(cake, bag_held.true_item)
	if baked_pan_held or (cake.baked and unused_bag_held):
		_point_arrow(cake_arrow, _visual_top(cake) + Vector3.UP * 0.18)
		return
	if not cake.baked or cake.is_complete():
		return
	for index in FROSTING_BAGS.size():
		var bag := kitchen.get_node_or_null(FROSTING_BAGS[index]) as ReusableItem
		if bag != null and not bag.is_held and not _bag_used(cake, bag.true_item):
			_point_arrow(bag_arrows[index], _visual_top(bag) + Vector3.UP * 0.12)


func _name_for(target: Node3D) -> String:
	if target is RecipeTin:
		return "Recipe Tin"
	if target is StaticSprite or target is ReusableItem:
		return ITEM_NAMES.get(target.random_item, "")
	return ""


func _visual_top(target: Node3D) -> Vector3:
	var sprite := target.get_node_or_null("Sprite3D") as Sprite3D
	if target is DecoratableCake:
		sprite = target.base if target.baked else target.get_node("Tray")
	if sprite == null:
		return target.global_position
	var size := sprite.texture.get_size() * sprite.pixel_size * Vector2(sprite.global_basis.x.length(), sprite.global_basis.y.length())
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


func _make_arrow(arrow_name: String, mesh: ArrayMesh) -> Node3D:
	var arrow := Node3D.new()
	arrow.name = arrow_name
	add_child(arrow)
	for outline in [true, false]:
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.no_depth_test = true
		material.render_priority = 115 if outline else 116
		material.albedo_color = Color(0.16, 0.10, 0.025) if outline else Color(1.0, 0.84, 0.32)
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
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
