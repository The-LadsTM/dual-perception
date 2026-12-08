extends BaseScene

@onready var cutscene_player := $cutscene_player
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super()
	SceneManager.start_game()
	Dialogic.signal_event.connect(on_dialogic_event)
	Dialogic.start("opening","first_pov")
	print_debug(Dialogic.current_timeline)
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func on_dialogic_event(arg: String):
	if arg =="test":
		print_debug("test received from timeline")
	pass

func play_cutscene_2(anim_name: String):
	cutscene_player.play("check_scrapbook")
	Dialogic.start("cutscene_2")



func _on_cutscene_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "check_scrapbook":
		cutscene_player.play("hover_on_job")
		Dialogic.start("cutscene_2", "family_arrives")
	
