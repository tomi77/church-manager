class_name OwnActionCard
extends PanelContainer

# Własna akcja religii gracza (spec 23, etap 8b): opis, stan i przycisk. Akcja z celem tylko przenosi tam,
# gdzie się go wybiera, a Sobór cesarski ma przycisk w DoctrineActions.
signal action_used
signal target_requested(tab_id: String)

const TARGET_TABS: Dictionary = {
	OwnActionManager.PAPAL_LEGATE: ["world", "Przejdź do okna Świat"],
	OwnActionManager.SACRED_FIRE: ["map", "Przejdź do mapy"],
	OwnActionManager.DESERT_FATHER: ["map", "Przejdź do mapy"],
}

var state: Node = null

@onready var _name_label: Label = %NameLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _status_label: Label = %StatusLabel
@onready var _use_btn: Button = %UseButton

func _ready() -> void:
	_use_btn.pressed.connect(_on_use_pressed)
	UIConstants.compact_button(_use_btn)
	refresh()

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		refresh()

func refresh() -> void:
	var religion: Religion = null if state == null else state.get_player_religion()
	visible = religion != null and OwnActionTexts.action_name(religion) != ""
	if not visible:
		return
	_name_label.text = "Własna akcja: " + OwnActionTexts.action_name(religion)
	_description_label.text = "%s %s" % [UIConstants.ACTION_INFO[religion.action_id]["description"], OwnActionTexts.price(religion)]
	_status_label.text = OwnActionTexts.status(state, religion)
	_use_btn.visible = religion.action_id != OwnActionManager.IMPERIAL_COUNCIL
	if TARGET_TABS.has(religion.action_id):
		_use_btn.text = TARGET_TABS[religion.action_id][1]
		_use_btn.disabled = OwnActionManager.new().ready_block_reason(state, religion) != ""
	else:
		_use_btn.text = "%s (%d⚑)" % [OwnActionTexts.action_name(religion), OwnActionManager.new().cost(religion)]
		_use_btn.disabled = OwnActionManager.new().block_reason(state, religion) != ""

func _on_use_pressed() -> void:
	var religion: Religion = state.get_player_religion()
	if TARGET_TABS.has(religion.action_id):
		emit_signal("target_requested", TARGET_TABS[religion.action_id][0])
	elif OwnActionManager.new().use(state, religion):
		refresh()
		emit_signal("action_used")
