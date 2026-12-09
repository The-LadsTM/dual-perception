class_name ToolSprite extends StaticBody3D

const INGREDIENT_LABELS: Dictionary = {
	"milkCarton": "milk",
	"vanillaExtract": "vanilla",
	"saltShaker": "salt",
	"pepperShaker": "pepper",
	"sugar": "sugar",
	"flour": "flour",
	"bakingPowder": "baking powder",
	"eggCarton": "egg",
	"butter": "butter",
}

const OUTLINE_SHADER: Shader = preload("res://shaders/reusable_outline.gdshader")
const COUNTDOWN_SHADER: Shader = preload("res://shaders/oven_countdown.gdshader")
var highlight_material: ShaderMaterial
var countdown: MeshInstance3D
var countdown_material: ShaderMaterial
var bowl_taken = false
var bowl_taken_once: bool = false
@export var objectName: String
var bowl: PackedScene = preload("res://prefabs/consumable.tscn")
const HALF = 2;
var hovered
@onready var timer = $Timer
var full: int = 0
var close: bool = true
var baked: bool = false
var baking_contents: Dictionary = {}
var recipe_contents: Dictionary = {}
var on: bool = false
var audio: AudioStreamPlayer3D

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D


func _ready() -> void:
	set_process(false)
	if objectName == "oven":
		sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var box : BoxShape3D = BoxShape3D.new()
		box.extents.x = 0.2
		box.extents.y = 1
		box.extents.z = 1

		$CollisionShape3D.shape = box
		_create_countdown()
	highlight_material = ShaderMaterial.new()
	highlight_material.shader = OUTLINE_SHADER
	highlight_material.set_shader_parameter("billboard_enabled", objectName != "oven")
	sprite.material_override = highlight_material
	_update_animation()


func _create_countdown() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.38, 0.38)
	countdown_material = ShaderMaterial.new()
	countdown_material.shader = COUNTDOWN_SHADER
	countdown = MeshInstance3D.new()
	countdown.name = "OvenCountdown"
	countdown.position = Vector3(0.0, 1.52, -0.12)
	countdown.mesh = quad
	countdown.material_override = countdown_material
	countdown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	countdown.hide()
	add_child(countdown)
	
	audio = AudioStreamPlayer3D.new()
	add_child(audio)
	audio.name = "oven_audio"
	audio.stream = load("res://assets/Audio/oven.mp3")
	#audio.play()


func _process(_delta: float) -> void:
	if timer.is_stopped():
		_hide_countdown()
		return
	countdown_material.set_shader_parameter("remaining", timer.time_left / timer.wait_time)


func _hide_countdown() -> void:
	countdown.hide()
	set_process(false)


func set_hovered(active: bool) -> void:
	if highlight_material != null:
		highlight_material.set_shader_parameter("is_hovered", active)


func _update_animation() -> void:
	if bowl_taken and objectName != "oven":
		sprite.animation = objectName +"_Hidden"
	else:
		if objectName == "mixer":
			var suffix: String = "_Close" if close else "_Open"
			sprite.animation = objectName + ("_Full" if full > HALF else "_Empty") + suffix
			
		elif objectName == "oven":
			sprite.animation = "oven_Empty_Close" if close else "oven_Empty_Open" 
		elif objectName == "cakePan":
			sprite.animation = objectName + ("_Full" if full > 0 else "_Empty")
		
	if highlight_material != null and sprite.sprite_frames.has_animation(sprite.animation):
		highlight_material.set_shader_parameter("sprite_texture", sprite.sprite_frames.get_frame_texture(sprite.animation, 0))
		if objectName != "oven":
			_fit_click_shape()


func _fit_click_shape() -> void:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	var size := Vector2(texture.get_width(), texture.get_height()) * sprite.pixel_size * Vector2(absf(sprite.scale.x), absf(sprite.scale.y))
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(size.x, 0.1), maxf(size.y, 0.1), maxf(size.x, 0.16))
	$CollisionShape3D.shape = shape
	$CollisionShape3D.position = sprite.position


func set_pour_hover(active: bool) -> void:
	close = !active
	_update_animation()


