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

var bowl_contents: Dictionary[String, int] = {}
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
	Dialogic.signal_event.connect(on_dialogic_event)
	#print_debug("swapped")
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	cooldown_bar.value = 10 - $CameraCooldown.time_left
	if photo_gallery.size() > 0:
		photo.texture = ImageTexture.create_from_image(photo_gallery[photo_gallery.size()-1])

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

func check_correct():
	var banners_checked = check_banners()
	var cake_checked = check_cake()
	var table_checked = check_table()
	if banners_checked and cake_checked and table_checked:
		trigger_cutscene_2();
	
func check_cake() -> bool:
	for i in recipes["Yellow Sponge Cake"]:
		if !bowl_contents.has(i) or !(bowl_contents[i] == recipes["Yellow Sponge Cake"][i]):
			return false
	#TODO: check if the cake was baked, if not return false
	return true
	
func check_table():
	var dining_table = get_tree().current_scene.get_node("DiningTableSetting/DiningTable")
	return dining_table.check_completion()
	
func get_recipe(title):
	var recipe_string = ""
	if recipes[title]:
		var recipe = recipes[title]
		
		for i in recipe:
			if i in ["bakingPowder", "vanillaExtract"]:
				recipe_string = recipe_string + str(recipe[i]) + " teaspoon " + ("s" if recipe[i] > 1 else "") + i + "\n"
			elif i in ["flour", "sugar", "milkCarton"]:
				recipe_string = recipe_string + str(recipe[i]) + " cup" + ("s " if recipe[i] > 1 else " ") + i + "\n"
			elif i == "eggCarton":
				recipe_string = recipe_string + str(recipe[i]) + " eggs" + "\n"
			else:
				recipe_string = recipe_string + str(recipe[i]) + " stick" + ("s " if recipe[i] > 1 else " ") + i + "\n"
	return recipe_string
	
func check_banners() -> bool:
	var phrase = ""
	var wall = get_tree().current_scene.get_node("DecorationStation/DecorationWall")
	for s in wall.slots:
		if s.occupant:
			phrase += s.occupant.item_id
	print_debug(phrase)
	return phrase == "HAPPYBIRTHDAY"
	
func check_banners_progress() -> bool:
	var phrase = ""
	var wall = get_tree().current_scene.get_node("DecorationStation/DecorationWall")
	for s in wall.slots:
		if s.occupant:
			phrase += s.occupant.item_id
	print_debug(phrase)
	return phrase != ""

func start_game():
	print_debug("sdlfjh")
	cooldown_bar.show()
	photo_gallery = []
	bowl_array = [];
	correct_array = []
	swap_items()
	bowl_contents = {}
	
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
		quit_game()
		get_tree().change_scene_to_file("res://scenes/credits.tscn")
	
