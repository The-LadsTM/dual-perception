extends BaseScene

const TASK_REMINDERS = preload("res://scripts/task_reminders.gd")

@onready var cutscene_player := $cutscene_player
var _final_reveal_started: bool = false
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super()
	SceneManager.start_game()
	Fader.fade_out()
	var reminders := TASK_REMINDERS.new()
	reminders.name = "TaskReminders"
	add_child(reminders)
	SceneManager.reveal_final.connect(on_final_reveal)
	Dialogic.signal_event.connect(on_dialogic_event)
	reminders.wait_for_opening()
	Dialogic.start("opening","first_pov")
	
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("test"):
		SceneManager.print_task_results()

func on_dialogic_event(arg: String):
	if arg =="test":
		print_debug("test received from timeline")
	pass

func play_cutscene_2():
	cutscene_player.play("check_scrapbook")
	SceneManager.play_audio("dialogue")
	Dialogic.start("cutscene_2", "scrapbook")



func _on_cutscene_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "check_scrapbook":
		SceneManager.get_node("photobook").hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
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
	SceneManager.play_audio("repeat")
	pass # Replace with function body.

func on_final_reveal():
	if _final_reveal_started:
		return
	_final_reveal_started = true
	# Finish the photo prompt and let its layout leave the tree before loading
	# the ending. Reusing it while it is closing can hide the new dialogue.
	await Dialogic.end_timeline(true)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if SceneManager.good_end:
		Dialogic.start("good_end")
	else:
		Dialogic.start("bad_end")
