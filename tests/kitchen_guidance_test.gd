extends Node

var failures := 0
var kitchen: Node3D
var player: Player
var guidance: Node3D

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func aim_at(name: String) -> Node3D:
	var item := kitchen.get_node(name) as Node3D
	var sprite := item.get_node_or_null("Sprite3D") as Node3D
	if sprite == null:
		sprite = item.get_node_or_null("AnimatedSprite3D") as Node3D
	if sprite == null:
		sprite = item.get_node("Tray") as Node3D
	var offset := Vector3(2, 0.7, 0) if name in ["flourJar", "sugarJar", "vanilla", "mixer", "oven", "PipingBagWhite", "PipingBagPink", "PipingBagRed"] else Vector3(0, 0.7, -2.2)
	player.camera.global_position = sprite.global_position + offset
	player.camera.look_at(sprite.global_position)
	player.interaction_raycast.force_raycast_update()
	guidance._physics_process(0.016)
	return item

func capture(file: String) -> void:
	if "--capture-hints" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/dual-hints-%s.png" % file)

func run() -> void:
	SceneManager.start_game()
	# Force swapped-art mode: these two jars must still keep their correct art.
	for key in SceneManager.pair_dict:
		SceneManager.pair_dict[key] = true
	kitchen = load("res://scenes/kitchen.tscn").instantiate() as Node3D
	kitchen.set_script(null)
	get_tree().root.add_child(kitchen)
	get_tree().current_scene = kitchen
	player = kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	player.decoration_interaction.set_physics_process(false)
	player.table_setting_interaction.set_physics_process(false)
	guidance = player.get_node("KitchenGuidance") as Node3D
	guidance.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for name in ["flourJar", "sugarJar"]:
		var jar := kitchen.get_node(name) as StaticSprite
		for hovered in [false, true]:
			jar.set_hovered(hovered)
			jar._process(0)
			var expected := jar.true_item + ("_Open.png" if hovered else "_Closed.png")
			check(jar.sprite.texture.resource_path.ends_with(expected), "%s uses its own %s art" % [name, "open" if hovered else "closed"])
		jar.set_hovered(false)
		jar._process(0)
	var expected_names := {"flourJar":"Flour", "sugarJar":"Sugar", "milkCarton":"Milk", "salt":"Salt", "pepper":"Pepper", "eggCarton":"Eggs", "butter":"Butter", "vanilla":"Vanilla Extract", "bakingPowder":"Baking Powder", "RecipeTin":"Recipe Tin", "PipingBagWhite":"White Frosting", "PipingBagPink":"Pink Frosting", "PipingBagRed":"Red Piping"}
	for name in expected_names:
		var target := aim_at(name)
		check(player.interaction_raycast.get_collider() == target, "%s is still clickable through its hover hint" % name)
		check(guidance.hover_name.visible and guidance.hover_name.text == expected_names[name], "Hovering %s shows its actual English name" % name)
		check(guidance.hover_name.global_position.y > target.get_node("Sprite3D").global_position.y, "%s's label sits above its artwork" % name)
		if name in ["sugarJar", "flourJar", "RecipeTin"]:
			await capture(name)
	aim_at("mixer")
	check(not guidance.hover_name.visible, "Looking away from an ingredient hides its name")
	check(not guidance.cake_arrow.visible and not guidance.bag_arrows.any(func(arrow: Node3D): return arrow.visible), "No cake guidance appears before a baked cake is retrieved")

	var oven := aim_at("oven") as ToolSprite
	oven.full = 1
	oven.baked = true
	oven.baking_contents = SceneManager.recipes["Yellow Sponge Cake"].duplicate()
	check(player.try_interact_tool() and player.held_consumable.item == "cakePan_Baked", "Take the baked cake from the real oven")
	guidance._physics_process(0.016)
	check(guidance.cake_arrow.visible and not guidance.bag_arrows.any(func(arrow: Node3D): return arrow.visible), "Baked cake in hand points only to the cake plate")
	player.camera.look_at(kitchen.get_node("DecorationCake").global_position)
	guidance._physics_process(0.016)
	await capture("cake-plate")
	var cake := aim_at("DecorationCake") as DecoratableCake
	check(player.try_interact_reusable() and cake.baked and player.held_consumable == null, "Place the baked cake through the real player interaction")
	guidance._physics_process(0.016)
	check(not guidance.cake_arrow.visible and guidance.bag_arrows.all(func(arrow: Node3D): return arrow.visible), "Placing the cake reveals the three frosting-bag arrows")
	player.camera.global_position = Vector3(-44.2, 4, -17.5)
	player.camera.look_at(Vector3(-47.8, 2.7, -17.4))
	guidance._physics_process(0.016)
	await capture("frosting-bags")

	for index in 3:
		var bag := aim_at(["PipingBagWhite", "PipingBagPink", "PipingBagRed"][index]) as ReusableItem
		check(player.try_interact_reusable() and player.held_reusable_item == bag, "Pick up %s" % bag.true_item)
		guidance._physics_process(0.016)
		check(guidance.cake_arrow.visible and not guidance.bag_arrows.any(func(arrow: Node3D): return arrow.visible), "An unused bag in hand points back to the cake")
		aim_at("DecorationCake")
		check(player.try_interact_reusable(), "Apply %s" % bag.true_item)
		bag.return_home()
		player.held_reusable_item = null
		guidance._physics_process(0.016)
		check(not guidance.bag_arrows[index].visible, "Used %s no longer has an arrow" % bag.true_item)
		var remaining: int = guidance.bag_arrows.filter(func(arrow: Node3D): return arrow.visible).size()
		check(remaining == 2 - index, "Only unfinished frosting steps remain highlighted")
	check(cake.is_complete() and not guidance.cake_arrow.visible, "All arrows disappear when frosting is finished")

	aim_at("RecipeTin")
	player.recipe_card_view.show()
	guidance._physics_process(0.016)
	check(not guidance.hover_name.visible, "Recipe close-up hides world hints")
	player.recipe_card_view.hide()
	player.photo.make_current()
	guidance._physics_process(0.016)
	check(not guidance.hover_name.visible, "Photo camera hides world hints")
	player.camera.make_current()
	SceneManager._completion_cutscene_started = true
	guidance._physics_process(0.016)
	check(not guidance.hover_name.visible, "Story playback hides world hints")
	SceneManager._completion_cutscene_started = false
	print("Kitchen guidance: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	get_tree().quit(1 if failures else 0)
