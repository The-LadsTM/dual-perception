extends CanvasLayer

var player: Player
var photo_gallery = []
@onready var photo = $PhotoContainer/Photo
@onready var photo_cooldown = $Photo_cooldown
@onready var cooldown_bar = $CameraCooldownBar
var bowl_array = [];
var correct_array = []
var dining_table_set = false
var ending_reached:= false
var good_end := true
var task_results: Dictionary[String, bool] = {}
var _last_debug_results: Dictionary[String, bool] = {}
var _task_debug_time_left: float = 0.0

var bowl_contents: Dictionary[String, int] = {}
const RECIPE_INGREDIENT_TEXT: Dictionary = {
	"sugar": ["cup", "sugar"],
	"flour": ["cup", "flour"],
	"milkCarton": ["cup", "milk"],
	"saltShaker": ["teaspoon", "salt"],
	"eggCarton": ["", "egg"],
	"butter": ["stick", "butter"],
	"vanillaExtract": ["teaspoon", "vanilla extract"],
	"bakingPowder": ["teaspoon", "baking powder"],
}
var recipes: Dictionary[String, Dictionary] = { "Yellow Sponge Cake":
	{
		"sugar": 1,
		"flour": 3,
		"milkCarton": 1,
		"saltShaker": 1,
		"eggCarton": 3,
		"butter": 1,
		"vanillaExtract": 1,
		"bakingPowder": 1
	}
	
}

var pair_dict = { 
	"sugar_flour": false,
	"saltShaker_pepperShaker": false,
	"eggCarton_butter": true,
	"H_P": false,
	"A_Y": false,
	"R_T": false,
	"B_D": false,
	}

signal change_texture;
signal reveal_final;

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	start_game()
	Dialogic.signal_event.connect(on_dialogic_event)
	#print_debug("swapped")
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	cooldown_bar.value = 10 - $CameraCooldown.time_left
	if photo_gallery.size() > 0:
		photo.texture = ImageTexture.create_from_image(photo_gallery[photo_gallery.size()-1])
	if OS.is_debug_build():
		_task_debug_time_left -= delta
		if _task_debug_time_left <= 0.0:
			_task_debug_time_left = 0.5
			var scene := get_tree().current_scene
			if scene != null and scene.has_node("DecorationCake") and scene.has_node("DecorationStation/DecorationWall") and scene.has_node("DiningTableSetting/DiningTable"):
				print_task_results(false)

#func change_scene(from, to_scene_name: String):
	
func _input(event: InputEvent) -> void:
	# Escape
	if event.is_action_pressed("escape"):
		if get_tree().current_scene.name != "kitchen":
			return
		$GlobalPauseUI.get_node("PauseMenu").toggle_pause()

func add_to_gallery(pic):
	photo_gallery.append(pic);
	$PhotoContainer.visible = true
	$PhotoContainer/AnimationPlayer.play("show_photo")
	photo_cooldown.start()


func _on_photo_cooldown_timeout() -> void:
	$PhotoContainer.visible = false;


func _on_camera_cooldown_timeout() -> void:
	if player:
		player.retake = true

func get_random_item(true_item: String) -> String:
	for pair in pair_dict:
		if pair.contains(true_item):
			var string = pair.replace(true_item, "");
			string = string.remove_chars("_");
			if pair_dict[pair]:
				return string;
			else:
				return true_item;
	return true_item;

func swap_items():
	for pair in pair_dict:
		if randi() % 2:
			pair_dict[pair] = false
		else:
			pair_dict[pair] = true

func add_to_bowl(ingredient: String):
	bowl_array.append(ingredient)
	if bowl_contents.has(ingredient):
		bowl_contents[ingredient] += 1;
	else:
		bowl_contents.set(ingredient, 1)
	print_debug(bowl_contents)

func evaluate_tasks() -> Dictionary[String, bool]:
	task_results = {
		"cake": check_cake(),
		"banners": check_banners(),
		"table": check_table(),
	}
	dining_table_set = task_results["table"]
	return task_results.duplicate()


func check_correct() -> bool:
	var results := print_task_results()
	return results["cake"] and results["banners"] and results["table"]


func print_task_results(force: bool = true) -> Dictionary[String, bool]:
	var results := evaluate_tasks()
	var labels := {"cake": "Cake", "banners": "Banner", "table": "Table Setting"}
	for task in results:
		if force or not _last_debug_results.has(task) or _last_debug_results[task] != results[task]:
			print("[Minigame] %s: %s" % [labels[task], "SUCCESS" if results[task] else "FAIL"])
	_last_debug_results.assign(results)
	return results


func recipe_matches(contents: Dictionary) -> bool:
	var recipe: Dictionary = recipes["Yellow Sponge Cake"]
	# Counts, not insertion order; extra or substituted ingredients also fail.
	if contents.size() != recipe.size():
		return false
	for ingredient in recipe:
		if contents.get(ingredient, 0) != recipe[ingredient]:
			return false
	return true
	
func check_cake() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var cake := scene.get_node_or_null("DecorationCake") as DecoratableCake
	return cake != null and cake.is_complete() and recipe_matches(cake.recipe_contents)

func check_table() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var dining_table := scene.get_node_or_null("DiningTableSetting/DiningTable") as DiningTable
	return dining_table != null and dining_table.check_completion()
	
func get_recipe(title: String) -> String:
	if not recipes.has(title):
		return ""
	var lines := PackedStringArray()
	for ingredient in recipes[title]:
		var count: int = recipes[title][ingredient]
		var wording: Array = RECIPE_INGREDIENT_TEXT[ingredient]
		var unit: String = wording[0]
		var ingredient_name: String = wording[1]
		if unit.is_empty():
			lines.append("%d %s" % [count, ingredient_name if count == 1 else ingredient_name + "s"])
		else:
			lines.append("%d %s of %s" % [count, unit if count == 1 else unit + "s", ingredient_name])
	return "\n".join(lines)
	
func check_banners() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	var wall := scene.get_node_or_null("DecorationStation/DecorationWall") as DecorationWall
	return wall != null and wall.check_completion()
	
func check_banners_progress() -> bool:
	var phrase = ""
	var wall = get_tree().current_scene.get_node("DecorationStation/DecorationWall")
	for s in wall.slots:
		if s.occupant:
			phrase += s.occupant.displayed_letter()
	print_debug(phrase)
	return phrase != ""

func start_game():
	cooldown_bar.show()
	photo_gallery = []
	bowl_array = [];
	correct_array = []
	swap_items()
	bowl_contents = {}
	task_results.clear()
	dining_table_set = false
	_last_debug_results.clear()
	_task_debug_time_left = 0.0
	
func quit_game():
	cooldown_bar.hide()
	
func check_progress():
	return check_banners_progress()
	
func trigger_cutscene_2():
	get_tree().current_scene.play_cutscene_2()

func on_dialogic_event(arg: String):
	if arg == "cutscene_2":
		ending_reached = true;
		print_debug("ending reached")
	if arg == "end":
		get_tree().change_scene_to_file("res://scenes/credits.tscn")
	
