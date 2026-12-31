class_name StartMenu
extends Control

# Ekran wyboru religii: mapa świata bez podziału na prowincje i karta wybranej religii (spec 24c).

signal religion_selected(id: String)

const GameStateScript := preload("res://scripts/engine/GameState.gd")

var _preview: Node = null	# stan tylko dla mapy; prawdziwa gra zaczyna się w _start_game

@onready var _map: ReligionMap = %ReligionMap
@onready var _card: ReligionCard = %Card
@onready var _close_button: Button = %CloseButton

func _ready() -> void:
	%VersionLabel.text = UIConstants.version_text(ProjectSettings.get_setting(UIConstants.VERSION_SETTING, ""))
	_preview = GameStateScript.new()
	add_child(_preview)
	var graph := _load_graph()
	_preview.initialize("", _load_playable(graph), graph)
	_map.religion_selected.connect(_on_religion_selected)
	_map.selection_cleared.connect(close_card)
	_close_button.pressed.connect(close_card)
	%QuitButton.pressed.connect(_quit_game)	# bez pytania: nie ma tu czego stracić
	%QuitButton.visible = GameMenu.quit_available
	_card.start_pressed.connect(_on_start_pressed)
	_map.bind_state(_preview)
	_map.grab_focus()	# Tab przechodzi stąd po nazwach religii

func _load_graph() -> ProvinceGraph:
	return ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")

func _load_playable(graph: ProvinceGraph) -> Array[Religion]:
	return ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)

func _on_religion_selected(religion_id: String) -> void:
	var by_keyboard := get_viewport().gui_get_focus_owner() is Button
	_card.show_religion(_preview.get_religion(religion_id), _preview)
	_map.covered_right = _card.size.x
	_map.reveal(religion_id)
	if by_keyboard:
		_card.focus_start()
	emit_signal("religion_selected", religion_id)

func close_card() -> void:
	_card.clear()
	_map.covered_right = 0.0
	_map.set_selected_id("")
	_map.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _card.visible:
		close_card()
		get_viewport().set_input_as_handled()

func _on_start_pressed() -> void:
	_start_game(_card.religion_id)
	_open_game()

func _open_game() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")

func _quit_game() -> void:
	get_tree().quit()

func _start_game(religion_id: String) -> void:
	var graph := _load_graph()
	GameState.initialize(religion_id, _load_playable(graph), graph)
	RelationLoader.apply_from_file(GameState, "res://data/relations_historical.json")
