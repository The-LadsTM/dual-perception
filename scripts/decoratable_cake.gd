class_name DecoratableCake
extends StaticBody3D

@onready var base: Sprite3D = $Base
@onready var bottom: Sprite3D = $BottomFrosting
@onready var top: Sprite3D = $TopFrosting
@onready var ribbon: Sprite3D = $RibbonPiping
@onready var real: Sprite3D = $CakeReal

const OUTLINE_SHADER: Shader = preload("res://shaders/reusable_outline.gdshader")
var highlight_material: ShaderMaterial
var reveal = false


func _ready() -> void:
	SceneManager.change_texture.connect(changeTexture)
	highlight_material = ShaderMaterial.new()
	highlight_material.shader = OUTLINE_SHADER
	highlight_material.set_shader_parameter("sprite_texture", base.texture)
	base.material_override = highlight_material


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
	base.render_priority = 0 if frosted else 1
	highlight_material.set_shader_parameter("sprite_texture", base.texture)
