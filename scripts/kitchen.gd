extends BaseScene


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
