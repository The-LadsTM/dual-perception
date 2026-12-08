extends Node

var failures := 0
var kitchen: Node3D
var player: Player
const SOURCES := {"sugar":"sugarJar", "flour":"flourJar", "milkCarton":"milkCarton", "saltShaker":"salt", "eggCarton":"eggCarton", "butter":"butter", "vanillaExtract":"vanilla", "bakingPowder":"bakingPowder"}
const LEFT_COUNTER := ["flourJar", "sugarJar", "vanilla", "PipingBagWhite", "PipingBagPink", "PipingBagRed", "mixer", "oven"]

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func setup_kitchen(alternate: bool) -> void:
	SceneManager.start_game()
	for key in SceneManager.pair_dict:
		SceneManager.pair_dict[key] = alternate
	kitchen = load("res://scenes/kitchen.tscn").instantiate() as Node3D
	kitchen.set_script(null)
	player = kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	get_tree().root.add_child(kitchen)
	get_tree().current_scene = kitchen
	player.decoration_interaction.set_physics_process(false)
	player.table_setting_interaction.set_physics_process(false)

func aim_at(name: String) -> Node3D:
	var node := kitchen.get_node(name) as Node3D
	var sprite := node.get_node_or_null("Sprite3D") as Node3D
	if sprite == null:
		sprite = node.get_node("AnimatedSprite3D") as Node3D
	var offset := Vector3(2.0, 0.7, 0) if name in LEFT_COUNTER else Vector3(0, 0.7, -2.2)
	player.camera.global_position = sprite.global_position + offset
	player.camera.look_at(sprite.global_position)
	player.interaction_raycast.force_raycast_update()
	return node

func check_reachability(mode: String) -> void:
	for name in ["flourJar", "sugarJar", "eggCarton", "butter", "bakingPowder", "milkCarton", "salt", "pepper", "vanilla", "mixer", "cakePan", "oven", "RecipeTin", "PipingBagWhite", "PipingBagPink", "PipingBagRed"]:
		var target := aim_at(name)
		check(player.interaction_raycast.get_collider() == target, "%s is directly clickable with %s art (hit %s)" % [name, mode, player.interaction_raycast.get_collider()])

func set_containers_open(active: bool) -> void:
	for name in ["flourJar", "sugarJar", "eggCarton", "bakingPowder", "butter"]:
		var source := kitchen.get_node(name) as StaticSprite
		source.set_hovered(active)
		source._process(0.0)

func click_screen(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)

