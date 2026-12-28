class_name FaithTab
extends Control

signal state_changed
signal idea_decided
signal tab_requested(tab_id: String)	# cel własnej akcji wybiera się w innej zakładce

var state: Node = null
var _seen_items: Array = []	# zawartość skrzynki przy poprzednim odświeżeniu

@onready var _axis_radar: AxisRadar = %AxisRadar
@onready var _trait_card: TraitCard = %TraitCard
@onready var _own_action: OwnActionCard = %OwnActionCard
@onready var _doctrine_actions: DoctrineActions = %DoctrineActions
@onready var _scholar_panel: ScholarPanel = %ScholarPanel
@onready var _idea_inbox: IdeaInbox = %IdeaInbox
@onready var _scroll: ScrollContainer = %Scroll

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		_bind_children()

func _ready() -> void:
	if state != null:
		_bind_children()
	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
	_own_action.action_used.connect(_on_doctrine_changed)
	_own_action.target_requested.connect(func(tab_id: String) -> void: emit_signal("tab_requested", tab_id))
	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)
	_idea_inbox.inbox_changed.connect(_on_inbox_changed)

func _bind_children() -> void:
	_axis_radar.bind_state(state)
	_trait_card.bind_state(state)
	_own_action.bind_state(state)
	_doctrine_actions.bind_state(state)
	_scholar_panel.bind_state(state)
	_idea_inbox.bind_state(state)

func _on_doctrine_changed() -> void:
	refresh()
	emit_signal("state_changed")

func _on_inbox_changed() -> void:
	_on_doctrine_changed()
	emit_signal("idea_decided")

func refresh() -> void:
	if state == null:
		return
	_axis_radar.refresh()
	_trait_card.refresh()
	_own_action.refresh()
	_doctrine_actions.refresh()
	_scholar_panel.refresh()
	_idea_inbox.refresh()
	# Zakładka pamięta przewinięcie, a skrzynka jest na górze, więc nowa idea byłaby poza ekranem.
	# Sama liczba nie wystarczy: w jednej turze jedna idea może przepaść, a druga przyjść.
	var items := DoctrineManager.new().inbox_items(state, state.get_player_religion())
	for item: Variant in items:
		if items.count(item) > _seen_items.count(item):
			_scroll.scroll_vertical = 0
			break
	_seen_items = items
