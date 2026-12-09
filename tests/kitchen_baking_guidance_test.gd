extends "res://tests/kitchen_guidance_test.gd"

func update_hints() -> void:
	guidance._physics_process(0.016)

func early_arrows_hidden() -> bool:
	return not guidance.recipe_arrow.visible and not guidance.mixer_arrow.visible and not guidance.pan_arrow.visible and not guidance.oven_arrow.visible

func run() -> void:
	get_tree().root.size = Vector2i(1280, 900)
	SceneManager.start_game()
	for key in SceneManager.pair_dict:
		SceneManager.pair_dict[key] = false
	kitchen = load("res://scenes/kitchen.tscn").instantiate() as Node3D
	kitchen.set_script(null)
	player = kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	get_tree().root.add_child(kitchen)
	get_tree().current_scene = kitchen
	player.decoration_interaction.set_physics_process(false)
	player.table_setting_interaction.set_physics_process(false)
	guidance = player.get_node("KitchenGuidance") as Node3D
	guidance.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var tin := kitchen.get_node("RecipeTin") as RecipeTin
	var mixer := kitchen.get_node("mixer") as ToolSprite
	var oven := kitchen.get_node("oven") as ToolSprite
	player.global_position = Vector3(-35, 1.65, -24)
	aim_at("RecipeTin")
	check(early_arrows_hidden(), "Outside the kitchen, introductory arrows stay hidden")
	player.global_position = Vector3(-44, 1.65, -16)
	aim_at("RecipeTin")
	check(guidance.recipe_arrow.visible and not guidance.mixer_arrow.visible, "Entering the kitchen highlights the recipe first")
	check(not tin.has_been_read, "Hovering the tin does not count as reading")
	await capture("recipe-first")
	player.photo.make_current()
	update_hints()
	check(early_arrows_hidden(), "Photo camera hides the new guidance")
	player.camera.make_current()
	SceneManager._completion_cutscene_started = true
	update_hints()
	check(early_arrows_hidden(), "Story playback hides the new guidance")
	SceneManager._completion_cutscene_started = false
	aim_at("RecipeTin")
	check(player.try_interact_recipe(), "Open the real recipe card")
	await get_tree().create_timer(0.5).timeout
	update_hints()
	check(player.recipe_card_view.visible and tin.has_been_read, "Displaying the recipe marks it read")
	check(early_arrows_hidden(), "Recipe close-up hides all world arrows")
	player.recipe_card_view.close_card()
	aim_at("mixer")
	check(guidance.mixer_arrow.visible and not guidance.recipe_arrow.visible, "Closing the recipe switches to the mixer")
	await capture("mixer-pour")
	player.global_position = Vector3(-35, 1.65, -24)
	update_hints()
	check(early_arrows_hidden(), "Leaving the kitchen hides the mixer arrow")
	player.global_position = Vector3(-44, 1.65, -16)
	update_hints()
	check(guidance.mixer_arrow.visible and not guidance.recipe_arrow.visible, "Returning does not repeat the read-once recipe cue")
	for portion in 3:
		aim_at("flourJar")
		check(player.try_interact_static(), "Take flour portion %d" % portion)
		aim_at("mixer")
		check(player.try_interact_tool(), "Add flour portion %d" % portion)
		update_hints()
		check(guidance.mixer_arrow.visible, "Mixer cue persists while adding ingredients")
	aim_at("mixer")
	check(player.try_interact_tool() and is_instance_valid(player.held_consumable) and player.held_consumable.item == "mixerBowl_Full", "Take the full mixer bowl")
	update_hints()
	check(not guidance.mixer_arrow.visible and guidance.pan_arrow.visible, "Taking the bowl switches to the cake pan")
	aim_at("cakePan")
	await capture("cake-pan")
	check(player.try_interact_tool() and player.held_consumable == null, "Pour batter into the cake pan")
	update_hints()
	check(not mixer.bowl_taken and mixer.bowl_taken_once, "The empty bowl returns without resetting guidance progress")
	check(guidance.pan_arrow.visible and not guidance.mixer_arrow.visible, "Filled pan stays highlighted until picked up")
	aim_at("cakePan")
	check(player.try_interact_tool() and player.held_consumable.item == "cakePan_Full", "Pick up the filled pan")
	update_hints()
	check(guidance.oven_arrow.visible and not guidance.pan_arrow.visible, "Holding the filled pan highlights the oven")
	aim_at("oven")
	var oven_cue_position: Vector2 = player.camera.unproject_position(guidance.oven_arrow.global_position)
	check(get_viewport().get_visible_rect().has_point(oven_cue_position), "The oven arrow remains on screen when looking at the oven up close")
	await capture("oven-next")
	check(player.try_interact_tool(), "Put the filled pan in the oven")
	update_hints()
	check(early_arrows_hidden(), "Baking hides ingredient, pan and oven cues")
	await get_tree().create_timer(1.3).timeout
	oven.timer.stop()
	oven._on_timer_timeout()
	update_hints()
	check(guidance.oven_arrow.visible, "Ready cake highlights the oven for retrieval")
	aim_at("oven")
	check(player.try_interact_tool() and player.held_consumable.item == "cakePan_Baked", "Retrieve the baked cake")
	update_hints()
	check(guidance.cake_arrow.visible and early_arrows_hidden(), "Baked cake continues to the existing cake-plate cue")
	var cake := aim_at("DecorationCake") as DecoratableCake
	check(player.try_interact_reusable() and cake.baked, "Place the baked cake on its plate")
	update_hints()
	check(guidance.bag_arrows.all(func(arrow: Node3D): return arrow.visible) and early_arrows_hidden(), "Placing the cake continues to all three frosting bags")
	for bag_name in ["PipingBagWhite", "PipingBagPink", "PipingBagRed"]:
		var bag := aim_at(bag_name) as ReusableItem
		check(player.try_interact_reusable(), "Pick up %s" % bag_name)
		update_hints()
		check(guidance.cake_arrow.visible, "Holding frosting points back to the cake")
		aim_at("DecorationCake")
		check(player.try_interact_reusable(), "Apply %s" % bag_name)
		bag.return_home()
		player.held_reusable_item = null
		update_hints()
	check(cake.is_complete() and early_arrows_hidden() and not guidance.cake_arrow.visible and not guidance.bag_arrows.any(func(arrow: Node3D): return arrow.visible), "Finishing all frosting removes every baking arrow")
	print("Kitchen baking guidance: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures else 0)
