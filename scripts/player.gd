
class_name Player
extends CharacterBody3D

const CakeDecoration = preload("res://scripts/decoratable_cake.gd")

@export var look_sensitivity = 0.005
@export var speed: float = 5.0
@export var fall_acceleration = 75
@export var acceleration = 60.0
@export var jump_control = 4.5
@export var air_control = 5.0
@export var air_resistance = 2.0
@export var wall_yaw_limit_degrees: float = 12.0
@export var wall_pitch_limit_degrees: float = 10.0

var input_direction: Vector2
var retake = true
var inventory

# Interactive Wall
var active_wall: InteractiveWall = null
var wall_lock_position: Vector3
var wall_look_base_yaw: float
var wall_look_base_pitch: float
var wall_look_yaw_offset: float = 0.0
var wall_look_pitch_offset: float = 0.0
var _camera_position_before_wall: Vector3
var _photo_position_before_wall: Vector3
var _camera_fov_before_wall: float
var _photo_fov_before_wall: float
var _ray_target_before_wall: Vector3

# Reusable Items
var held_reusable_item: ReusableItem = null
var hovered_reusable_item: ReusableItem = null
var pour_hover_mixer: ToolSprite = null
var hovered_cake: CakeDecoration = null

# Static Sprite
var hovered_static_sprite: StaticSprite = null
var held_consumable: Consumable = null

# Static Sprite
var hovered_tool_sprite: ToolSprite = null
var held_tool: ToolSprite = null

var hovered_recipe_tin: RecipeTin = null
var active_recipe_tin: RecipeTin = null
var _mouse_mode_before_recipe: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

# Nodes
@onready var head = $Head
@onready var camera = $Head/Main_Camera
@onready var interaction_raycast: RayCast3D = $Head/Main_Camera/RayCast3D
@onready var hand_socket: Marker3D = $Head/Main_Camera/HandSocket
@onready var recipe_card_view: RecipeCardView = $RecipeCardView
@onready var interaction_reticle: InteractionReticle = $InteractionReticle/Reticle
@onready var decoration_interaction = $DecorationInteraction
@onready var table_setting_interaction = $TableSettingInteraction
@onready var name_card_view: NameCardView = $NameCardView

@onready var photo = $Head/Photo_Camera
@onready var pickup_controller = $pickup_script
@onready var cooldown = SceneManager.get_node("CameraCooldown")
@onready var photo_taken = $TakePhoto


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera.make_current()
	interaction_raycast.add_exception(self)
	recipe_card_view.closed.connect(_on_recipe_card_closed)


# ==================================================
# INPUT
# ==================================================

