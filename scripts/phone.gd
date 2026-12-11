extends StaticBody3D
var voicemails = ["cake", "banner", "table"]
var count = 1;
var voicemail_id = 0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func play_voicemail():
	Dialogic.start("phone_1", str(voicemails[voicemail_id], "_", count));
	if count < 3:
		count+= 1
	else:
		count = 1;
		if voicemail_id < voicemails.size():
			voicemail_id += 1
		else:
			voicemail_id = 0;
