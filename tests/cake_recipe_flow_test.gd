extends "res://tests/kitchen_usability_test.gd"

func add_portion(source_name: String) -> void:
	var source := aim_at(source_name)
	if source is StaticSprite:
		check(player.try_interact_static(), "Take ingredient from %s" % source_name)
	else:
		check(player.try_interact_reusable(), "Take ingredient from %s" % source_name)
	aim_at("mixer")
	check(player.try_interact_tool(), "Add %s to mixer" % source_name)
	if is_instance_valid(player.held_reusable_item):
		player.camera.look_at(player.camera.global_position + Vector3(0, 1, -1))
		player.interaction_raycast.force_raycast_update()
		check(player.try_interact_reusable(), "Return %s" % source_name)

func run_batch(reuse_mixer: bool, correct_recipe: bool) -> void:
	setup_kitchen(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for ingredient in SceneManager.recipes["Yellow Sponge Cake"]:
		var portions: int = SceneManager.recipes["Yellow Sponge Cake"][ingredient]
		if ingredient == "flour" and not correct_recipe:
			portions -= 1
		for portion in portions:
			add_portion(SOURCES[ingredient])
	aim_at("mixer")
	check(player.try_interact_tool() and player.held_consumable != null, "Take the mixed batter")
	aim_at("cakePan")
	check(player.try_interact_tool() and player.held_consumable == null, "Pour batter into the cake pan")
	if reuse_mixer:
		# A later ingredient in the now-empty mixer must not change this pan.
		add_portion("pepper")
	aim_at("cakePan")
	check(player.try_interact_tool() and player.held_consumable.item == "cakePan_Full", "Take the filled cake pan")
	aim_at("oven")
	check(player.try_interact_tool(), "Put the pan in the oven")
	await get_tree().create_timer(1.3).timeout
	var oven := kitchen.get_node("oven") as ToolSprite
	oven.timer.stop()
	oven._on_timer_timeout()
	aim_at("oven")
	check(player.try_interact_tool() and player.held_consumable.item == "cakePan_Baked", "Retrieve the baked cake")
	var cake := kitchen.get_node("DecorationCake") as DecoratableCake
	player.camera.global_position = cake.global_position + Vector3(0, 0.5, 2)
	player.camera.look_at(cake.global_position)
	player.interaction_raycast.force_raycast_update()
	check(player.try_interact_reusable() and cake.baked, "Move the baked cake onto its plate")
	for bag_name in ["PipingBagWhite", "PipingBagPink", "PipingBagRed"]:
		aim_at(bag_name)
		check(player.try_interact_reusable(), "Pick up %s" % bag_name)
		player.camera.global_position = cake.global_position + Vector3(0, 0.5, 2)
		player.camera.look_at(cake.global_position)
		player.interaction_raycast.force_raycast_update()
		check(player.try_interact_reusable(), "Apply %s to the cake" % bag_name)
		player.held_reusable_item.return_home()
		player.held_reusable_item = null
	check(cake.is_complete(), "Baked cake and all three bags count as finished even with a wrong recipe")
	check(SceneManager.check_cake() == correct_recipe, "Cake success follows the baked batter, independent of later mixer use (reuse=%s, correct=%s)" % [reuse_mixer, correct_recipe])
	if correct_recipe:
		check(SceneManager.cake_failure_reasons().is_empty(), "Successful cake has no failure reasons")
	else:
		check("flour: expected 3, got 2" in SceneManager.cake_failure_reasons(), "Console explains the incorrect flour quantity")
	check(not SceneManager.all_tasks_finished() and not SceneManager.check_correct(), "A completed cake alone cannot end the game")
	kitchen.free()

func run() -> void:
	await run_batch(false, true)
	await run_batch(true, true)
	await run_batch(false, false)
	print("Cake recipe flow: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
