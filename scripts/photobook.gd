extends Node2D

var page_count: int
var current_page: int = 0
@onready var photo_slots = [$photo_1, $photo_2,$photo_3, $photo_4,$photo_5, $photo_6,$photo_7, $photo_8]

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func toggle_book_visible():
	if !visible:
		visible = true;
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		current_page = 0
		update_page()
		SceneManager.check_correct()
		
		
	else:
		visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		
		
func update_page():
	var count = 0;
	page_count = ceil(SceneManager.photo_gallery.size() % 8)
	for slot in photo_slots:
		if (current_page*8 + count) < SceneManager.photo_gallery.size():
			var photo = ImageTexture.create_from_image(SceneManager.photo_gallery[current_page*8 + count])
			slot.texture = photo
		else:
			slot.texture = null
		count+=1
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("gallery"):
		toggle_book_visible()
		#TODO get scenemanager to check if all tasks are done, if yes, play cutscene 2
	elif event.is_action_pressed("escape"):
		visible = false;


func _on_left_pressed() -> void:
	current_page -= 1 if current_page > 0 else 0
	$flip_sound.play()
	update_page()


func _on_right_pressed() -> void:
	next_page()

func next_page() -> void:
	$flip_sound.play()
	current_page += 1 if current_page < page_count else 0
	update_page()