func run() -> void:
	get_tree().root.size = Vector2i(1280, 900)
	setup_kitchen(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check_reachability("normal")
	set_containers_open(true)
	await get_tree().physics_frame
	check_reachability("open containers")
	set_containers_open(false)
	await get_tree().physics_frame
	var butter := kitchen.get_node("butter") as StaticSprite
	check(butter.sprite.texture.resource_path.ends_with("butter_Open.png") and not butter.alternate_art_enabled, "Butter is a recognizable butter stick")
	var butter_rest: Vector3 = butter.global_transform * butter.hover_float.rest_positions[0]
	var butter_collision := butter.collision_shape.global_transform
	aim_at("butter")
	player.update_static_hover()
	await get_tree().create_timer(0.5).timeout
	check(butter.sprite.global_position.y > butter_rest.y + 0.12, "Aiming at butter floats its artwork above the counter")
	for frame in 20:
		aim_at("butter")
		player.update_static_hover()
		check(butter.get_hovered and player.interaction_raycast.get_collider() == butter, "Raised butter remains clickable without hover flicker")
		await get_tree().physics_frame
	check(butter.collision_shape.global_transform.is_equal_approx(butter_collision), "Butter's hit area stays still while its artwork floats")
	player.camera.look_at(player.camera.global_position + Vector3(0, 1, -1))
	player.update_static_hover()
	await get_tree().create_timer(0.7).timeout
	check(butter.sprite.global_position.distance_to(butter_rest) < 0.003, "Looking away returns butter to its countertop position")
	var recipe := SceneManager.get_recipe("Yellow Sponge Cake")
	check(recipe == "1 cup of sugar\n3 cups of flour\n1 cup of milk\n1 teaspoon of salt\n3 eggs\n1 stick of butter\n1 teaspoon of vanilla extract\n1 teaspoon of baking powder", "Recipe uses ingredient-specific English units and preserves counts")
	var view: RecipeCardView = player.recipe_card_view
	var tin := kitchen.get_node("RecipeTin") as RecipeTin
	for region in ["text", "card_edge", "background"]:
		aim_at("RecipeTin")
		check(player.try_interact_recipe(), "Recipe tin opens")
		await get_tree().create_timer(0.5).timeout
		check(view.visible and view._body.text == recipe, "Card displays formatted recipe")
		check(view._scroll.get_v_scroll_bar().max_value <= view._scroll.get_v_scroll_bar().page + 1.0, "All eight ingredients fit in the card")
		var point := Vector2(5, 5)
		if region == "text":
			point = view._body.get_global_rect().get_center()
		elif region == "card_edge":
			point = view._card_button.get_global_rect().position + Vector2(8, 8)
		click_screen(point)
		await get_tree().process_frame
		check(not view.visible and not tin.is_open and player.active_recipe_tin == null, "Clicking %s closes the recipe interface" % region)
		check(player.held_consumable == null and player.held_reusable_item == null, "Card closure does not click through into world pickups")
	var mixer := kitchen.get_node("mixer") as ToolSprite
	SceneManager.bowl_contents.clear()
	SceneManager.bowl_array.clear()
	for ingredient in SceneManager.recipes["Yellow Sponge Cake"]:
		for index in SceneManager.recipes["Yellow Sponge Cake"][ingredient]:
			var source := aim_at(SOURCES[ingredient])
			if source is StaticSprite:
				check(player.try_interact_static(), "Take %s portion" % ingredient)
			else:
				check(player.try_interact_reusable(), "Take %s container" % ingredient)
			var upright: Consumable = player.held_consumable if ingredient in ["eggCarton", "butter"] else null
			aim_at("mixer")
			check(player.interaction_raycast.get_collider() == mixer and player.try_interact_tool(), "Add %s to mixer" % ingredient)
			if upright != null:
				var material := upright.sprite.material_override as ShaderMaterial
				await get_tree().create_timer(0.22).timeout
				check(is_zero_approx(float(material.get_shader_parameter("pour_angle"))), "%s remains upright during mixer addition" % ingredient)
			if is_instance_valid(player.held_reusable_item):
				player.camera.look_at(player.camera.global_position + Vector3(0, 1, -1))
				player.interaction_raycast.force_raycast_update()
				player.try_interact_reusable()
	check(SceneManager.recipe_matches(SceneManager.bowl_contents), "All eight ingredients can produce the exact recipe through player interaction")
	# Take the real mixer bowl and pour through the player dispatcher into the pan.
	aim_at("mixer")
	player.try_interact_tool()
	var bowl: Consumable = player.held_consumable
	check(bowl != null and bowl.item == "mixerBowl_Full", "Take the full mixer bowl")
	aim_at("cakePan")
	player.try_interact_tool()
	for frame in 20:
		await get_tree().process_frame
		check(bowl.sprite.sprite_frames.has_animation(bowl.sprite.animation), "Pour frame %d keeps a valid bowl animation" % frame)
		var bowl_material := bowl.sprite.material_override as ShaderMaterial
		check(bowl_material.get_shader_parameter("sprite_texture") != null, "Pour frame %d keeps the bowl texture" % frame)
	check((kitchen.get_node("cakePan") as ToolSprite).full > 0, "Batter reaches the cake pan")
	var scoop := (kitchen.get_node("flourJar") as StaticSprite).generate_consumable() as Consumable
	scoop.pick_up(player.hand_socket)
	scoop.add_to_bowl(mixer)
	var scoop_material := scoop.sprite.material_override as ShaderMaterial
	await get_tree().create_timer(0.22).timeout
	check(float(scoop_material.get_shader_parameter("pour_angle")) > 0.1, "Other scoops retain their pouring rotation")
	kitchen.free()
	setup_kitchen(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check_reachability("alternate")
	set_containers_open(true)
	await get_tree().physics_frame
	check_reachability("open alternate containers")
	butter = kitchen.get_node("butter") as StaticSprite
	check(butter.sprite.texture.resource_path.ends_with("butter_Open.png"), "Butter stays recognizable in alternate-art mode")
	var eggs := kitchen.get_node("eggCarton") as StaticSprite
	check(not eggs.alternate_art_enabled and eggs.sprite.texture.resource_path.ends_with("eggCarton_Open.png"), "Egg carton retains egg artwork even when alternate art is enabled elsewhere")
	eggs.set_hovered(false)
	eggs._process(0.0)
	check(eggs.sprite.texture.resource_path.ends_with("eggCarton_Closed.png"), "Closed egg carton retains egg artwork")
	print("Kitchen usability: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures else 0)