func pour_ingredient(ingredient: String) -> void:
	if objectName != "mixer" or not INGREDIENT_LABELS.has(ingredient):
		return
	SceneManager.add_to_bowl(ingredient)
	if ingredient == "milkCarton":
		add_to_bowl()
	_show_ingredient_popup("+" + str(INGREDIENT_LABELS[ingredient]))
	_show_pour_effect(ingredient)


func _show_pour_effect(ingredient: String) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 24
	particles.lifetime = 0.45
	particles.one_shot = true
	particles.explosiveness = 0.1
	particles.direction = Vector3.DOWN
	particles.spread = 8.0
	particles.initial_velocity_min = 0.6
	particles.initial_velocity_max = 0.9
	particles.gravity = Vector3(0, -2.0, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.012
	drop.height = 0.024
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.2, 0.12, 0.07) if ingredient in ["pepperShaker", "vanillaExtract"] else Color(1.0, 0.95, 0.83)
	drop.material = material
	particles.mesh = drop
	add_child(particles)
	particles.global_position = get_pour_position() - Vector3.UP * 0.15
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func _show_ingredient_popup(text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 10
	label.pixel_size = 0.003
	label.modulate = Color(1.0, 0.92, 0.55)
	label.outline_modulate = Color(0.12, 0.08, 0.03)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	label.global_position = get_pour_position() + Vector3.UP * 0.25

	var tween := create_tween().bind_node(label).set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.45, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.65).set_delay(0.35)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.65).set_delay(0.35)
	tween.chain().tween_callback(label.queue_free)


func get_pour_position() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var right: Vector3 = camera.global_basis.x if camera != null else Vector3.RIGHT
	return sprite.global_position + right * 0.22 + Vector3.UP * 0.42


func add_to_bowl() -> void:
	full += 1
	_update_animation()

func get_bowl():
	#change mixer art and put bowl in hand
	bowl_taken = true
	var bowl_child = bowl.instantiate()
	add_child(bowl_child)
	if objectName == "mixer":
		bowl_taken_once = true
		bowl_child.recipe_contents = SceneManager.bowl_contents.duplicate()
		if full > HALF:
			bowl_child.item = "mixerBowl_Full"
			bowl_child.sprite.animation = "mixerBowl_Full"
		else:
			bowl_child.item = "mixerBowl_Empty"
			bowl_child.sprite.animation = "mixerBowl_Empty"
		print_debug(sprite.animation)
		return bowl_child
	elif objectName == "cakePan":
		bowl_child.recipe_contents = recipe_contents.duplicate()
		if full > 0:
			bowl_child.item = "cakePan_Full"
			bowl_child.sprite.animation = "cakePan_Full"
		else:
			bowl_child.item = "cakePan_Empty"
			bowl_child.sprite.animation = "cakePan_Empty"
		return bowl_child
	elif objectName == "oven":
		if full > 0:
			if baked:
				bowl_child.item = "cakePan_Baked"
				bowl_child.sprite.animation = "cakePan_Baked"
				bowl_child.recipe_contents = baking_contents.duplicate()
			else:
				bowl_child.item = "cakePan_Full"
				bowl_child.sprite.animation = "cakePan_Full"
		else:
			bowl_child.queue_free()
			return null;
		return bowl_child

func open(hovered) -> void:
	if objectName == "oven" and on:
		return
	close = !hovered;
	_update_animation()

func return_bowl():
	bowl_taken = false
	_update_animation()
	
func empty():
	full = 0
	recipe_contents.clear()
	if objectName == "mixer":
		# The transferred batter is a separate batch; further additions belong
		# only to the newly empty mixer.
		SceneManager.bowl_contents.clear()
		SceneManager.bowl_array.clear()

func start_oven(contents: Variant = null):
	baking_contents = (SceneManager.bowl_contents if contents == null else contents).duplicate()
	baked = false
	timer.start()
	audio.play()
	on = true;
	if countdown != null:
		countdown_material.set_shader_parameter("remaining", 1.0)
		countdown.show()
		set_process(true)
	


func _on_timer_timeout() -> void:
	if countdown != null:
		_hide_countdown()
	on = false
	baked = true
	print_debug("Baked recipe: ", baking_contents)
	
	#play audio of oven ding
	pass # Replace with function body.
