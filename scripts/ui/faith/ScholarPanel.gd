class_name ScholarPanel
extends VBoxContainer

signal scholar_sent

const BLOCK_TEXTS: Dictionary = {
	"invalid": "Wybierz religię, do której pojadą %s.",
	"game_over": "Twoja rozgrywka jest już zakończona.",
	"in_transit": "%s są już w drodze.",
	"self": "To twoja własna religia.",
	"target_defeated": "Ta religia już upadła.",
	"no_difference": "Wasze doktryny są zbyt podobne, więc nie powstałaby nowa idea.",
	"prestige": "Za mało prestiżu.",
}

var state: Node = null
var _target_id: String = ""
var _target_ids: Array[String] = []

@onready var _targets: GridContainer = %Targets
@onready var _send_btn: Button = %SendButton
@onready var _info: Label = %InfoLabel

func _ready() -> void:
	_send_btn.pressed.connect(_on_send_pressed)
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	if state == null or state.get_player_religion() == null:
		return
	var player: Religion = state.get_player_religion()
	var dm := DoctrineManager.new()
	_sync_targets(player)
	var target: Religion = state.get_religion(_target_id)
	var reason := dm.scholar_block_reason(state, player, target)
	var can_choose: bool = not reason in ["game_over", "in_transit"]
	_targets.visible = can_choose
	_send_btn.visible = can_choose
	(%Heading as Label).text = ActionNames.word(player.id, "scholars")
	_send_btn.text = "Wyślij %s (%d⚑)" % [ActionNames.word(player.id, "scholars_acc"), DoctrineManager.SCHOLAR_PRESTIGE_COST]
	_send_btn.disabled = reason != ""
	_send_btn.tooltip_text = ActionNames.hint(player.id, "scholars")
	_info.text = _info_text(dm, player, target, reason)

func _info_text(dm: DoctrineManager, player: Religion, target: Religion, reason: String) -> String:
	if reason == "in_transit":
		var mission := dm.scholar_mission_of(state, player.id)
		return "W drodze: %s. %s wrócą za %s." % [
			state.get_religion(mission["to_religion_id"]).display_name, ActionNames.word(player.id, "scholars"),
			UIConstants.turns_text(mission["turns_remaining"])]
	var lines: Array[String] = []
	if reason != "":
		lines.append(block_text(player.id, reason))
	if reason == "" or reason == "prestige":
		var idea := dm.generate_idea(player.id, target.id, state)
		lines.append("Przewidywana zmiana: %s." % UIConstants.axis_shift_text(idea.axis, idea.delta))
		lines.append("Idea powstanie dopiero po powrocie, za %s: może być inna albo nie powstać wcale."
			% UIConstants.turns_text(DoctrineManager.SCHOLAR_MISSION_TURNS))
	return "\n".join(lines)

static func block_text(player_id: String, reason: String) -> String:
	var text: String = BLOCK_TEXTS[reason]
	match reason:
		"invalid":
			return text % ActionNames.lower(player_id, "scholars")
		"in_transit":
			return text % ActionNames.word(player_id, "scholars")
	return text

# Przyciski powstają od nowa tylko wtedy, gdy zmieni się lista żywych religii.
func _sync_targets(player: Religion) -> void:
	var ids: Array[String] = []
	for religion: Religion in state.all_religions():
		if religion.id != player.id and religion.defeated_at_turn == -1:
			ids.append(religion.id)
	if ids != _target_ids:
		_target_ids = ids
		for child: Node in _targets.get_children():
			_targets.remove_child(child)
			child.queue_free()
		for id: String in ids:
			var btn := Button.new()
			btn.text = state.get_religion(id).display_name
			btn.toggle_mode = true
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.set_meta("religion_id", id)
			btn.pressed.connect(_on_target_pressed.bind(id))
			_targets.add_child(btn)
	if not ids.has(_target_id):
		_target_id = ""
	for btn: Button in _targets.get_children():
		btn.set_pressed_no_signal(btn.get_meta("religion_id") == _target_id)

func _on_target_pressed(religion_id: String) -> void:
	_target_id = religion_id
	refresh()

func _on_send_pressed() -> void:
	if state == null:
		return
	if DoctrineManager.new().dispatch_scholar(state, state.player_religion_id, _target_id):
		refresh()
		emit_signal("scholar_sent")
