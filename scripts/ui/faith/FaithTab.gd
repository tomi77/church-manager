class_name FaithTab
extends Control

signal state_changed

var state: Node = null

@onready var _axis_radar: AxisRadar = %AxisRadar
@onready var _trait_card: TraitCard = %TraitCard
@onready var _doctrine_list: DoctrineList = %DoctrineList
@onready var _doctrine_actions: DoctrineActions = %DoctrineActions
@onready var _scholar_panel: ScholarPanel = %ScholarPanel

func bind_state(s: Node) -> void:
	state = s
	if not is_inside_tree():
		return
	_axis_radar.bind_state(s)
	_trait_card.bind_state(s)
	_doctrine_list.bind_state(s)
	_doctrine_actions.bind_state(s)
	_scholar_panel.bind_state(s)

func _ready() -> void:
	if state != null:
		_axis_radar.bind_state(state)
		_trait_card.bind_state(state)
		_doctrine_list.bind_state(state)
		_doctrine_actions.bind_state(state)
		_scholar_panel.bind_state(state)
	_doctrine_actions.doctrine_changed.connect(_on_doctrine_changed)
	_scholar_panel.scholar_sent.connect(_on_doctrine_changed)

func _on_doctrine_changed() -> void:
	refresh()
	emit_signal("state_changed")

func refresh() -> void:
	if state == null:
		return
	_axis_radar.refresh()
	_trait_card.refresh()
	_doctrine_list.refresh()
	_doctrine_actions.refresh()
	_scholar_panel.refresh()
