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
var _last_cake_diagnostic: String = ""
var _task_check_time_left: float = 0.0
var _completion_cutscene_started: bool = false
var _last_ending_status: String = ""
const REQUIRED_TASK_SUCCESSES: int = 2

var game_music = load("res://assets/Audio/pianoC_v1.wav")
var regame_music = load("res://assets/Audio/pianoB_v1.wav")
var dialogue_music = load("res://assets/Audio/pianoA_v1.wav")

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
	Fader.fade_out()
	swap_items()
	Dialogic.signal_event.connect(on_dialogic_event)
	#print_debug("swapped")
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	cooldown_bar.value = 10 - $CameraCooldown.time_left
	if photo_gallery.size() > 0:
		photo.texture = ImageTexture.create_from_image(photo_gallery[photo_gallery.size()-1])
	# Monitoring never submits the tasks. Opening the gallery is the ending entry.
	_task_check_time_left -= delta
	if _task_check_time_left <= 0.0:
		_task_check_time_left = 0.5
		var scene := get_tree().current_scene
		if scene != null and scene.has_node("DecorationCake") and scene.has_node("DecorationStation/DecorationWall") and scene.has_node("DiningTableSetting/DiningTable"):
			if OS.is_debug_build():
				print_task_results(false)
			else:
				evaluate_tasks()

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
	print_debug(pair_dict)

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
	return all_tasks_finished() and has_required_successes(results)


func submit_from_gallery() -> bool:
	if not $photobook.is_ready_to_submit():
		return false
	return trigger_cutscene_2(print_task_results())


func evaluate_task_completion() -> Dictionary[String, bool]:
	var scene := get_tree().current_scene
	if scene == null:
		return {"cake": false, "banners": false, "table": false}
	var cake := scene.get_node_or_null("DecorationCake") as DecoratableCake
	var wall := scene.get_node_or_null("DecorationStation/DecorationWall") as DecorationWall
	var table := scene.get_node_or_null("DiningTableSetting/DiningTable") as DiningTable
	return {
		"cake": cake != null and cake.is_complete(),
		"banners": wall != null and wall.is_fully_decorated(),
		"table": table != null and table.is_fully_set(),
	}


func all_tasks_finished() -> bool:
	var finished := evaluate_task_completion()
	return finished["cake"] and finished["banners"] and finished["table"]


func has_required_successes(results: Dictionary) -> bool:
	var successes := 0
	for task in ["cake", "banners", "table"]:
		if results.get(task, false):
			successes += 1
	return successes >= REQUIRED_TASK_SUCCESSES


func print_task_results(force: bool = true) -> Dictionary[String, bool]:
	var results := evaluate_tasks()
	var labels := {"cake": "Cake", "banners": "Banner", "table": "Table Setting"}
	var cake_diagnostic := "; ".join(cake_failure_reasons()) if not results["cake"] else ""
	for task in results:
		if force or not _last_debug_results.has(task) or _last_debug_results[task] != results[task] or (task == "cake" and cake_diagnostic != _last_cake_diagnostic):
			var detail := " (%s)" % cake_diagnostic if task == "cake" and not cake_diagnostic.is_empty() else ""
			print("[Minigame] %s: %s%s" % [labels[task], "SUCCESS" if results[task] else "FAIL", detail])
	_last_debug_results.assign(results)
	_last_cake_diagnostic = cake_diagnostic
	return results


func cake_failure_reasons() -> PackedStringArray:
	var scene := get_tree().current_scene
	var cake := scene.get_node_or_null("DecorationCake") as DecoratableCake if scene != null else null
	if cake == null or not cake.baked:
		return PackedStringArray(["Baked cake has not been placed on the cake plate"])
	var reasons := PackedStringArray()
	if not cake.frosted:
		reasons.append("White frosting is missing")
	if not cake.top_frosted:
		reasons.append("Pink frosting is missing")
	if not cake.ribbon_piped:
		reasons.append("Red piping is missing")
	var recipe: Dictionary = recipes["Yellow Sponge Cake"]
	for ingredient in recipe:
		var actual: int = cake.recipe_contents.get(ingredient, 0)
		if actual != recipe[ingredient]:
			reasons.append("%s: expected %d, got %d" % [RECIPE_INGREDIENT_TEXT[ingredient][1], recipe[ingredient], actual])
	for ingredient in cake.recipe_contents:
		if not recipe.has(ingredient):
			reasons.append("Unexpected ingredient: %s x%d" % [ingredient, cake.recipe_contents[ingredient]])
	return reasons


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
			phrase += s.occupant.camera_letter()
	print_debug(phrase)
	return phrase != ""

func start_game():
	print_debug("sdlfjh")
	cooldown_bar.show()
	photo_gallery = []
	bowl_array = [];
	correct_array = []
	#swap_items()
	bowl_contents = {}
	task_results.clear()
	dining_table_set = false
	_last_debug_results.clear()
	_last_cake_diagnostic = ""
	_task_check_time_left = 0.0
	_completion_cutscene_started = false
	ending_reached = false
	good_end = true
	_last_ending_status = ""
	
func quit_game():
	cooldown_bar.hide()
	
func check_progress():
	return check_banners_progress()
	
func trigger_cutscene_2(results: Dictionary = {}) -> bool:
	if not $photobook.is_ready_to_submit():
		return false
	if _completion_cutscene_started or ending_reached:
		return false
	var completion := evaluate_task_completion()
	var unfinished := PackedStringArray()
	for task in completion:
		if not completion[task]:
			unfinished.append("decoration (all banners and balloons attached)" if task == "banners" else task)
	if not unfinished.is_empty():
		_report_ending_status("Waiting for unfinished tasks: %s" % ", ".join(unfinished))
		return false
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method("play_cutscene_2"):
		return false
	# Do not replace another timeline or interrupt a card close-up.
	if Dialogic.current_timeline != null or (is_instance_valid(player) and player.is_card_view_open()):
		_report_ending_status("All tasks finished; waiting for dialogue or card view to close")
		return false
	_completion_cutscene_started = true
	# Finished work always reaches an ending. Two or three successes choose
	# good_end; zero or one success (two or three failures) choose bad_end.
	good_end = has_required_successes(evaluate_tasks() if results.is_empty() else results)
	_report_ending_status("Starting %s ending" % ("SUCCESS" if good_end else "FAILURE"))
	# Keep the opened gallery visible for the scrapbook dialogue. The kitchen
	# closes it when that opening shot finishes and the room-camera tour starts.
	if is_instance_valid(player) and player.active_wall != null:
		player.exit_wall_interaction()
	scene.play_cutscene_2()
	return true


func _report_ending_status(message: String) -> void:
	if OS.is_debug_build() and message != _last_ending_status:
		print("[Ending] %s" % message)
	_last_ending_status = message

func on_dialogic_event(arg: String):
	if arg == "cutscene_2":
		ending_reached = true;
		print_debug("ending reached")
	if arg == "end":
		quit_game()
		await Fader.fade_in()
		get_tree().change_scene_to_file("res://scenes/credits.tscn")
	if arg == "flip_page":
		$photobook.next_page()
	if arg == "close_book":
		$photobook.hide()
	
func play_audio(section):
	$game_audio.volume_db = 0.0
	match section:
		"dialogue":
			$game_audio.stream = dialogue_music
			$game_audio.play()
		"normal":
			$game_audio.stream = game_music
			$game_audio.play()
		"repeat":
			$game_audio.stream = regame_music
			$game_audio.play()
		"pause":
			$game_audio.volume_db = -15.0
			print_debug("paused")
		"resume":
			$game_audio.volume_db = 0.0
