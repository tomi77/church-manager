class_name StartMenu
extends Control

signal religion_selected(id: String)

var _selected_id: String = ""
var _religions: Array[Religion] = []

@onready var _grid: GridContainer = %ReligionGrid
@onready var _info_label: Label = %SelectedInfoLabel
@onready var _start_btn: Button = %StartButton

func _ready() -> void:
	_religions = _load_playable()
	_populate_grid()
	_start_btn.disabled = true
	_start_btn.pressed.connect(_on_start_pressed)

func _load_playable() -> Array[Religion]:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	return ReligionLoader.with_provinces(
		ReligionLoader.load_from_file("res://data/religions_historical.json"), graph)

func _populate_grid() -> void:
	for r: Religion in _religions:
		var btn := Button.new()
		btn.text = "%s\n%s" % [r.icon, r.display_name]
		btn.custom_minimum_size = UIConstants.CARD_SIZE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.set_meta("religion_id", r.id)
		btn.add_theme_color_override("font_color", UIConstants.religion_accent_color(r.id).lightened(0.25))
		btn.pressed.connect(_on_card_pressed.bind(r.id))
		_grid.add_child(btn)

func _on_card_pressed(religion_id: String) -> void:
	_selected_id = religion_id
	for button: Button in _grid.get_children():
		button.set_pressed_no_signal(button.get_meta("religion_id") == religion_id)
	var r := _find_religion(religion_id)
	if r != null:
		_info_label.text = "Wybrana: %s" % r.display_name
	_start_btn.disabled = false
	emit_signal("religion_selected", religion_id)

func _on_start_pressed() -> void:
	if _selected_id == "":
		return
	_start_game(_selected_id)
	get_tree().change_scene_to_file("res://scenes/ui/MainShell.tscn")

func _start_game(religion_id: String) -> void:
	var graph := ProvinceLoader.load_graph_from_file("res://data/provinces_historical.json")
	GameState.initialize(religion_id, _load_playable(), graph)
	RelationLoader.apply_from_file(GameState, "res://data/relations_historical.json")

func _find_religion(id: String) -> Religion:
	for r: Religion in _religions:
		if r.id == id:
			return r
	return null
