extends "res://tests/kitchen_usability_test.gd"

func held_reusables() -> Array[Node]:
	return player.hand_socket.get_children().filter(func(node: Node): return node is ReusableItem)

func photograph_reveal(active: bool) -> void:
	# These are the same global texture transitions used by the photo camera
	# and its timeout, including when an ingredient remains in the hand.
	SceneManager.change_texture.emit(active)

func check_home(item: ReusableItem, parent: Node, pose: Transform3D, layer: int, mask: int) -> void:
	check(not item.is_held and item.get_parent() == parent, "%s returns to the counter parent" % item.true_item)
	check(item.global_transform.is_equal_approx(pose), "%s returns to its original counter position and size" % item.true_item)
	check(item.collision_layer == layer and item.collision_mask == mask, "%s can be picked up again after return" % item.true_item)
	check(not held_reusables().has(item), "%s leaves no sprite attached to the hand" % item.true_item)

func run_case(source: String, return_during_photo: bool) -> void:
	setup_kitchen(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var item := kitchen.get_node(source) as ReusableItem
	var parent := item.get_parent()
	var pose := item.global_transform
	var layer := item.collision_layer
	var mask := item.collision_mask
	var child_count := item.get_child_count()
	var resting_sprite := item.sprite.position
	var click_area := item.collision_shape.transform
	item.set_hovered(true)
	item.hover_float._process(0.2)
	photograph_reveal(true)
	photograph_reveal(false)
	check(item.collision_shape.transform.is_equal_approx(click_area), "Changing a hovered bottle's appearance keeps its click area stationary")
	item.set_hovered(false)
	item.hover_float.reset()
	check(item.sprite.position.is_equal_approx(resting_sprite), "Photo reveal preserves the bottle's resting sprite position")
	for cycle in 3:
		aim_at(source)
		check(player.try_interact_reusable() and player.held_reusable_item == item, "Pick up %s, cycle %d" % [source, cycle])
		aim_at("mixer")
		check(player.try_interact_tool(), "Pour %s into the mixer" % source)
		player.update_pouring(0.016)
		photograph_reveal(true)
		if not return_during_photo:
			photograph_reveal(false)
		check(item.home_parent == parent and item.home_transform.is_equal_approx(pose), "Photo reveal preserves %s's counter return target" % source)
		check(item.collision_layer == 0 and item.collision_mask == 0, "Photo reveal keeps held items out of click raycasts")
		check(item.get_child_count() == child_count, "Photo reveal does not duplicate hover controllers")
		if cycle % 2 == 0:
			# Switching directly to a disposable ingredient returns the bottle.
			aim_at("flourJar")
			check(player.try_interact_static() and is_instance_valid(player.held_consumable), "Switch from %s to a flour scoop" % source)
			check(player.held_reusable_item == null and held_reusables().is_empty(), "A flour scoop never shares the hand with a leftover bottle")
		else:
			# Switching directly between two reusable bottles follows the same rule.
			var other_name := "vanilla" if source != "vanilla" else "milkCarton"
			var other := aim_at(other_name) as ReusableItem
			check(player.try_interact_reusable() and player.held_reusable_item == other, "Switch from %s to %s" % [source, other_name])
			check(held_reusables().size() == 1 and held_reusables().has(other), "Only the newly selected bottle remains in the hand")
		check_home(item, parent, pose, layer, mask)
		if item.get_parent() != parent:
			# Stop after the original failure instead of cascading into missing-node errors.
			break
		if return_during_photo:
			photograph_reveal(false)
			check_home(item, parent, pose, layer, mask)
		player.camera.look_at(player.camera.global_position + Vector3(0, 1, -1))
		player.interaction_raycast.force_raycast_update()
		check(player.try_interact_reusable(), "Return the replacement item")
		await get_tree().process_frame
		check(player.held_consumable == null and player.held_reusable_item == null and player.hand_socket.get_child_count() == 0, "All hand visuals clear after returning both items")
	kitchen.free()

func run_real_photo_case(source: String, return_during_photo: bool) -> void:
	setup_kitchen(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var item := aim_at(source) as ReusableItem
	var parent := item.get_parent()
	var pose := item.global_transform
	var layer := item.collision_layer
	var mask := item.collision_mask
	check(player.try_interact_reusable(), "Pick up %s before a real photograph" % source)
	aim_at("mixer")
	check(player.try_interact_tool(), "Pour before a real photograph")
	player.update_pouring(0.016)
	var photo_key := InputEventKey.new()
	photo_key.physical_keycode = KEY_C
	photo_key.pressed = true
	player._input(photo_key)
	check(player.photo.is_current(), "C enters the real photo camera while a bottle is held")
	if return_during_photo:
		aim_at("flourJar")
		check(player.try_interact_static(), "Switch ingredients while the real photo is pending")
	await get_tree().create_timer(0.65).timeout
	check(player.camera.is_current(), "The real photo timeout restores the play camera")
	if not return_during_photo:
		aim_at("flourJar")
		check(player.try_interact_static(), "Switch ingredients after the real photo finishes")
	check_home(item, parent, pose, layer, mask)
	check(held_reusables().is_empty(), "The real photo cycle leaves only the selected flour scoop in hand")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dual-return-%s.png" % source)
	kitchen.free()

func run() -> void:
	for source in ["milkCarton", "vanilla", "salt", "pepper"]:
		for return_during_photo in [false, true]:
			await run_case(source, return_during_photo)
	if "--real-photo" in OS.get_cmdline_user_args():
		await run_real_photo_case("milkCarton", false)
		await run_real_photo_case("vanilla", true)
	print("Reusable return flow: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
