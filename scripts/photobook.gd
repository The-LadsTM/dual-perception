extends Node2D

const ENDING_OPEN_DELAY: float = 0.5
var _open_generation: int = 0
var _submission_ready: bool = false

var page_count: int
var current_page: int = 0
@onready var photo_slots = [$photo_1, $photo_2,$photo_3, $photo_4,$photo_5, $photo_6,$photo_7, $photo_8]

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()
	visibility_changed.connect(_on_visibility_changed)
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func toggle_book_visible():
	if !visible:
		_open_generation += 1
		_submission_ready = false
		visible = true;
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		current_page = 0
		update_page()
		# Only an eligible opening can submit. Finishing work or closing another
		# dialogue while an older gallery view is open still requires a new opening.
		if SceneManager.all_tasks_finished() and Dialogic.current_timeline == null and (not is_instance_valid(SceneManager.player) or not SceneManager.player.is_card_view_open()):
			_submit_after_opening(_open_generation)
		
		
	else:
		visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		

func is_ready_to_submit() -> bool:
	return visible and _submission_ready


func _submit_after_opening(generation: int) -> void:
	# Native play must draw the opened book before any cutscene starts. Headless
	# tests have no rendered frames, so use a scene-tree frame there instead.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if not visible or generation != _open_generation:
		return
	await get_tree().create_timer(ENDING_OPEN_DELAY).timeout
	if not visible or generation != _open_generation:
		return
	_submission_ready = true
	SceneManager.submit_from_gallery()


func _on_visibility_changed() -> void:
	if not visible:
		_open_generation += 1
		_submission_ready = false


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
	# Once submitted, the cutscene owns the book until its first shot ends.
	if SceneManager._completion_cutscene_started or SceneManager.ending_reached:
		return
	if event.is_action_pressed("gallery"):
		toggle_book_visible()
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