func _unhandled_input(event: InputEvent) -> void:
	if is_card_view_open():
		return
	var previous_stack: Node3D = table_setting_interaction.held_stack
	if table_setting_interaction.handle_input(event):
		if event.is_action_pressed("interact"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			var held_stack: Node3D = table_setting_interaction.held_stack
			if is_instance_valid(held_stack) and held_stack != previous_stack:
				interaction_reticle.play_grab(interaction_raycast.get_collider() as Node3D)
		get_viewport().set_input_as_handled()
		return
	var previous_decoration: Node3D = decoration_interaction.held_item
	if decoration_interaction.handle_input(event):
		if event.is_action_pressed("interact"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			var held_decoration: Node3D = decoration_interaction.held_item
			if is_instance_valid(held_decoration) and held_decoration != previous_decoration:
				interaction_reticle.play_grab(interaction_raycast.get_collider() as Node3D)
		get_viewport().set_input_as_handled()
		return

	# Mouse Look
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

		if active_wall != null:
			var yaw_limit: float = deg_to_rad(wall_yaw_limit_degrees)
			var pitch_limit: float = deg_to_rad(wall_pitch_limit_degrees)
			if active_wall is DecorationWall:
				yaw_limit = deg_to_rad(active_wall.look_yaw_limit_degrees)
				pitch_limit = deg_to_rad(active_wall.look_pitch_limit_degrees)

			wall_look_yaw_offset = clamp(
				wall_look_yaw_offset - event.relative.x * look_sensitivity,
				-yaw_limit,
				yaw_limit
			)

			wall_look_pitch_offset = clamp(
				wall_look_pitch_offset - event.relative.y * look_sensitivity,
				-pitch_limit,
				pitch_limit
			)

			head.rotation.y = wall_look_base_yaw + wall_look_yaw_offset
			camera.rotation.x = wall_look_base_pitch + wall_look_pitch_offset
			photo.rotation.x = camera.rotation.x

		else:
			head.rotate_y(-event.relative.x * look_sensitivity)

			camera.rotate_x(-event.relative.y * look_sensitivity)

			camera.rotation.x = clamp(
				camera.rotation.x,
				deg_to_rad(-80),
				deg_to_rad(80)
			)

			photo.rotation.x = camera.rotation.x

	# Wall Interaction
	if event.is_action_pressed("wall_interact"):
		handle_wall_interact()
		get_viewport().set_input_as_handled()

	# Item Interaction
	elif event.is_action_pressed("interact"):
	
		if active_wall == null:
			if !try_interact_recipe() and !try_interact_tool() and !try_interact_static() and !try_interact_reusable():
				# Fall back to existing pickup system
				if pickup_controller.try_interact() and is_instance_valid(pickup_controller.holding):
					interaction_reticle.play_grab(pickup_controller.holding)

		get_viewport().set_input_as_handled()


# Full-screen card close-ups (recipe card, guest name card) pause play.
func is_card_view_open() -> bool:
	return recipe_card_view.visible or name_card_view.visible


# ==================================================
# PHYSICS / MOVEMENT
# ==================================================

func _physics_process(delta: float) -> void:
	interaction_reticle.visible = camera.is_current() and not is_card_view_open()
	if name_card_view.visible:
		velocity = Vector3.ZERO
		return
	if recipe_card_view.visible:
		velocity = Vector3.ZERO
		if not is_instance_valid(active_recipe_tin):
			recipe_card_view.close_card()
		return

	update_pouring(delta)

	# Update reusable item hover
	update_reusable_hover()
	update_recipe_hover()
	update_static_hover()
	update_tool_hover()
	update_cake_hover()
	interaction_reticle.set_target(_get_interaction_reticle_target())

	# Wall interaction movement lock
	if active_wall != null:
		if not is_instance_valid(active_wall):
			active_wall = null
		else:
			global_position = wall_lock_position
			velocity = Vector3.ZERO
			return

	# Gravity
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Movement Input
	input_direction = Input.get_vector(
		"left",
		"right",
		"up",
		"down"
	)

	var direction = (
		head.transform.basis *
		Vector3(input_direction.x, 0, input_direction.y)
	).normalized()

	var target_velocity = direction * speed

	var horizontal_velocity = Vector3(
		velocity.x,
		0,
		velocity.z
	)

	if is_on_floor():
		horizontal_velocity = horizontal_velocity.move_toward(
			target_velocity,
			acceleration * delta
		)

		velocity.x = horizontal_velocity.x
		velocity.z = horizontal_velocity.z

	else:
		if direction:
			horizontal_velocity = horizontal_velocity.move_toward(
				target_velocity,
				air_control * delta
			)

		horizontal_velocity = horizontal_velocity.move_toward(
			Vector3.ZERO,
			air_resistance * delta
		)

		velocity.x = horizontal_velocity.x
		velocity.z = horizontal_velocity.z

	move_and_slide()


func _get_interaction_reticle_target() -> Node3D:
	var target := interaction_raycast.get_collider() as Node3D
	if target == null or decoration_interaction.is_reticle_target(target) or table_setting_interaction.is_reticle_target(target):
		return target
	if active_wall != null or is_instance_valid(decoration_interaction.held_item) or table_setting_interaction.is_holding():
		return null
	if target == hovered_static_sprite:
		return target if hovered_static_sprite.Consumable != null else null
	if target in [hovered_reusable_item, hovered_tool_sprite, hovered_recipe_tin, hovered_cake]:
		return target
	return pickup_controller.get_pickup_target()

# ==================================================
# TOOL INTERACTION
# ==================================================
func try_interact_tool() -> bool:
	#var target := get_pour_target()
	var target := interaction_raycast.get_collider() as ToolSprite
	if target == null:
		return false
		
	target.set_pour_hover(true)
	if is_instance_valid(held_reusable_item):
		held_reusable_item.play_pour()
		target.pour_ingredient(held_reusable_item.true_item)
	elif is_instance_valid(held_consumable):
		if held_consumable.item.contains("cakePan") or held_consumable.item.contains("mixer"):
			if ("mixer" in target.objectName and "mixer" in held_consumable.item) or ("cakePan" in target.objectName and "cakePan" in held_consumable.item):
				target.bowl_taken = false
				held_consumable.queue_free()
				held_consumable = null
			else:
				if target.objectName == "oven":
					target.add_to_bowl()
					target.start_oven(held_consumable.recipe_contents)
					held_consumable.move_to_oven(target)
					held_consumable = null
					
				else:
					if target.objectName == "cakePan" and held_consumable.item.begins_with("mixer"):
						target.recipe_contents = held_consumable.recipe_contents.duplicate()
					target.add_to_bowl()
					target.pour_ingredient(held_consumable.ingredient)
					held_consumable.add_to_bowl(target)
					held_consumable = null
					var return_home: String = "mixer" if target.objectName == "cakePan" else "cakePan"
					get_parent().get_node(return_home).empty();
					get_parent().get_node(return_home).return_bowl();
		elif !held_consumable.item.contains("Empty") and !held_consumable.item.contains("mixer"):
			target.add_to_bowl()
			target.pour_ingredient(held_consumable.ingredient)
			held_consumable.add_to_bowl(target)
			held_consumable = null
		elif !held_consumable.item.contains("Empty") and held_consumable.item.contains("mixer") and target.objectName.contains("cakePan"):
			target.add_to_bowl()
			target.pour_ingredient(held_consumable.ingredient)
			held_consumable.add_to_bowl(target)
			held_consumable = null
			get_parent().get_node("mixer").empty();
			get_parent().get_node("mixer").return_bowl();
			
	else: 
		var bowl = target.get_bowl()
		if bowl:
			held_consumable = bowl
			bowl.pick_up(hand_socket)
			interaction_reticle.play_grab(target)
	print_debug("tool")
	return true

# ==================================================
# REUSABLE ITEM INTERACTION
# ==================================================

func try_interact_reusable() -> bool:

	interaction_raycast.force_raycast_update()

	var cake := get_decoration_target()
	if cake != null:
		if is_instance_valid(held_reusable_item):
			cake.decorate(held_reusable_item.true_item)
		elif is_instance_valid(held_consumable):
			cake.decorate(held_consumable.item, held_consumable.recipe_contents)
			held_consumable.queue_free()
			held_consumable = null
		return true

	var mixer := get_pour_target()
	if mixer != null:
		return try_interact_tool()
		
	var cakePan:= get_pour_target()
	if cakePan != null:
		return try_interact_tool()

	var target := interaction_raycast.get_collider() as ReusableItem

	# Looking at a reusable item
	if target != null:
		# The legacy physics pickup and reusable items share one pair of hands.
		if is_instance_valid(pickup_controller.holding):
			pickup_controller.drop_object()

		# If already holding reusable, return it
		if is_instance_valid(held_reusable_item):
			held_reusable_item.return_home()
			held_reusable_item = null
		
		# If already holding consumable, destroy it
		if is_instance_valid(held_consumable):
			held_consumable.queue_free()
			held_consumable = null

		# Pick up the targeted item
		target.pick_up(hand_socket)
		held_reusable_item = target
		interaction_reticle.play_grab(target)

		# Clear hover
		if is_instance_valid(hovered_reusable_item):
			hovered_reusable_item.set_hovered(false)

		hovered_reusable_item = null
		return true

	# Click while holding an item
	# Return it to its original position
	if is_instance_valid(held_reusable_item):

		held_reusable_item.return_home()
		held_reusable_item = null

		return true

	if is_instance_valid(held_consumable):
		
		if held_consumable.item.contains("mixer"):
			get_parent().get_node("mixer").return_bowl()
		elif held_consumable.item.contains("cakePan"):
			get_parent().get_node("cakePan").return_bowl()
		held_consumable.queue_free()
		held_consumable = null
		return true
	# Not a reusable item interaction
	return false
	
	
# ==================================================
# STATIC SPRITE INTERACTION
# ==================================================
func try_interact_static() -> bool:
	interaction_raycast.force_raycast_update()

	var target := interaction_raycast.get_collider() as StaticSprite

	# Looking at a static sprite
	if target != null:
		# The legacy physics pickup and reusable items share one pair of hands.
		if is_instance_valid(pickup_controller.holding):
			pickup_controller.drop_object()

		# If already holding reusable, return it
		if is_instance_valid(held_reusable_item):
			held_reusable_item.return_home()
			held_reusable_item = null
			
		# If already holding consumable, destroy it
		if is_instance_valid(held_consumable):
			held_consumable.queue_free()
			held_consumable = null

		# Pick up the targeted item
		var consumed = target.generate_consumable()
		if consumed == null:
			return false
		consumed.pick_up(hand_socket)
		held_consumable = consumed
		interaction_reticle.play_grab(target)
		return true
	return false

# ==================================================
# REUSABLE ITEM HOVER
# ==================================================

func update_reusable_hover() -> void:

	var target: ReusableItem = null

	# Don't highlight items during wall interaction
	if active_wall == null and not recipe_card_view.visible:
		interaction_raycast.force_raycast_update()
		if interaction_raycast.is_colliding():
			target = interaction_raycast.get_collider() as ReusableItem

	# Don't repeatedly update the same item
	if target == hovered_reusable_item:
		return

	# Remove highlight from previous item
	if is_instance_valid(hovered_reusable_item):
		hovered_reusable_item.set_hovered(false)

	hovered_reusable_item = target

	# Highlight new item
	if is_instance_valid(hovered_reusable_item):
		hovered_reusable_item.set_hovered(true)

# ==================================================
# STATIC SPRITES HOVER
# ==================================================
func update_static_hover() -> void:
	var target: StaticSprite = null
	if active_wall == null and not recipe_card_view.visible:
		interaction_raycast.force_raycast_update()
		if interaction_raycast.is_colliding():
			target = interaction_raycast.get_collider() as StaticSprite

	# Don't repeatedly update the same item
	if target == hovered_static_sprite:
		return

	# Remove highlight from previous item
	if is_instance_valid(hovered_static_sprite):
		hovered_static_sprite.set_hovered(false)

	hovered_static_sprite = target

	# Highlight new item
	if is_instance_valid(hovered_static_sprite):
		hovered_static_sprite.set_hovered(true)
		
# ==================================================
# TOOL SPRITES HOVER
# ==================================================
func update_tool_hover() -> void:
	var target: ToolSprite = null
	if active_wall == null and not recipe_card_view.visible:
		interaction_raycast.force_raycast_update()
		if interaction_raycast.is_colliding():
			target = interaction_raycast.get_collider() as ToolSprite

	# Don't repeatedly update the same item
	if target == hovered_tool_sprite:
		return

	# Remove highlight from previous item
	if is_instance_valid(hovered_tool_sprite):
		hovered_tool_sprite.open(false)

	hovered_tool_sprite = target
	
	# Highlight new item
	#if is_instance_valid(hovered_tool_sprite) and hovered_tool_sprite.objectName != "oven":
	if is_instance_valid(hovered_tool_sprite):
		hovered_tool_sprite.open(true)

# ==================================================
# RECIPE TIN / CARD
# ==================================================

func update_recipe_hover() -> void:
	var target: RecipeTin = null
	if active_wall == null and not recipe_card_view.visible:
		target = interaction_raycast.get_collider() as RecipeTin
	if target == hovered_recipe_tin:
		return
	if is_instance_valid(hovered_recipe_tin):
		hovered_recipe_tin.set_hovered(false)
	hovered_recipe_tin = target
	if is_instance_valid(hovered_recipe_tin):
		hovered_recipe_tin.set_hovered(true)


func try_interact_recipe() -> bool:
	interaction_raycast.force_raycast_update()
	var target := interaction_raycast.get_collider() as RecipeTin
	if target == null:
		return false
	active_recipe_tin = target
	_mouse_mode_before_recipe = Input.mouse_mode
	velocity = Vector3.ZERO
	target.set_open(true)
	recipe_card_view.open_card(target.recipe_title, target.card_texture)
	interaction_reticle.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	update_reusable_hover()
	update_recipe_hover()
	return true


func _on_recipe_card_closed() -> void:
	if is_instance_valid(active_recipe_tin):
		active_recipe_tin.set_open(false)
	active_recipe_tin = null
	Input.mouse_mode = _mouse_mode_before_recipe


# ==================================================
# INTERACTIVE WALL
# ==================================================

func handle_wall_interact() -> void:

	if active_wall != null:
		exit_wall_interaction()
		return

	interaction_raycast.force_raycast_update()

	if not interaction_raycast.is_colliding():
		return

	var collider = interaction_raycast.get_collider()

	if collider is InteractiveWall:
		enter_wall_interaction(collider)


func enter_wall_interaction(wall: InteractiveWall) -> void:

	active_wall = wall
	_camera_position_before_wall = camera.position
	_photo_position_before_wall = photo.position
	_camera_fov_before_wall = camera.fov
	_photo_fov_before_wall = photo.fov
	_ray_target_before_wall = interaction_raycast.target_position
	if wall is DecorationWall:
		interaction_raycast.target_position = _ray_target_before_wall.normalized() * maxf(_ray_target_before_wall.length(), 5.0)

	var marker_position: Vector3 = wall.get_player_lock_position()

	wall_lock_position = Vector3(
		marker_position.x,
		global_position.y,
		marker_position.z
	)

	global_position = wall_lock_position
	velocity = Vector3.ZERO

	var focus_target := wall.global_position
	if wall is DecorationWall:
		focus_target = wall.get_focus_target()
		# Place the eyes between the two rows without moving the player's body
		# through the floor. The normal eye height is restored when leaving.
		camera.global_position.y = focus_target.y
		photo.global_position.y = focus_target.y
		camera.fov = wall.focus_fov
		photo.fov = wall.focus_fov

	var wall_direction: Vector3 = (
		focus_target - camera.global_position
	)

	var local_direction: Vector3 = (
		global_transform.basis.inverse() * wall_direction
	)

	var horizontal_distance: float = Vector2(
		local_direction.x,
		local_direction.z
	).length()

	wall_look_base_yaw = atan2(
		-local_direction.x,
		-local_direction.z
	)

	wall_look_base_pitch = clamp(
		atan2(local_direction.y, horizontal_distance),
		deg_to_rad(-80),
		deg_to_rad(80)
	)

	wall_look_yaw_offset = 0.0
	wall_look_pitch_offset = 0.0

	head.rotation.y = wall_look_base_yaw
	camera.rotation.x = wall_look_base_pitch
	photo.rotation.x = wall_look_base_pitch


func exit_wall_interaction() -> void:

	if active_wall != null:
		interaction_raycast.target_position = _ray_target_before_wall
		camera.position = _camera_position_before_wall
		photo.position = _photo_position_before_wall
		camera.fov = _camera_fov_before_wall
		photo.fov = _photo_fov_before_wall
	active_wall = null
	velocity = Vector3.ZERO


# ==================================================
# PHOTO SYSTEM
# ==================================================

func _input(event: InputEvent) -> void:
	if recipe_card_view.visible:
		return

	if event.is_action_pressed("photo") and retake:

		var current_camera = get_viewport().get_camera_3d()

		if current_camera == null:
			return

		if current_camera.name == camera.name:

			photo.make_current()
			photo_taken.start()

			SceneManager.change_texture.emit(true)


func _on_take_photo_timeout() -> void:

	var picture = get_viewport().get_texture().get_image()

	SceneManager.add_to_gallery(picture)

	cooldown.start()
	retake = false

	camera.make_current()
	if !SceneManager.ending_reached:
		SceneManager.change_texture.emit(false)
	else:
		SceneManager.reveal_final.emit()
		print_debug("reveal_final")


func get_pour_target() -> ToolSprite:
	if active_wall != null or recipe_card_view.visible:
		return null
	var has_reusable: bool = is_instance_valid(held_reusable_item) and held_reusable_item.can_pour()
	if not has_reusable and not is_instance_valid(held_consumable):
		return null
	interaction_raycast.force_raycast_update()
	var target := interaction_raycast.get_collider() as ToolSprite
	if target != null and (target.objectName):
		return target
	return null


func update_pouring(delta: float) -> void:
	var target := get_pour_target()
	if pour_hover_mixer != target:
		if is_instance_valid(pour_hover_mixer):
			pour_hover_mixer.set_pour_hover(false)
		pour_hover_mixer = target
		if is_instance_valid(pour_hover_mixer):
			pour_hover_mixer.set_pour_hover(true)
	if is_instance_valid(held_consumable):
		var cake := get_decoration_target()
		if cake != null and held_consumable.item.contains("cakePan"):
			held_consumable.update_use_pose(cake, delta)
		elif held_consumable.item.contains("cakePan"):
			held_consumable.update_pour_pose(target, delta)
		#check that consumable is ingredient and its in a mixer
		if target != null and target.objectName != "oven":
			held_consumable.update_pour_pose(target, delta)
		#check that consumable is bowl and its in a mixer
		elif held_consumable.item.contains("cakePan"):
			held_consumable.update_pour_pose(target, delta)
		elif target == null:
			held_consumable.update_pour_pose(target, delta)
	if is_instance_valid(held_reusable_item):
		var cake := get_decoration_target()
		if cake != null:
			held_reusable_item.update_use_pose(true, cake.get_decoration_position(), delta)
		else:
			held_reusable_item.update_pour_pose(target, delta)


func get_decoration_target() -> CakeDecoration:
	if active_wall != null or recipe_card_view.visible:
		return null
	if !is_instance_valid(held_reusable_item) or !held_reusable_item.is_piping_bag():
		if !is_instance_valid(held_consumable) or !held_consumable.item.contains("cakePan"):
			return null
	interaction_raycast.force_raycast_update()
	return interaction_raycast.get_collider() as CakeDecoration


func update_cake_hover() -> void:
	var target: CakeDecoration = null
	if active_wall == null and not recipe_card_view.visible:
		target = interaction_raycast.get_collider() as CakeDecoration
	if target == hovered_cake:
		return
	if is_instance_valid(hovered_cake):
		hovered_cake.set_hovered(false)
	hovered_cake = target
	if is_instance_valid(hovered_cake):
		hovered_cake.set_hovered(true)
