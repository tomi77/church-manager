class_name FaithTab
extends Control

signal state_changed
signal idea_decided
signal tab_requested(tab_id: String)	# cel własnej akcji wybiera się w innym oknie albo na mapie

enum Page { DOCTRINE, SCHOLARS, PRAYER }

var state: Node = null
var page: int = Page.DOCTRINE
var _seen_items: Array = []	# zawartość skrzynki przy poprzednim odświeżeniu

@onready var _trait_card: TraitCard = %TraitCard
@onready var _own_action: OwnActionCard = %OwnActionCard
@onready var _doctrine_actions: DoctrineActions = %DoctrineActions
@onready var _scholar_panel: ScholarPanel = %ScholarPanel
@onready var _idea_inbox: IdeaInbox = %IdeaInbox
@onready var _prayer_card: PrayerCard = %PrayerCard
@onready var _scroll: ScrollContainer = %Scroll
@onready var _page_buttons: Array[Button] = [%DoctrineButton, %ScholarsButton, %PrayerButton]
@onready var _pages: Array[Control] = [%DoctrinePage, %ScholarsPage, %PrayerPage]

func bind_state(s: Node) -> void:
	state = s
	if is_inside_tree():
		_bind_children()

func _ready() -> void:
	for i in _page_buttons.size():
		_page_buttons[i].pressed.connect(show_page.bind(i))
	show_page(page)
	if state != null:
		_bind_children()
	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
	_own_action.action_used.connect(_on_doctrine_changed)
	_own_action.target_requested.connect(func(tab_id: String) -> void: emit_signal("tab_requested", tab_id))
	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)
	_idea_inbox.inbox_changed.connect(_on_inbox_changed)
	_prayer_card.prayed.connect(_on_doctrine_changed)

func _bind_children() -> void:
	_trait_card.bind_state(state)
	_own_action.bind_state(state)
	_doctrine_actions.bind_state(state)
	_scholar_panel.bind_state(state)
	_idea_inbox.bind_state(state)
	_prayer_card.bind_state(state)

func _on_doctrine_changed() -> void:
	refresh()
	emit_signal("state_changed")

func _on_inbox_changed() -> void:
	_on_doctrine_changed()
	emit_signal("idea_decided")

func refresh() -> void:
	if state == null:
		return
	_trait_card.refresh()
	_own_action.refresh()
	_doctrine_actions.refresh()
	_scholar_panel.refresh()
	_idea_inbox.refresh()
	_prayer_card.refresh()
	var items := DoctrineManager.new().inbox_items(state, state.get_player_religion())
	_page_buttons[Page.SCHOLARS].text = ActionNames.word(state.player_religion_id, "scholars") + " i idee" \
			+ (" (%d)" % items.size() if not items.is_empty() else "")
	_page_buttons[Page.SCHOLARS].tooltip_text = ActionNames.hint(state.player_religion_id, "scholars")
	# Nowa idea sama odsłania swoją kartę, bo przepada po kilku turach.
	# Sama liczba nie wystarczy: w jednej turze jedna idea może przepaść, a druga przyjść.
	for item: Variant in items:
		if items.count(item) > _seen_items.count(item):
			show_page(Page.SCHOLARS)
			break
	_seen_items = items

func page_button() -> Button:
	return _page_buttons[page]

func show_page(index: int) -> void:
	page = index
	for i in _pages.size():
		_pages[i].visible = i == index
		_page_buttons[i].set_pressed_no_signal(i == index)
	_scroll.scroll_vertical = 0
