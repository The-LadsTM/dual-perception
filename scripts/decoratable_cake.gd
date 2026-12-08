class_name DecoratableCake
extends StaticBody3D

@onready var base: Sprite3D = $Base
@onready var bottom: Sprite3D = $BottomFrosting
@onready var top: Sprite3D = $TopFrosting
@onready var ribbon: Sprite3D = $RibbonPiping
@onready var real: Sprite3D = $CakeReal

const LAYER_SHADER: Shader = preload("res://shaders/cake_layer.gdshader")
var highlight_material: ShaderMaterial
var reveal = false


func _ready() -> void:
	SceneManager.change_texture.connect(changeTexture)
	var layers: Array[Sprite3D] = [$Tray, base, bottom, top, ribbon, real]
	for index in layers.size():
		var layer := layers[index]
		var material := ShaderMaterial.new()
		material.shader = LAYER_SHADER
		material.render_priority = index
		material.set_shader_parameter("sprite_texture", layer.texture)
		material.set_shader_parameter("layer_depth", index * 0.003)
		layer.material_override = material
		layer.render_priority = index
	highlight_material = base.material_override as ShaderMaterial


func set_hovered(active: bool) -> void:
	highlight_material.set_shader_parameter("is_hovered", active)


var frosted: bool = false
var top_frosted: bool = false
var ribbon_piped: bool = false
var baked: bool = false
var recipe_contents: Dictionary = {}


func is_complete() -> bool:
	return baked and frosted and top_frosted and ribbon_piped


func decorate(bag: String, contents: Dictionary = {}) -> void:
	
	match bag:
		"pipingBag_White":
			if not baked:
				return
			frosted = true
		"pipingBag_Pink":
			if not baked:
				return
			top_frosted = true
		"pipingBag_Red":
			if not baked:
				return
			ribbon_piped = true
		"cakePan_Baked":
			baked = true
			recipe_contents = contents.duplicate()
			frosted = false
			top_frosted = false
			ribbon_piped = false
	_update_animation()
	# Report the cake immediately, including a precise recipe/frosting failure.
	# Individual task reporting does not submit or start the ending.
	if OS.is_debug_build():
		var scene := get_tree().current_scene
		if scene != null and scene.get_node_or_null("DecorationCake") == self:
			SceneManager.print_task_results(false)


func get_decoration_position() -> Vector3:
	return global_position + Vector3.UP * 0.65

func changeTexture(args):
	if args:
		print_debug("true texture")
		reveal = true
	else:
		print_debug("false texture")
		reveal = false
	_update_animation()
	

func _update_animation():
	# Revealing the cake is a visual check, not a submission of all three tasks.
	var show_real: bool = reveal and baked and frosted and not SceneManager.recipe_matches(recipe_contents)
	base.visible = baked and not show_real
	bottom.visible = baked and frosted and not show_real
	top.visible = baked and top_frosted and not show_real
	ribbon.visible = baked and ribbon_piped and not show_real
	real.visible = show_real
	base.texture = preload("res://assets/Sprites/cake_Frosted.png") if frosted else preload("res://assets/Sprites/cake_Stacked.png")
	highlight_material.set_shader_parameter("sprite_texture", base.texture)
