extends Node3D
@onready var animplayer:= $AnimationPlayer

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Fader.fade_out()
	Dialogic.timeline_ended.connect(on_timeline_ended)
	animplayer.play("cutscene")
	print_debug("anim")
	Dialogic.start("opening", "photo")
	SceneManager.play_audio("dialogue")
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func on_timeline_ended():
	await Fader.fade_in()
	get_tree().change_scene_to_file("res://scenes/kitchen.tscn")
