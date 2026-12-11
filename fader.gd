extends ColorRect


# Called when the node enters the scene tree for the first time.
func fade_in(duration: float = 1.0, extra_wait_time: float = 0.5):
	color.a = 0.0
	var tween: Tween = get_tree().create_tween()
	tween.tween_property($".", "color:a", 1.0, duration)
	await get_tree().create_timer(duration + extra_wait_time).timeout
	
func fade_out(duration: float = 1.0, extra_wait_time: float = 0.5):
	color.a = 1.0
	var tween: Tween = get_tree().create_tween()
	tween.tween_property($".", "color:a", 0.0, duration)
	await get_tree().create_timer(duration).timeout
	
