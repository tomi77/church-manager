class_name StartMenu
extends Control

# Ekran wyboru religii: mapa świata bez podziału na prowincje i karta wybranej religii (spec 24c).

signal religion_selected(id: String)

const GameStateScript := preload("res://scripts/engine/GameState.gd")
const SlotsDialogScene := preload("res://scenes/ui/dialogs/SlotsDialog.tscn")

var _preview: Node = null	# stan tylko dla mapy; prawdziwa gra zaczyna się w _start_game
var _slot: int = 0	# dokąd trafi nowa partia (spec 27)
var _slots: SlotsDialog = null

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
	%SlotsButton.pressed.connect(_open_slots)
	%SlotsButton.visible = SaveSlots.any_used()
	if SaveSlots.any_used():
		_open_slots()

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

func _open_slots() -> void:
	if _slots != null:
		return
	close_card()
	_set_background_focus(false)
	_slots = SlotsDialogScene.instantiate()
	add_child(_slots)
	_slots.continue_chosen.connect(_on_continue_chosen)
	_slots.new_game_chosen.connect(_on_new_game_chosen)
	_slots.quit_chosen.connect(_quit_game)

# Przyciemnienie zatrzymuje tylko mysz.
func _set_background_focus(usable: bool) -> void:
	for child: Node in get_children():
		if child is Control and child != _slots:
			child.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if usable \
					else Control.FOCUS_BEHAVIOR_DISABLED

func _on_new_game_chosen(slot: int) -> void:
	_slot = slot
	_slots.queue_free()
	remove_child(_slots)
	_slots = null
	%SlotsButton.visible = SaveSlots.any_used()
	_set_background_focus(true)
	_map.grab_focus()

func _on_continue_chosen(slot: int) -> void:
	var error := SaveSlots.load_into(GameState, slot)
	if error == "":
		_open_game()
	else:
		_slots.show_error(slot, error)

func _on_start_pressed() -> void:
	if SaveSlots.is_used(_slot):	# zajęło je drugie okno gry
		_open_slots()
		return
	SaveSlots.begin(_slot)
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
