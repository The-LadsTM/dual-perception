class_name StaticSprite extends StaticBody3D
@export var true_item: String;
var random_item: String;
@export var Consumable: PackedScene;
@export var alternate_art_enabled: bool = true
@export var hover_lift_enabled: bool = false
const HOVER_FLOAT = preload("res://scripts/hover_float.gd")
var hover_float: Node
const OUTLINE_SHADER: Shader = preload("res://shaders/reusable_outline.gdshader")
var state = "close"
var close_true;
var open_true;
var close_false;
var open_false;
var get_hovered = false;
var reveal = false;

@export_range(0.1, 1.0, 0.01) var held_height: float = 0.42

@onready var sprite: Sprite3D = $Sprite3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var home_parent: Node
var home_transform: Transform3D
var original_collision_layer: int
var original_collision_mask: int

var is_held: bool = false
var highlight_material: ShaderMaterial
var sprite_bottom: float

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	SceneManager.change_texture.connect(changeTexture)
	random_item = SceneManager.get_random_item(true_item) if alternate_art_enabled else true_item
	print_debug(random_item +" "+ true_item)

	if random_item != true_item:
		close_false = _closed_texture(random_item)
		open_false = load("res://assets/Sprites/" + random_item + "_Open.png")
		

	close_true = _closed_texture(true_item)
	open_true = load("res://assets/Sprites/" + true_item + "_Open.png")
	
	home_parent = get_parent()
	home_transform = global_transform

	original_collision_layer = collision_layer
	original_collision_mask = collision_mask
	
	if close_false:
		sprite.texture = close_false
	else:
		sprite.texture = close_true

	sprite_bottom = sprite.position.y - close_true.get_height() * sprite.pixel_size * sprite.scale.y * 0.5
	sprite.position.y = sprite_bottom + sprite.texture.get_height() * sprite.pixel_size * sprite.scale.y * 0.5
	highlight_material = ShaderMaterial.new()
	highlight_material.shader = OUTLINE_SHADER
	sprite.material_override = highlight_material
	highlight_material.set_shader_parameter("sprite_texture", sprite.texture)
	if hover_lift_enabled:
		hover_float = HOVER_FLOAT.new()
		add_child(hover_float)
		hover_float.configure([sprite])
	_fit_collision_to_sprite()


func _closed_texture(ingredient_name: String) -> Texture2D:
	var suffix := "_Open.png" if ingredient_name == "butter" else "_Closed.png"
	return load("res://assets/Sprites/" + ingredient_name + suffix) as Texture2D

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	state = "open" if get_hovered else "close"
	var use_false: bool = random_item != true_item and not reveal and close_false != null
	var texture: Texture2D
	if get_hovered:
		texture = open_false if use_false else open_true
	else:
		texture = close_false if use_false else close_true
	if sprite.texture != texture:
		sprite.texture = texture
		var rest_position := sprite.position
		rest_position.y = sprite_bottom + texture.get_height() * sprite.pixel_size * sprite.scale.y * 0.5
		if hover_float != null:
			hover_float.set_rest_position(0, rest_position)
		else:
			sprite.position = rest_position
		highlight_material.set_shader_parameter("sprite_texture", texture)
		_fit_collision_to_sprite()



func _fit_collision_to_sprite() -> void:
	# Billboards can face any direction, so use the same width on X and Z.
	var visual_size := Vector2(sprite.texture.get_width(), sprite.texture.get_height()) * sprite.pixel_size * Vector2(absf(sprite.scale.x), absf(sprite.scale.y))
	var shape := BoxShape3D.new()
	shape.size = Vector3(
		maxf(visual_size.x, 0.05),
		maxf(visual_size.y, 0.05),
		maxf(visual_size.x, 0.16)
	)
	collision_shape.shape = shape
	var center: Vector3 = hover_float.rest_positions[0] if hover_float != null else sprite.position
	if hover_float != null:
		# The butter is thin: include the entire lift in one stationary hit area
		# so aiming at the raised artwork doesn't repeatedly lose hover.
		var lift: float = (hover_float.lift_height + hover_float.bob_height) / global_basis.y.length()
		shape.size.y += lift
		center.y += lift * 0.5
	collision_shape.transform = Transform3D(Basis.IDENTITY, center)

func generate_consumable():
	if Consumable:
		var new_item = Consumable.instantiate()
		add_child(new_item)
		new_item.ingredient = random_item
		match true_item:
			"butter":
				new_item.item = "butter"
				new_item.sprite.animation = "butter"
			"eggCarton":
				new_item.item = "egg"
				new_item.sprite.animation = "egg"
			"sugar":
				new_item.item = "scoop"
				new_item.sprite.animation = "scoop"
			"flour":
				new_item.item = "scoop"
				new_item.sprite.animation = "scoop"
			"bakingPowder":
				new_item.item = "teaspoon"
				new_item.sprite.animation = "teaspoon"
		return new_item;

func open():
	if state != "open":
		state = "open"
		
func close():
	if state != "close":
		state = "close"

func changeTexture(args):
	if args:
		reveal = true
	else:
		reveal = false

func set_hovered(active: bool) -> void:
	get_hovered = active
	if hover_float != null:
		hover_float.set_hovered(active)
	if highlight_material != null:
		highlight_material.set_shader_parameter("is_hovered", active)
