class_name DecorationItem
extends Node3D

var kind: String = "banner"
var item_id: String = ""
var tint: Color = Color.WHITE
var placed: bool = false
var reveal:bool = false
var false_id: String
var sprite: Sprite3D
var source_box: DecorationBox
var inventory_slot: DecorationSlot

const HELD_POSITION := Vector3(-0.52, -0.3, -0.15)
const HELD_SCALE: float = 0.75
const HOVER_SCALE: float = 1.08
const HOVER_DISTANCE: float = 0.06


func setup(category: String, id: String, color: Color = Color.WHITE) -> void:
	SceneManager.change_texture.connect(changeTexture)
	kind = category
	item_id = id
	tint = color
	false_id = SceneManager.get_random_item(item_id);
	print_debug(false_id)
	if kind == "banner":
		sprite = Sprite3D.new()
		sprite.texture = load("res://assets/Sprites/pennon_%s.png" % false_id)
		sprite.pixel_size = 0.0035
		sprite.shaded = false
		add_child(sprite)


func hold(socket: Marker3D) -> void:
	reparent(socket)
	transform = Transform3D.IDENTITY
	position = HELD_POSITION
	scale = Vector3.ONE * HELD_SCALE


func update_hover_pose(slot: Marker3D, delta: float) -> void:
	var target := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * HELD_SCALE), HELD_POSITION)
	if is_instance_valid(slot):
		var floating_pose := slot.global_transform
		floating_pose.origin += slot.global_basis.z.normalized() * HOVER_DISTANCE
		floating_pose.basis = floating_pose.basis.scaled(Vector3.ONE * HOVER_SCALE)
		update_hover_transform(floating_pose, delta)
		return
	transform = transform.interpolate_with(target, 1.0 - exp(-12.0 * delta))


func update_hover_transform(floating_pose: Transform3D, delta: float) -> void:
	var target: Transform3D = (get_parent() as Node3D).global_transform.affine_inverse() * floating_pose
	# Match the kitchen item's exponential lerp, including returning to the hand.
	transform = transform.interpolate_with(target, 1.0 - exp(-12.0 * delta))


func snap_to(slot: Marker3D) -> void:
	reparent(slot)
	transform = Transform3D.IDENTITY
	placed = true


func ray_pick_distance(ray_origin: Vector3, ray_end: Vector3, camera: Camera3D) -> float:
	if not placed or not is_instance_valid(sprite) or not sprite.is_visible_in_tree():
		return INF
	var pose := sprite.global_transform
	if sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
		pose.basis = camera.global_basis.orthonormalized().scaled(sprite.global_basis.get_scale())
	var inverse_pose := pose.affine_inverse()
	var origin := inverse_pose * ray_origin
	var direction := inverse_pose * ray_end - origin
	if absf(direction.z) < 0.00001:
		return INF
	var fraction := -origin.z / direction.z
	if fraction < 0.0 or fraction > 1.0:
		return INF
	var point := origin + direction * fraction
	var pixel := Vector2(point.x, -point.y) / sprite.pixel_size
	var rect := sprite.get_item_rect()
	if not rect.has_point(pixel):
		return INF
	var uv := (pixel - rect.position) / rect.size
	if sprite.flip_h:
		uv.x = 1.0 - uv.x
	if sprite.flip_v:
		uv.y = 1.0 - uv.y
	var image := sprite.texture.get_image()
	if image.is_compressed() and image.decompress() != OK:
		return INF
	var x := clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1)
	var y := clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1)
	# Transparent image margins must not block decorations behind them.
	if image.get_pixel(x, y).a < 0.1:
		return INF
	return ray_origin.distance_to(ray_end) * fraction
	
func changeTexture(args):
	if args:
		reveal = true
	else:
		reveal = false
	change_animation()
		
func change_animation():
	if reveal:
		sprite.texture = load("res://assets/Sprites/pennon_%s.png" % item_id)
	else:
		sprite.texture = load("res://assets/Sprites/pennon_%s.png" % false_id)


func displayed_letter() -> String:
	return item_id if reveal else false_id


func camera_letter() -> String:
	# The camera reveals the real identity; normal-view substitutions are visual.
	return item_id
