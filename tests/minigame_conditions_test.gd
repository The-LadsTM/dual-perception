extends Node

var failures := 0
var cutscene_calls := 0
var cake: DecoratableCake
var oven: ToolSprite
var wall: DecorationWall
var box: DecorationBox
var table: DiningTable
var cabinet: ChinaCabinet

func _ready() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func play_cutscene_2() -> void:
	cutscene_calls += 1

func press_gallery() -> void:
	var event := InputEventAction.new()
	event.action = "gallery"
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame

func open_gallery() -> void:
	if SceneManager.get_node("photobook").visible:
		await press_gallery()
	await press_gallery()
	await get_tree().create_timer(0.7).timeout

func bake(contents: Dictionary) -> void:
	SceneManager.bowl_contents.assign(contents)
	oven.full = 1
	oven.start_oven()
	check(not oven.baked, "Starting a new bake clears the old baked state")
	oven.timer.stop()
	oven._on_timer_timeout()
	var pan: Consumable = oven.get_bowl()
	check(pan.item == "cakePan_Baked" and pan.recipe_contents == contents, "Oven carries the baked recipe with its cake pan")
	cake.decorate(pan.item, pan.recipe_contents)
	pan.free()

func frost_all() -> void:
	# Frosting order is unrestricted; all three distinct bags are required.
	for bag in ["pipingBag_Red", "pipingBag_White", "pipingBag_Pink"]:
		cake.decorate(bag)

