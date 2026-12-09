extends BaseScene

@onready var cutscene_player := $cutscene_player
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super()
	SceneManager.start_game()
	SceneManager.reveal_final.connect(on_final_reveal)
	Dialogic.signal_event.connect(on_dialogic_event)
	Dialogic.start("opening","first_pov")
	print_debug(Dialogic.current_timeline)
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("test"):
		SceneManager.check_correct()

func on_dialogic_event(arg: String):
	if arg =="test":
		print_debug("test received from timeline")
	pass

func play_cutscene_2():
	cutscene_player.play("check_scrapbook")
	Dialogic.start("cutscene_2", "scrapbook")



func _on_cutscene_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "check_scrapbook":
		$kitchen.make_current()
		SceneManager.get_node("photobook").hide()
		cutscene_player.play("hover_on_job")
		Dialogic.start("cutscene_2", "family_arrives")
	if anim_name == "hover_on_job":
		$banners.make_current()
		$banners/AnimationPlayer.play("default")
	
	


func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	$dining.make_current()
	$dining/dining_anim.play("default")


func _on_dining_anim_animation_finished(anim_name: StringName) -> void:
	%Player.camera.make_current()
	Dialogic.start("photo")
	pass # Replace with function body.

func on_final_reveal():
#	TODO: show all the messiness of the house
#TODO: start 
	if SceneManager.good_end:
		Dialogic.start("good_end")
	else:
		Dialogic.start("bad_end")
