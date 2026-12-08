class_name Consumable extends RigidBody3D

const OUTLINE_SHADER: Shader = preload("res://shaders/reusable_outline.gdshader")
@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var timer: Timer = $Timer
var item: String
var ingredient: String
var recipe_contents: Dictionary = {}
var held_position: Vector3 = Vector3.ZERO
var pour_angle: float = 0.0
var move_distance: float = 0.0
var pouring: bool = false


func pick_up(hand_socket: Marker3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	collision_layer = 0
	collision_mask = 0
	reparent(hand_socket, true)
	transform = Transform3D.IDENTITY
	var height: float = sprite.get_aabb().size.y * absf(sprite.scale.y)
	scale = Vector3.ONE * (0.42 / maxf(height, 0.001))
	held_position = position
	#var material := ShaderMaterial.new()
	#material.shader = OUTLINE_SHADER
	#material.set_shader_parameter("sprite_texture", sprite.sprite_frames.get_frame_texture(sprite.animation, 0))
	#sprite.material_override = material


func update_pour_pose(mixer: ToolSprite, delta: float) -> void:
	if pouring:
		return
	var active: bool = is_instance_valid(mixer)
	var target_position: Vector3 = held_position
	if active:
		target_position = get_parent().to_local(mixer.get_pour_position())
	else:
		target_position = Vector3.ZERO
	position = position.lerp(target_position, 1.0 - exp(-12.0 * delta))
	
	# Tilt only after the player clicks to pour.

func update_use_pose(cake: DecoratableCake, delta: float) -> void:
	if pouring:
		return
	var active: bool = is_instance_valid(cake)
	var target_position: Vector3 = held_position
	if active:
		target_position = get_parent().to_local(cake.get_decoration_position())
	else:
		target_position = Vector3.ZERO
	position = position.lerp(target_position, 1.0 - exp(-12.0 * delta))

func add_to_bowl(target: ToolSprite) -> void:
	pouring = true
	# Bowls and pans have no separate pour animation. Keep their valid artwork
	# instead of selecting a missing animation (which renders a blank sprite).
	var pour_animation := item + "_put"
	sprite.animation = pour_animation if sprite.sprite_frames.has_animation(pour_animation) else item
	print_debug(sprite.animation)
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter("sprite_texture", sprite.sprite_frames.get_frame_texture(sprite.animation, 0))
	sprite.material_override = material
	var tween := create_tween()
	var is_flour_or_sugar_scoop := item == "scoop"
	var stays_upright := item in ["egg", "butter"] and target.objectName == "mixer"
	var tilt := 0.0 if stays_upright else deg_to_rad(25.0 if is_flour_or_sugar_scoop else 115.0)
	tween.tween_method(func(angle: float): material.set_shader_parameter("pour_angle", angle), 0.0, tilt, 0.18)
	tween.tween_interval(0.2)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.18)
	tween.tween_callback(queue_free)

func move_to_oven(target: ToolSprite) -> void:
	pouring = true
	var tween := create_tween()
	tween.tween_interval(0.2)
	tween.tween_property(sprite, "position", Vector3(), 1.0).set_trans(Tween.TRANS_BOUNCE)
	tween.tween_callback(queue_free)
	

func _on_timer_timeout() -> void:
	queue_free()