func run() -> void:
	get_tree().current_scene = self
	SceneManager.start_game()
	cake = load("res://prefabs/decoratable_cake.tscn").instantiate()
	cake.name = "DecorationCake"
	add_child(cake)
	oven = load("res://scenes/tool_sprite.tscn").instantiate()
	oven.name = "oven"
	oven.objectName = "oven"
	add_child(oven)
	var station := load("res://prefabs/decoration_station.tscn").instantiate() as Node3D
	add_child(station)
	wall = station.get_node("DecorationWall")
	box = station.get_node("DecorationBox")
	var setting := load("res://prefabs/dining_table_setting.tscn").instantiate() as Node3D
	add_child(setting)
	table = setting.get_node("DiningTable")
	cabinet = setting.get_node("ChinaCabinet")
	check(SceneManager.evaluate_tasks() == {"cake": false, "banners": false, "table": false}, "All three unfinished tasks fail independently")
	check(not SceneManager.check_correct() and cutscene_calls == 0, "Unfinished work does not trigger the ending")

	var recipe: Dictionary = SceneManager.recipes["Yellow Sponge Cake"].duplicate()
	var ingredients := recipe.keys()
	ingredients.reverse()
	for ingredient in ingredients:
		for count in recipe[ingredient]:
			SceneManager.add_to_bowl(ingredient)
	check(SceneManager.recipe_matches(SceneManager.bowl_contents), "Recipe succeeds in reverse ingredient order")
	var wrong := recipe.duplicate()
	wrong["pepperShaker"] = 1
	check(not SceneManager.recipe_matches(wrong), "An extra unlisted ingredient fails")
	wrong = recipe.duplicate()
	wrong.erase("butter")
	check(not SceneManager.recipe_matches(wrong), "A missing ingredient fails")
	wrong = recipe.duplicate()
	wrong["flour"] = 2
	check(not SceneManager.recipe_matches(wrong), "A wrong quantity fails")
	cake.decorate("pipingBag_White")
	check(not cake.frosted and not SceneManager.check_cake(), "An unbaked cake cannot be frosted or succeed")
	bake(recipe)
	check(not SceneManager.check_cake(), "A baked cake without frosting fails")
	cake.decorate("pipingBag_White")
	cake.decorate("pipingBag_White")
	check(not SceneManager.check_cake(), "Using one bag repeatedly cannot replace all three bags")
	cake.decorate("pipingBag_Pink")
	check(not SceneManager.check_cake(), "Missing red piping still fails")
	cake.decorate("pipingBag_Red")
	check(SceneManager.check_cake() and cake.base.visible and cake.bottom.visible and cake.top.visible and cake.ribbon.visible, "Exact recipe and three bags produce the complete successful cake")
	for omitted in ["pipingBag_White", "pipingBag_Pink", "pipingBag_Red"]:
		bake(recipe)
		for bag in ["pipingBag_White", "pipingBag_Pink", "pipingBag_Red"]:
			if bag != omitted:
				cake.decorate(bag)
		check(not SceneManager.check_cake(), "Omitting %s fails" % omitted)
	bake(wrong)
	frost_all()
	SceneManager.bowl_contents.assign(recipe)
	check(not SceneManager.check_cake(), "Fixing the mixer later cannot change the recipe already baked into this cake")
	cake.changeTexture(true)
	check(cake.real.visible and not cake.base.visible and cutscene_calls == 0, "Camera reveals a bad cake without submitting the other tasks")
	cake.changeTexture(false)
	check(cake.base.visible and cake.bottom.visible and cake.top.visible and cake.ribbon.visible and not cake.real.visible, "Leaving camera restores the decorated view")
	bake(recipe)
	frost_all()
	cake.changeTexture(true)
	check(SceneManager.check_cake() and not cake.real.visible and cutscene_calls == 0, "Correct cake remains correct even when other tasks are unfinished")
	cake.changeTexture(false)

	# Force alternate banner art to catch visible-letter/hidden-ID mismatches.
	for pair in ["H_P", "A_Y", "R_T", "B_D"]:
		SceneManager.pair_dict[pair] = true
	var banners: Array[DecorationItem] = []
	for index in 13:
		banners.append(box.draw_item())
	var banner_completed := [0]
	wall.completed.connect(func(): banner_completed[0] += 1)
	banners.reverse()
	for slot in wall.slots:
		for item in banners:
			if not item.placed and item.displayed_letter() == slot.item_id:
				wall.try_place(item, slot.global_position)
				break
	check(not SceneManager.check_banners() and wall.attached_balloons.is_empty() and banner_completed[0] == 0, "Normal-view HAPPY BIRTHDAY fails when the camera reveals a different phrase")
	for item in banners:
		item.changeTexture(true)
	check(not SceneManager.check_banners(), "Opening the camera confirms the same incorrect true phrase")
	for item in banners:
		wall.take_item(item)
		item.changeTexture(false)
	for slot in wall.slots:
		for item in banners:
			if not item.placed and item.camera_letter() == slot.item_id:
				wall.try_place(item, slot.global_position)
				break
	check(SceneManager.check_banners() and banner_completed[0] == 1, "The camera's true HAPPY BIRTHDAY succeeds")
	check(wall.slots[0].occupant.camera_letter() == "H" and wall.slots[0].occupant.displayed_letter() != "H", "True success can look different outside the camera")
	# Identical true letters may trade places, regardless of source marker.
	for letter in ["H", "A", "P", "Y"]:
		var matches: Array[DecorationSlot] = []
		for slot in wall.slots:
			if slot.occupant.camera_letter() == letter:
				matches.append(slot)
		var one := wall.take_item(matches[0].occupant)
		var two := wall.take_item(matches[1].occupant)
		wall.try_place(one, matches[1].global_position)
		wall.try_place(two, matches[0].global_position)
		check(SceneManager.check_banners(), "Both real %s pennants are interchangeable" % letter)
	for item in banners:
		item.changeTexture(true)
	check(SceneManager.check_banners(), "Camera reveal does not change an already correct true arrangement")
	for item in banners:
		item.changeTexture(false)
	check(SceneManager.check_banners(), "Leaving the camera preserves the same true result")

	var first := wall.take_item(wall.slots[0].occupant)
	check(not SceneManager.check_banners(), "A missing banner fails")
	var second := wall.take_item(wall.slots[1].occupant)
	wall.try_place(first, wall.slots[1].global_position)
	wall.try_place(second, wall.slots[0].global_position)
	check(not SceneManager.check_banners(), "All letters present in the wrong order fail")
	wall.take_item(first)
	wall.take_item(second)
	wall.try_place(first, wall.slots[0].global_position)
	wall.try_place(second, wall.slots[1].global_position)
	check(SceneManager.check_banners(), "Rearranging banners can restore success")

	# Decoration is unfinished until every balloon is inflated and on this wall.
	check(not wall.is_fully_decorated(), "All banners alone cannot finish decoration")
	var supply := station.get_node("BalloonWeight") as BalloonSupply
	var front: float = (wall.get_node("CollisionShape3D").shape as BoxShape3D).size.z * 0.5
	for index in wall.balloon_target_count:
		var balloon := supply.draw_balloon()
		balloon.inflate()
		await get_tree().create_timer(0.5).timeout
		check(not wall.is_fully_decorated(), "A balloon that is not attached cannot finish decoration")
		check(wall.try_place_balloon(balloon, wall.to_global(Vector3(-1.8 + index * 0.35, -1, front))), "Attach balloon %d to the wall" % (index + 1))
		check(wall.is_fully_decorated() == (index == wall.balloon_target_count - 1), "Decoration requires all ten attached balloons (got %d)" % (index + 1))

	check(table.slots.size() == 4 and table.get_node_or_null("PlaceSettings/SeatHead") == null, "Door-side fifth place setting is removed")
	check(TableSettingItem.variants_for("placecard").size() == 4 and not "Mary" in TableSettingItem.variants_for("placecard"), "Only the four required guests are dealt")
	var guests := {"SeatNorthWest": "Amber", "SeatNorthEast": "Clay", "SeatSouthWest": "Diane", "SeatSouthEast": "Lindsey"}
	for slot in table.slots:
		check(slot.expected_guest == guests[String(slot.name)], "Seat %s has the requested guest" % slot.name)
		check((slot.position.z > 0) == (slot.expected_guest in ["Amber", "Clay"]), "Kitchen-facing left side has Amber and Clay")
		check((slot.position.x < 0) == (slot.expected_guest in ["Amber", "Diane"]), "Kitchen-facing far side has Amber and Diane")
	for kind in TableSettingItem.TAKE_ORDER:
		var stack := cabinet.take_stack()
		check(stack != null and stack.items.size() == 4, "Cabinet supplies four %s items" % kind)
		if stack == null:
			break
		while not stack.is_empty():
			var item := stack.pop_top()
			for slot in table.slots:
				if slot.accepts(kind) and (kind != "placecard" or slot.expected_guest == item.variant):
					check(table.place(slot, item), "Place required %s" % kind)
					break
		stack.free()
		if kind != "placecard":
			check(not SceneManager.check_table(), "Missing name cards prevent table success")
	await get_tree().create_timer(0.2).timeout
	check(SceneManager.check_table(), "Four complete settings with correct guest positions succeed")
	var card_a: TableSettingItem = table.slots[0].layers["placecard"]
	var card_b: TableSettingItem = table.slots[1].layers["placecard"]
	var saved_name := card_a.variant
	card_a.variant = card_b.variant
	card_b.variant = saved_name
	check(not SceneManager.check_table(), "Swapped names fail even with every dish and utensil present")
	card_b.variant = card_a.variant
	card_a.variant = saved_name
	for kind in TableSettingItem.KIND_ORDER:
		var item: TableSettingItem = table.slots[0].layers[kind]
		table.slots[0].layers.erase(kind)
		check(not SceneManager.check_table(), "Missing %s at any seat fails" % kind)
		table.slots[0].layers[kind] = item
	check(SceneManager.evaluate_tasks() == {"cake": true, "banners": true, "table": true}, "Three task results are all true only when every rule passes")
	check(SceneManager.check_correct() and cutscene_calls == 0, "All three successes wait for gallery submission")
	SceneManager._process(0.5)
	check(cutscene_calls == 0, "Periodic checks cannot start the ending")
	await open_gallery()
	check(cutscene_calls == 1, "G opens the gallery and starts the completion cutscene")
	check(SceneManager.check_correct() and cutscene_calls == 1, "Repeated checks do not replay the cutscene")
	check(SceneManager.print_task_results(false) == {"cake": true, "banners": true, "table": true}, "Automatic debug check reports independent task states")
	# All three activities are physically finished; vary only correctness.
	var first_banner: DecorationItem = wall.slots[0].occupant
	var first_card: TableSettingItem = table.slots[0].layers["placecard"]
	var guest := first_card.variant
	var letter := first_banner.item_id
	for mask in 8:
		SceneManager.start_game()
		cutscene_calls = 0
		cake.baked = true
		cake.recipe_contents = recipe.duplicate() if mask & 1 else wrong.duplicate()
		first_banner.placed = true
		first_banner.reveal = true
		first_banner.item_id = letter if mask & 2 else "A"
		first_banner.change_animation()
		first_card.variant = guest if mask & 4 else "Wrong guest"
		var expected := int(bool(mask & 1)) + int(bool(mask & 2)) + int(bool(mask & 4)) >= 2
		check(SceneManager.all_tasks_finished(), "Incorrect work still counts as finished (combination %d)" % mask)
		SceneManager._process(0.5)
		check(cutscene_calls == 0, "Finished tasks never auto-submit (combination %d)" % mask)
		check(SceneManager.check_correct() == expected and cutscene_calls == 0, "Checking correctness is read-only (combination %d)" % mask)
		await open_gallery()
		check(cutscene_calls == 1 and SceneManager.good_end == expected, "G selects the camera-correct success or failure ending (combination %d)" % mask)
		check(SceneManager.check_correct() == expected, "Scrapbook uses the same finished-and-successful rule (combination %d)" % mask)
		SceneManager._process(0.5)
		SceneManager.check_correct()
		check(cutscene_calls == 1 and SceneManager.good_end == expected, "Polling never duplicates or changes the selected ending (combination %d)" % mask)

	# Two correct tasks may not bypass an unfinished third activity.
	cake.recipe_contents = recipe.duplicate()
	first_banner.item_id = letter
	first_banner.change_animation()
	first_card.variant = guest
	for unfinished in ["cake", "banners", "table"]:
		SceneManager.start_game()
		cutscene_calls = 0
		if unfinished == "cake":
			cake.ribbon_piped = false
		elif unfinished == "banners":
			first_banner.placed = false
		else:
			table.slots[0].layers.erase("placecard")
		SceneManager._process(0.5)
		await open_gallery()
		check(not SceneManager.all_tasks_finished() and not SceneManager.check_correct() and cutscene_calls == 0, "G cannot bypass unfinished %s" % unfinished)
		cake.ribbon_piped = true
		first_banner.placed = true
		table.slots[0].layers["placecard"] = first_card
		SceneManager._process(0.5)
		check(cutscene_calls == 0, "Finishing %s does not submit an already open gallery" % unfinished)
		await open_gallery()
		check(cutscene_calls == 1, "Opening the gallery after finishing %s starts the ending" % unfinished)

	# Reproduce the reported case: even three correct tasks cannot submit while
	# one of the ten balloons is back in the player's hand.
	SceneManager.start_game()
	cutscene_calls = 0
	var held_balloon := wall.take_item(wall.attached_balloons[0]) as PartyBalloon
	var hand := Marker3D.new()
	add_child(hand)
	held_balloon.hold(hand)
	await open_gallery()
	SceneManager._process(0.5)
	check(not SceneManager.all_tasks_finished() and not SceneManager.check_correct() and cutscene_calls == 0, "Nine attached balloons and one held balloon block the ending")
	check(wall.try_place_balloon(held_balloon, wall.to_global(Vector3(0, -1, front))), "Return the held balloon to the wall")
	SceneManager._process(0.5)
	check(cutscene_calls == 0, "Reattaching the tenth balloon still waits for G")
	await open_gallery()
	check(cutscene_calls == 1, "Opening the gallery after reattaching the balloon starts the ending")
	hand.queue_free()

	# A new round resets the latch. Active dialogue delays, rather than loses,
	# an eligible transition; pure evaluation/reporting still have no side effects.
	SceneManager.start_game()
	cutscene_calls = 0
	cake.baked = true
	first_banner.placed = true
	first_card.variant = "Wrong guest"
	SceneManager.evaluate_tasks()
	SceneManager.print_task_results(false)
	check(cutscene_calls == 0, "Reading or printing individual task results never starts story playback")
	Dialogic.start("opening", "first_pov")
	await get_tree().process_frame
	await open_gallery()
	SceneManager._process(0.5)
	check(cutscene_calls == 0, "Gallery submission does not interrupt an active timeline")
	Dialogic.end_timeline()
	for frame in 180:
		if Dialogic.current_timeline == null:
			break
		await get_tree().physics_frame
	check(Dialogic.current_timeline == null, "The opening timeline and its closing transition finish")
	SceneManager._process(0.5)
	check(cutscene_calls == 0, "Dialogue finishing cannot automatically submit the tasks")
	await open_gallery()
	check(cutscene_calls == 1 and SceneManager.good_end, "Opening the gallery after dialogue ends starts the correct ending")
	SceneManager.ending_reached = true
	SceneManager._process(0.5)
	check(cutscene_calls == 1, "The final-photo stage cannot restart the completion cutscene")

	print("Minigame conditions: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
