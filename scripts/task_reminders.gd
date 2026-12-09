extends Node

const NAME_CARD_HINT: DialogicTimeline = preload("res://dialogic/name_card_hint.dtl")
const PARTY_THOUGHT: DialogicTimeline = preload("res://dialogic/party_thought.dtl")
const OPENING_FREE_PLAY_SECONDS: float = 3.0

const TASK_NAMES := {
	"cake": "bake and frost the cake",
	"banners": "put up the living room banners and balloons",
	"table": "set the dining table",
}

var completed_once: Dictionary = {}
var _pending: bool = false
var _settle_time: float = 0.0
var _poll_time: float = 0.0
var _reminder_timeline: DialogicTimeline
var last_message: String = ""
var reminders_shown: int = 0
var name_card_hint_shown: bool = false
var _name_card_hint_pending: bool = false
var _waiting_for_opening: bool = false
var _party_thought_pending: bool = false
var _free_play_time_left: float = 0.0
@onready var player: Player = get_parent().get_node("Player")


func _ready() -> void:
	Dialogic.timeline_ended.connect(_on_timeline_ended)
	player.table_setting_interaction.name_cards_taken.connect(_on_name_cards_taken)


func _process(delta: float) -> void:
	if SceneManager._completion_cutscene_started or SceneManager.ending_reached:
		_pending = false
		_name_card_hint_pending = false
		_party_thought_pending = false
		return
	# Count actual free play after the opening has fully closed. Keeping a
	# Dialogic wait event open here would leave the dialogue on screen.
	if _party_thought_pending and _can_show_reminder():
		_free_play_time_left = maxf(_free_play_time_left - delta, 0.0)
		if _free_play_time_left <= 0.0:
			_party_thought_pending = false
			_reminder_timeline = PARTY_THOUGHT
			player.task_reminder_open = true
			Dialogic.start(_reminder_timeline)
	_poll_time -= delta
	_settle_time = maxf(_settle_time - delta, 0.0)
	if _poll_time <= 0.0:
		_poll_time = 0.25
		var completion := SceneManager.evaluate_task_completion()
		for task in TASK_NAMES:
			if completion.get(task, false) and not completed_once.has(task):
				completed_once[task] = true
				_pending = true
				_settle_time = 0.4
	if (not _pending and not _name_card_hint_pending) or _settle_time > 0.0 or not _can_show_reminder():
		return
	if _name_card_hint_pending:
		_name_card_hint_pending = false
		name_card_hint_shown = true
		_reminder_timeline = NAME_CARD_HINT
		player.task_reminder_open = true
		Dialogic.start(_reminder_timeline)
		return
	var message := _remaining_message(SceneManager.evaluate_task_completion())
	_pending = false
	# With all three done, leave the existing G/gallery submission available.
	if message.is_empty():
		return
	last_message = message
	reminders_shown += 1
	_reminder_timeline = DialogicTimeline.new()
	_reminder_timeline.from_text("diane: " + message + "\n[end_timeline]")
	player.task_reminder_open = true
	Dialogic.start(_reminder_timeline)


func _on_name_cards_taken() -> void:
	if not name_card_hint_shown:
		_name_card_hint_pending = true
		_settle_time = maxf(_settle_time, 0.2)


func wait_for_opening() -> void:
	_waiting_for_opening = true


func _remaining_message(completion: Dictionary) -> String:
	var remaining := PackedStringArray()
	for task in TASK_NAMES:
		if not completion.get(task, false):
			remaining.append(TASK_NAMES[task])
	if remaining.size() == 2:
		return "That's one thing taken care of. I still need to %s and %s." % [remaining[0], remaining[1]]
	if remaining.size() == 1:
		return "Just one more thing to do: %s." % remaining[0]
	return ""


func _can_show_reminder() -> bool:
	return (
		Dialogic.current_timeline == null
		and not player.is_card_view_open()
		and player.camera.is_current()
		and not SceneManager.get_node("photobook").visible
	)


func _on_timeline_ended() -> void:
	if _waiting_for_opening:
		_waiting_for_opening = false
		_party_thought_pending = true
		_free_play_time_left = OPENING_FREE_PLAY_SECONDS
	if _reminder_timeline != null:
		player.task_reminder_open = false
		_reminder_timeline = null


func _exit_tree() -> void:
	if is_instance_valid(player):
		player.task_reminder_open = false
