class_name IdeaInbox
extends VBoxContainer

signal inbox_changed

const IdeaCardScene := preload("res://scenes/ui/faith/IdeaCard.tscn")

var state: Node = null

@onready var _cards: VBoxContainer = %Cards

func _ready() -> void:
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	var player: Religion = null if state == null else state.get_player_religion()
	var dm := DoctrineManager.new()
	visible = player != null and dm.inbox_count(state, player) > 0
	if not visible:
		return
	for idea: Idea in dm.decidable_ideas(state, player):
		var card: IdeaCard = IdeaCardScene.instantiate()
		_cards.add_child(card)
		card.show_idea(idea, state)
		card.decided.connect(_on_decided.bind(idea))
	for source_id: String in state.fruitless_returns:
		_add_fruitless_return(source_id)

func _add_fruitless_return(source_id: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s: wysłannicy wrócili bez idei, bo wasze doktryny są już zbyt podobne." \
			% state.get_religion(source_id).display_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = &"Caption"
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Rozumiem"
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_dismissed.bind(source_id))
	row.add_child(btn)
	_cards.add_child(row)

func _on_decided(accepted: bool, idea: Idea) -> void:
	if DoctrineManager.new().decide_idea(state, idea, accepted):
		refresh()
		emit_signal("inbox_changed")

func _on_dismissed(source_id: String) -> void:
	DoctrineManager.new().dismiss_fruitless_return(state, source_id)
	refresh()
	emit_signal("inbox_changed")
