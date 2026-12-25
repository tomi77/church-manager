class_name IdeaCard
extends PanelContainer

signal decided(accepted: bool)

@onready var _title: Label = %TitleLabel
@onready var _body: Label = %BodyLabel
@onready var _accept_btn: Button = %AcceptButton
@onready var _reject_btn: Button = %RejectButton

func _ready() -> void:
	_accept_btn.pressed.connect(func() -> void: emit_signal("decided", true))
	_reject_btn.pressed.connect(func() -> void: emit_signal("decided", false))

# Po dodaniu do drzewa.
func show_idea(idea: Idea, state: Node) -> void:
	var player: Religion = state.get_religion(idea.recipient_id)
	var dm := DoctrineManager.new()
	_title.text = "Źródło idei: %s" % state.get_religion(idea.from_religion_id).display_name
	var value := player.get_axis(idea.axis)
	var turns_left := dm.idea_turns_left(idea, state)
	_body.text = "\n".join([
		"Zmiana: %s (oś %s: %d → %d)." % [UIConstants.axis_shift_text(idea.axis, idea.delta), idea.axis,
			roundi(value), roundi(clampf(value + idea.delta, 0.0, 100.0))],
		_angered_text(dm.preview_shift(player, idea.axis, idea.delta)),
		"Ostatnia tura na decyzję." if turns_left <= 1 else "Przepadnie za %s." % UIConstants.turns_text(turns_left),
	])

func _angered_text(preview: Array[Dictionary]) -> String:
	var names: Array[String] = []
	for entry: Dictionary in preview:
		if entry["angered"]:
			names.append("%s (napięcie %+.1f/turę)" % [entry["faction"].display_name, entry["per_turn"]])
	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)
