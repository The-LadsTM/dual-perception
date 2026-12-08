extends Node

var failures: int = 0
var view_normal := Vector3.BACK

@onready var root: Window = get_tree().root

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func click(player: Node3D, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	player._unhandled_input(event)

func aim(player: Node3D, point: Vector3) -> void:
	player.camera.global_position = point + Vector3.UP + view_normal * 2.0
	player.camera.look_at(point)
	player.interaction_raycast.force_raycast_update()


func aim_item(player: Node3D, item: DecorationItem) -> void:
	aim(player, item.sprite.global_position)
	var pose := item.sprite.global_transform
	if item.sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED:
		pose.basis = player.camera.global_basis.orthonormalized().scaled(item.sprite.global_basis.get_scale())
	var image := item.sprite.texture.get_image()
	if image.is_compressed():
		image.decompress()
	for y_fraction in [0.25, 0.35, 0.45, 0.55, 0.15, 0.65]:
		for x_fraction in [0.5, 0.4, 0.6]:
			var pixel := Vector2(int(image.get_width() * x_fraction), int(image.get_height() * y_fraction))
			if image.get_pixelv(pixel).a < 0.5:
				continue
			var point := item.sprite.get_item_rect().position + pixel
			aim(player, pose * (Vector3(point.x, -point.y, 0) * item.sprite.pixel_size))
			return
	check(false, "Decoration has a visible pixel to click")


func run() -> void:
	# Keep real player dispatch and station assets without unrelated house
	# furniture, dialogue, or ingredient randomization obscuring the test ray.
	var kitchen := Node3D.new()
	var player := load("res://scenes/player.tscn").instantiate() as Player
	player.name = "Player"
	player.position = Vector3(0, 1.65, 6)
	player.set_physics_process(false)
	kitchen.add_child(player)
	var station := load("res://prefabs/decoration_station.tscn").instantiate() as Node3D
	kitchen.add_child(station)
	var milk := load("res://prefabs/reusable_item.tscn").instantiate() as ReusableItem
	milk.name = "milkCarton"
	milk.true_item = "milkCarton"
	milk.position = Vector3(20, 2, 0)
	kitchen.add_child(milk)
	root.add_child(kitchen)
	get_tree().current_scene = kitchen
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.set_physics_process(false)
	var interaction: Node = player.get_node("DecorationInteraction")
	interaction.set_physics_process(false)
	var wall := station.get_node("DecorationWall") as DecorationWall
	var box := station.get_node("DecorationBox") as DecorationBox
	var eye_position_before: Vector3 = player.camera.position
	var fov_before: float = player.camera.fov
	player.enter_wall_interaction(wall)
	var focus := wall.get_focus_target()
	check(is_equal_approx(player.camera.global_position.y, focus.y), "Wall focus places eyes between the two banner rows")
	check((-player.camera.global_basis.z).normalized().dot((focus - player.camera.global_position).normalized()) > 0.999, "Wall focus looks at the midpoint between the rows")
	check(is_equal_approx(player.camera.fov, wall.focus_fov), "Wall focus uses the decoration viewing angle")
	for slot in wall.slots:
		player.camera.look_at(slot.global_position)
		player.interaction_raycast.force_raycast_update()
		check(player.interaction_raycast.get_collider() == wall, "Marker %s reachable from wall focus (hit %s, distance %.2f)" % [slot.name, player.interaction_raycast.get_collider(), player.camera.global_position.distance_to(slot.global_position)])
	player.exit_wall_interaction()
	check(player.camera.position.is_equal_approx(eye_position_before) and is_equal_approx(player.camera.fov, fov_before), "Leaving wall focus restores normal eye position and field of view")
	check(wall.slots.size() == 13, "Only banner markers remain")
	check(wall.get_node_or_null("BalloonSlots") == null, "No fixed balloon markers")
	check(box.banner_bag.size() == 13, "Box contains only banner inventory")
	var supply := station.get_node("BalloonWeight") as BalloonSupply
	check(supply.variants.size() == 10, "Weight supplies ten balloons")
	check(player.get_node_or_null("DecorationInteraction/HUD") == null, "No reticle or instructional HUD")
	check(wall.get_node_or_null("Instructions") == null, "No wall instructions")
	var tape_sizes: Array[Vector3] = []
	for slot in wall.slots:
		if slot.kind == "banner":
			check(slot.get_child_count() == 1 and slot.tape.get_child_count() == 2, "Banner markers show crossed tape")
			tape_sizes.append(slot.tape.get_child(0).mesh.size)
		else:
			check(slot.tape == null and slot.get_child_count() == 0, "Balloon markers have no tape or ghosts")
	check(not tape_sizes[0].is_equal_approx(tape_sizes[1]), "Tape shapes vary between banner markers")
	var completed_count := [0]
	wall.completed.connect(func(): completed_count[0] += 1)
	await test_balloons(player, interaction, station, wall, supply, 0, 1)
	check(box.banner_bag.size() == 13 and wall.attached_balloons.size() == 1, "A balloon can be fully placed before taking any banners")
	var initial_balloon_count: int = wall.attached_balloons.size()
	var letters: Array[String] = []
	for index in 13:
		aim(player, box.global_position)
		check(player.interaction_raycast.get_collider() == box, "Box is reachable by the player's ray")
		interaction._physics_process(0.016)
		check(box._hovered, "Looking at box tracks hover")
		click(player, true)
		click(player, false)
		var item: DecorationItem = interaction.held_item
		check(is_instance_valid(item), "Click box should hold a decoration")
		if item == null:
			break
		check(item.get_parent() == player.hand_socket, "Decoration shares player's hand socket")
		check(item.kind == "banner", "Box only supplies banners")
		if index < 13:
			letters.append(item.item_id)
		var target: DecorationSlot
		for slot in wall.slots:
			if slot.accepts(item):
				if target == null or slot.item_id != item.item_id:
					target = slot
		check(target != null, "Every draw can use an empty marker of its category")
		if index == 0:
			check(target.item_id != item.item_id, "A banner may use a different letter's marker")
		aim(player, supply.global_position + Vector3.UP * 0.3)
		click(player, true)
		check(interaction.held_item == item, "Held banner blocks a balloon draw")
		aim(player, wall.to_global(Vector3(0, -1.5, 0.1)))
		click(player, true)
		check(interaction.held_item == item and not item.placed, "Banner cannot attach away from its markers")
		aim(player, target.global_position)
		var before: Vector3 = item.global_position
		var floating_position: Vector3 = target.global_position + target.global_basis.z * DecorationItem.HOVER_DISTANCE
		interaction._physics_process(0.016)
		check(not box._hovered, "Looking away clears box hover")
		check(interaction.target_slot == target, "Empty category marker attracts the held decoration")
		check(item.global_position.distance_to(floating_position) < before.distance_to(floating_position), "Hover lerps toward the marker")
		check(not item.global_position.is_equal_approx(floating_position), "First hover frame does not teleport")
		click(player, false)
		check(interaction.held_item == item and not item.placed, "Release does not attach the hovering decoration")
		for frame in 60:
			interaction._physics_process(0.016)
		check(item.global_position.distance_to(floating_position) < 0.001, "Hover converges just in front of the marker")
		check(absf(item.global_basis.get_scale().x - DecorationItem.HOVER_SCALE) < 0.001, "Floating decoration is slightly larger")
		# Moving off the wall smoothly returns the same item to the hand.
		aim(player, box.global_position)
		for frame in 60:
			interaction._physics_process(0.016)
		check(item.position.distance_to(DecorationItem.HELD_POSITION) < 0.001, "Leaving marker returns item to hand")
		check(absf(item.scale.x - DecorationItem.HELD_SCALE) < 0.001, "Return restores held size")
		aim(player, target.global_position)
		interaction._physics_process(0.016)
		click(player, true)
		check(interaction.held_item == null, "New click confirms placement")
		check(target.occupant == item and item.get_parent() == target, "Item attaches to Marker3D")
		if target.kind == "banner":
			check(not target.tape.visible, "Placed banner covers its tape marker")
		check(item.transform.is_equal_approx(Transform3D.IDENTITY), "Snap uses marker rotation and scale")
		check(not wall.try_place(item, target.global_position), "Placed item cannot fill another marker")
		if index == 0:
			var count_before: int = wall.placed_count
			interaction.held_wall = null
			aim_item(player, item)
			click(player, true)
			check(interaction.held_item == item and not item.placed, "Empty-handed click takes the placed banner")
			check(item.get_parent() == player.hand_socket, "Removed banner returns to the player's hand")
			check(target.occupant == null and target.tape.visible, "Removal frees the marker and restores its original tape")
			check(wall.placed_count == count_before - 1, "Removing banner updates placement count")
			check(box.banner_bag.size() == 12 and box.drawn_banners == 1, "Removing banner does not change box inventory")
			click(player, false)
			check(interaction.held_item == item, "Release after pickup does not reattach banner")
			var destination: DecorationSlot
			for slot in wall.slots:
				if slot != target and slot.accepts(item):
					destination = slot
					break
			aim(player, destination.global_position)
			interaction._physics_process(0.016)
			click(player, true)
			check(destination.occupant == item and target.occupant == null, "Removed banner can move to a different marker")
			check(wall.placed_count == count_before, "Moving banner does not duplicate its placement")
	letters.sort()
	var expected: Array[String] = []
	for letter in "HAPPYBIRTHDAY":
		expected.append(letter)
	expected.sort()
	check(letters == expected, "Random draws contain every letter exactly once, including duplicates")
	check(box.draw_item() == null, "Empty box cannot generate extra decorations")
	check(wall.placed_count == 13 + initial_balloon_count and completed_count[0] == 0, "Mixed-up banner letters do not complete the task")
	var first: DecorationSlot = wall.slots[0]
	var original: DecorationItem = first.occupant
	aim_item(player, original)
	player.held_reusable_item = kitchen.get_node("milkCarton")
	click(player, true)
	check(first.occupant == original and interaction.held_item == null, "Holding a kitchen item prevents banner pickup")
	player.held_reusable_item = null
	click(player, true)
	check(interaction.held_item == original and wall.placed_count == 12 + initial_balloon_count, "Completed arrangement remains editable")
	var second: DecorationSlot = wall.slots[1]
	var second_item: DecorationItem = second.occupant
	aim(player, second.global_position)
	click(player, true)
	check(interaction.held_item == original and second.occupant == second_item, "Holding a banner prevents taking or replacing another")
	aim(player, first.global_position)
	click(player, true)
	check(wall.placed_count == 13 + initial_balloon_count and completed_count[0] == 0, "Reattachment restores banner count")
	check(box.draw_item() == null, "Rearranging banners cannot create more inventory")
	# Even after the final banner, return the same letter to the empty box,
	# redraw it, and attach it again without generating extra inventory.
	aim_item(player, first.occupant)
	var returned := first.occupant
	var returned_letter := returned.item_id
	returned.changeTexture(true)
	var returned_texture := returned.sprite.texture
	click(player, true)
	check(interaction.held_item == returned and wall.placed_count == 12 + initial_balloon_count, "All banners placed still permits pickup")
	aim(player, box.global_position)
	click(player, true)
	check(interaction.held_item == null and box.banner_bag.size() == 1 and box.drawn_banners == 12, "Clicking box returns held banner to inventory")
	check(not returned.visible and returned.get_parent() == box, "Returned banner is stored out of view in the box")
	check(not box.return_item(returned), "Returning the same banner twice is rejected")
	click(player, false)
	click(player, true)
	check(interaction.held_item == returned and returned.item_id == returned_letter and returned.sprite.texture == returned_texture and returned.visible, "Redraw returns the same banner and preserves its revealed artwork")
	check(box.banner_bag.is_empty() and box.drawn_banners == 13, "Redraw preserves finite banner inventory")
	aim(player, first.global_position)
	click(player, true)
	check(first.occupant != null and wall.placed_count == 13 + initial_balloon_count, "Returned banner can be attached again")
	await test_balloons(player, interaction, station, wall, supply, 1, 10)
	check(wall.placed_count == 23 and completed_count[0] == 0, "All decorations can be placed without completing a mixed-up banner phrase")
	var balloon := wall.attached_balloons[0]
	var variant := balloon.variant
	var old_position := balloon.global_position
	aim_item(player, balloon)
	click(player, true)
	check(interaction.held_item == balloon and not balloon.placed and balloon.state == PartyBalloon.State.INFLATED, "Completed arrangement allows balloon pickup")
	check(wall.attached_balloons.size() == 9 and wall.placed_count == 22, "Balloon pickup removes its old placement")
	check(balloon.sprite.texture == balloon.hand_texture() and is_equal_approx(balloon.sprite.position.y, 0.34), "Picked balloon restores hand art and body offset")
	check(balloon.variant == variant and balloon.sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "Picked balloon retains its color and faces player")
	aim(player, box.global_position)
	click(player, true)
	check(interaction.held_item == balloon and box.banner_bag.is_empty(), "Balloon cannot enter banner inventory")
	var new_point := wall.to_global(Vector3(2.5, -0.9, 0.1))
	aim(player, new_point)
	interaction._physics_process(0.016)
	click(player, false)
	check(interaction.held_item == balloon, "Release after balloon pickup does not reattach")
	click(player, true)
	check(interaction.held_item == null and balloon.state == PartyBalloon.State.ATTACHED, "Picked balloon can attach at another wall point")
	check(balloon.global_position.distance_to(old_position) > 0.1 and wall.attached_balloons.size() == 10 and wall.placed_count == 23, "Moving balloon changes position without duplicating inventory")
	check(balloon.sprite.texture.resource_path.ends_with("balloon_%d.png" % variant), "Reattached balloon restores matching string art")
	check(completed_count[0] == 0, "Moving a balloon does not change the banner result")
	# Use a lower-row banner whose artwork is not covered by a balloon.
	var completed_banner := wall.slots[8].occupant
	aim_item(player, completed_banner)
	click(player, true)
	check(interaction.held_item == completed_banner and wall.placed_count == 22, "Banners stay editable after all banners and balloons are complete")
	aim(player, box.global_position)
	click(player, true)
	check(interaction.held_item == null and box.banner_bag.size() == 1, "Completed arrangement's banner can return to box")
	var rotated := load("res://prefabs/decoration_station.tscn").instantiate() as Node3D
	root.add_child(rotated)
	rotated.position = Vector3(-20, 3, 12)
	rotated.rotation.y = 1.2
	var rotated_box := rotated.get_node("DecorationBox") as DecorationBox
	var rotated_wall := rotated.get_node("DecorationWall") as DecorationWall
	var extra := rotated_box.draw_item()
	for slot in rotated_wall.slots:
		if slot.accepts(extra):
			check(rotated_wall.try_place(extra, slot.global_position), "Rotated station supports snapping")
			break
	await test_actual_kitchen()
	print("Decoration flow: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	kitchen.free()
	rotated.free()
	get_tree().quit(1 if failures else 0)


func test_actual_kitchen() -> void:
	# Verify the moved/rotated station and coffee-table box with house colliders.
	# Disable only the opening dialogue, which is unrelated to decoration input.
	SceneManager.pair_dict["eggCarton_butter"] = false
	var kitchen := load("res://scenes/kitchen.tscn").instantiate() as Node3D
	kitchen.set_script(null)
	var player := kitchen.get_node("Player") as Player
	player.set_physics_process(false)
	root.add_child(kitchen)
	var interaction := player.get_node("DecorationInteraction")
	interaction.set_physics_process(false)
	var wall := kitchen.get_node("DecorationStation/DecorationWall") as DecorationWall
	var box := kitchen.get_node("DecorationStation/DecorationBox") as DecorationBox
	var supply := kitchen.get_node("DecorationStation/BalloonWeight") as BalloonSupply
	view_normal = wall.global_basis.z.normalized()
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.enter_wall_interaction(wall)
	check(is_equal_approx(player.camera.global_position.y, wall.get_focus_target().y), "Actual kitchen focus places the eyes between its two rows")
	for slot in wall.slots:
		player.camera.look_at(slot.global_position)
		player.interaction_raycast.force_raycast_update()
		check(player.interaction_raycast.get_collider() == wall, "Actual kitchen marker %s is reachable from the focus position" % slot.name)
	player.exit_wall_interaction()
	for slot in wall.slots:
		check(wall.try_place(box.draw_item(), slot.global_position), "Populate actual house banner wall")
	var balloons: Array[PartyBalloon] = []
	for index in 10:
		var balloon := supply.draw_balloon()
		balloon.inflate()
		balloons.append(balloon)
	await get_tree().create_timer(0.55).timeout
	for index in 10:
		check(wall.try_place_balloon(balloons[index], wall.to_global(Vector3(-2.4 + index * 0.48, -1.7, 0.1))), "Populate actual house balloons")
	check(wall.placed_count == 23, "Actual house arrangement is complete")
	var banner := wall.slots[0].occupant
	aim_item(player, banner)
	click(player, true)
	check(interaction.held_item == banner and wall.placed_count == 22, "Pick banner after completion in actual rotated house")
	aim(player, box.global_position)
	check(player.interaction_raycast.get_collider() == box, "Coffee-table box is reachable")
	click(player, true)
	check(interaction.held_item == null and box.banner_bag.size() == 1, "Return banner to coffee-table box")
	click(player, true)
	check(interaction.held_item == banner, "Redraw stored banner in actual kitchen")
	aim(player, wall.slots[0].global_position)
	click(player, true)
	check(interaction.held_item == null and wall.placed_count == 23, "Reattach banner in actual kitchen")
	var balloon := balloons[5]
	aim_item(player, balloon)
	click(player, true)
	check(interaction.held_item == balloon and wall.placed_count == 22, "Pick balloon in actual rotated house")
	aim(player, wall.to_global(Vector3(2.7, 1.0, 0.1)))
	click(player, true)
	check(interaction.held_item == null and balloon.state == PartyBalloon.State.ATTACHED and wall.placed_count == 23, "Reattach balloon at another actual wall position")
	kitchen.free()
	view_normal = Vector3.BACK


func test_balloons(player: Node3D, interaction: Node, station: Node3D, wall: DecorationWall, supply: BalloonSupply, start_index: int, end_index: int) -> void:
	var pump := station.get_node("BalloonPump") as BalloonPump
	for index in range(start_index, end_index):
		aim(player, supply.global_position + Vector3.UP * 0.3)
		check(player.interaction_raycast.get_collider() == supply, "Weight is reachable by the player's ray")
		click(player, true)
		click(player, false)
		var balloon: PartyBalloon = interaction.held_item as PartyBalloon
		check(balloon != null, "Weight gives a deflated balloon")
		if balloon == null:
			return
		var actual_art_colors := {1: "Pink", 2: "Pink", 3: "Green", 4: "Green", 5: "Pink"}
		var color: String = actual_art_colors[balloon.variant]
		var deflated_facing_mode := balloon.sprite.billboard
		check(balloon.state == PartyBalloon.State.DEFLATED, "Draw starts deflated")
		check(balloon.sprite.texture.resource_path.ends_with("balloon_deflated%s.png" % color), "Deflated color matches variant family")
		var left: int = supply.variants.size()
		click(player, true)
		check(interaction.held_item == balloon and supply.variants.size() == left, "Held balloon blocks extra draws")
		var arbitrary_point := wall.to_global(Vector3(-2.4 + index * 0.48, 0.45 + (index % 2) * 0.4, 0.1))
		aim(player, arbitrary_point)
		click(player, true)
		check(interaction.held_item == balloon and wall.attached_balloons.size() == index, "Deflated balloon cannot attach to wall")
		aim(player, pump.nozzle.global_position)
		check(player.interaction_raycast.get_collider() == pump, "Pump nozzle is reachable by player's ray")
		var before: Vector3 = balloon.global_position
		var floating := pump.nozzle.global_position + pump.nozzle.global_basis.z * DecorationItem.HOVER_DISTANCE
		interaction._physics_process(0.016)
		check(balloon.global_position.distance_to(floating) < before.distance_to(floating), "Deflated balloon lerps toward nozzle")
		check(not balloon.global_position.is_equal_approx(floating), "Nozzle hover does not teleport")
		for frame in 60:
			interaction._physics_process(0.016)
		check(balloon.global_position.distance_to(floating) < 0.001, "Nozzle hover settles at nozzle")
		check(balloon.global_basis.y.normalized().dot(pump.nozzle.global_basis.y.normalized()) < -0.999, "Deflated balloon turns upside down by 180 degrees at nozzle")
		check(balloon.sprite.billboard == deflated_facing_mode, "Nozzle hover preserves the deflated sprite's facing mode")
		click(player, false)
		check(pump.occupant == null and balloon.state == PartyBalloon.State.DEFLATED, "Release does not inflate")
		click(player, true)
		check(interaction.held_item == null and pump.occupant == balloon, "Inflation leaves balloon on pump")
		check(balloon.state == PartyBalloon.State.INFLATING, "Pump starts inflation animation")
		check(not wall.try_place_balloon(balloon, arbitrary_point), "Inflating balloon cannot attach")
		click(player, true)
		check(interaction.held_item == null and pump.occupant == balloon, "Cannot take balloon before inflation finishes")
		aim(player, supply.global_position + Vector3.UP * 0.3)
		click(player, true)
		check(interaction.held_item == null and supply.variants.size() == left, "Occupied pump blocks a second draw so hands stay free for retrieval")
		aim(player, pump.nozzle.global_position)
		await get_tree().create_timer(0.55).timeout
		check(balloon.state == PartyBalloon.State.INFLATED, "Inflation finishes")
		check(balloon.sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "Inflated balloon always faces the active camera")
		check(balloon.sprite.no_depth_test and balloon.sprite.render_priority > 0, "Inflated balloon draws above banners and cords")
		check(balloon.sprite.texture == balloon.hand_texture(), "Inflated pump image is the hand variant")
		check(balloon.sprite.scale.is_equal_approx(Vector3.ONE), "Inflation reaches full size")
		click(player, true)
		check(interaction.held_item == balloon and pump.occupant == null, "Click takes inflated balloon back to hand")
		check(balloon.get_parent() == player.hand_socket and balloon.sprite.texture == balloon.hand_texture(), "Hand keeps inflated no-string image")
		click(player, true)
		check(interaction.held_item == balloon and pump.occupant == null, "Inflated balloon cannot be pumped twice")
		aim(player, arbitrary_point)
		interaction._physics_process(0.016)
		check(interaction.target_slot == null, "Balloon wall preview uses no marker")
		for frame in 60:
			interaction._physics_process(0.016)
		var hit: Vector3 = player.interaction_raycast.get_collision_point()
		check(balloon.global_position.distance_to(wall.balloon_pose_at(hit, true).origin) < 0.001, "Balloon follows arbitrary wall point")
		click(player, false)
		check(interaction.held_item == balloon, "Wall preview needs a fresh click")
		click(player, true)
		check(interaction.held_item == null and balloon.state == PartyBalloon.State.ATTACHED, "Click attaches inflated balloon")
		check(balloon.sprite.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "Wall attachment keeps balloon facing player")
		check(balloon.sprite.no_depth_test and balloon.sprite.render_priority > wall.get_node("HappyString").render_priority, "Attached balloon and its string remain above banner cords")
		check(balloon.sprite.texture.resource_path.ends_with("balloon_%d.png" % balloon.variant), "Attached image includes ribbon and string")
		check(balloon.global_position.distance_to(wall.balloon_pose_at(hit).origin) < 0.001, "Attachment keeps exact chosen wall position")
		check(not wall.try_place_balloon(balloon, hit), "Attached balloon cannot be counted twice")
	if end_index == 10:
		var counts := [0, 0, 0, 0, 0]
		var pink: int = 0
		var green: int = 0
		for placed_balloon in wall.attached_balloons:
			counts[placed_balloon.variant - 1] += 1
			if placed_balloon.variant in [1, 2, 5]:
				pink += 1
			else:
				green += 1
		check(counts == [2, 2, 2, 2, 2] and pink == 6 and green == 4, "Variants 1–5 each occur twice, with six pink and four green")
		check(supply.draw_balloon() == null and supply.drawn_count == 10, "Weight cannot supply an eleventh balloon")
