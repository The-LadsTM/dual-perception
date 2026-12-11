class_name RecipeCardView
extends CanvasLayer

signal closed
signal opened

var _open_tween: Tween

@onready var _aspect: AspectRatioContainer = $Overlay/Margin/Column/Aspect
@onready var _card_button: Button = $Overlay/Margin/Column/Aspect/CardButton
@onready var _paper: TextureRect = $Overlay/Margin/Column/Aspect/CardButton/Paper
@onready var _content: MarginContainer = $Overlay/Margin/Column/Aspect/CardButton/Content
@onready var _title: RichTextLabel = $Overlay/Margin/Column/Aspect/CardButton/Content/Scroll/Text/Title
@onready var _body: RichTextLabel = $Overlay/Margin/Column/Aspect/CardButton/Content/Scroll/Text/Body
@onready var _scroll: ScrollContainer = $Overlay/Margin/Column/Aspect/CardButton/Content/Scroll


func _ready() -> void:
	hide()
	_card_button.pressed.connect(close_card)
	_card_button.resized.connect(_resize_card)
	update_recipe_text()


func open_card(title: String, texture: Texture2D) -> void:
	_title.text = title
	_title.visible = not title.is_empty()
	_body.text = SceneManager.get_recipe(title)
	_body.visible = not title.is_empty()
	_paper.texture = texture
	_aspect.ratio = float(texture.get_width()) / float(texture.get_height())
	_scroll.scroll_vertical = 0
	$show_card.start()


func close_card() -> void:
	if not visible:
		return
	if _open_tween != null:
		_open_tween.kill()
	_card_button.release_focus()
	hide()
	closed.emit()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var touch: bool = event is InputEventScreenTouch and event.pressed
	# Catch clicks before text, scroll controls, or the backdrop consume them.
	if click or touch or event.is_action_pressed("escape"):
		close_card()


func _resize_card() -> void:
	_card_button.pivot_offset = _card_button.size * 0.5
	var horizontal_margin: int = int(_card_button.size.x * 0.1)
	var vertical_margin: int = int(_card_button.size.y * 0.08)
	_content.add_theme_constant_override("margin_left", horizontal_margin)
	_content.add_theme_constant_override("margin_right", horizontal_margin)
	_content.add_theme_constant_override("margin_top", vertical_margin)
	_content.add_theme_constant_override("margin_bottom", vertical_margin)
	_title.add_theme_font_size_override("normal_font_size", clampi(int(_card_button.size.y * 0.07), 24, 48))
	#_body.add_theme_font_size_override("normal_font_size", clampi(int(_card_button.size.y * 0.045), 16, 30))

func update_recipe_text():
	_body.text = SceneManager.get_recipe(_title.text)


func _on_show_card_timeout() -> void:
	show()
	opened.emit()
	_resize_card()
	_card_button.grab_focus()
	if _open_tween != null:
		_open_tween.kill()
	_card_button.scale = Vector2.ONE * 0.94
	_open_tween = create_tween()
	_open_tween.tween_property(_card_button, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
