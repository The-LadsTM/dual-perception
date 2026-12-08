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
	check(SceneManager.check_banners() and wall.attached_balloons.is_empty() and banner_completed[0] == 1, "HAPPY BIRTHDAY succeeds with no balloon requirement")
	check(wall.slots[0].occupant.item_id != "H", "A visible H can succeed even when its hidden original ID is P")
	# Identical visible letters from different inventory slots may trade places.
	for letter in ["H", "A", "P", "Y"]:
		var matches: Array[DecorationSlot] = []
		for slot in wall.slots:
			if slot.occupant.displayed_letter() == letter:
				matches.append(slot)
		var one := wall.take_item(matches[0].occupant)
		var two := wall.take_item(matches[1].occupant)
		wall.try_place(one, matches[1].global_position)
		wall.try_place(two, matches[0].global_position)
		check(SceneManager.check_banners(), "Both %s pennants are interchangeable" % letter)
	for item in banners:
		item.changeTexture(true)
	check(not SceneManager.check_banners(), "Revealing a visibly wrong phrase cannot retain success")
	for item in banners:
		wall.take_item(item)
	for slot in wall.slots:
		for item in banners:
			if not item.placed and item.displayed_letter() == slot.item_id:
				wall.try_place(item, slot.global_position)
				break
	check(SceneManager.check_banners(), "Rearranging the revealed letters restores the readable phrase")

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
	check(SceneManager.check_correct() and cutscene_calls == 0, "All three successes only print results without triggering a cutscene")
	check(SceneManager.check_correct() and cutscene_calls == 0, "Repeated checks remain console-only")
	check(SceneManager.print_task_results(false) == {"cake": true, "banners": true, "table": true}, "Automatic debug check reports independent task states")
	print("Minigame conditions: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures else 0)
