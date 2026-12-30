class_name TempleSection
extends VBoxContainer

# Świątynia w panelu prowincji (spec 23, etap 9d-1): u siebie budowa, u obcych tylko opis stojącej.
signal ordered(province_id: String)

var state: Node = null
var province_id: String = ""
var _guard_until_msec: int = 0

@onready var _info: Label = %InfoLabel
@onready var _button: Button = %BuildButton
@onready var _reason: Label = %ReasonLabel

func _ready() -> void:
	_button.pressed.connect(_on_pressed)
	refresh()

func bind(s: Node, pid: String) -> void:
	state = s
	province_id = pid
	if is_inside_tree():
		refresh()

# Otwarcie panelu podsuwa przycisk pod kursor nad mapą, więc drugi klik dwukliku nie może nic kosztować.
func guard_clicks() -> void:
	_guard_until_msec = Time.get_ticks_msec() + ProvinceActions.LAYOUT_SHIFT_GUARD_MSEC

func refresh() -> void:
	visible = false
	if state == null or province_id == "":
		return
	var province: Province = state.province_graph.get_province(province_id)
	if province == null:
		return
	var player: Religion = state.get_player_religion()
	var own := province.owner == player.id
	if not own and not province.temple:
		return
	visible = true
	var names := UIConstants.temple_names(province.owner)
	_button.visible = own and not province.temple
	_reason.visible = false
	# Pokonana religia nie dostaje prestiżu ze świątyń, więc opis go nie obiecuje.
	var owner: Religion = state.get_religion(province.owner)
	var defeated := owner != null and owner.defeated_at_turn != -1
	var growth := UIConstants.exact_percent(LandManager.TEMPLE_GROWTH_RATE * 100.0)
	var cap := UIConstants.exact_percent(LandManager.TEMPLE_CAP_FACTOR * 100.0)
	if province.temple:
		_info.text = "%s: wzrost wiernych %s na turę, limit %s%s." % [UIConstants.capitalized(names["name"]), growth, cap,
			"" if defeated else ", +%d prestiżu na turę" % LandManager.TEMPLE_PRESTIGE_PER_TURN]
		return
	_info.text = "Budowa zajmie %s. Potem wzrost wiernych %s na turę zamiast %s, limit %s zamiast %s%s. Przepada, gdy prowincja zmieni właściciela." % [
		UIConstants.turns_text(LandManager.TEMPLE_BUILD_TURNS), growth,
		UIConstants.exact_percent(LandManager.GROWTH_RATE * 100.0), cap,
		UIConstants.exact_percent(LandManager.CAP_FACTOR * 100.0),
		"" if defeated else " i +%d prestiżu na turę" % LandManager.TEMPLE_PRESTIGE_PER_TURN]
	var land := LandManager.new()
	# Trwająca tu budowa pokazuje zapłaconą cenę, a nie cenę następnej świątyni.
	var building := province.temple_done_turn > 0
	_button.text = "🏛 Zbuduj %s (%d⚑)" % [names["accusative"],
		province.temple_cost if building else land.temple_cost(state, player.id)]
	var reason := land.temple_block_reason(state, player, province_id)
	_button.disabled = reason != ""
	_reason.text = _reason_text(reason, province, names["name"])
	_reason.visible = _reason.text != ""

func _reason_text(reason: String, province: Province, temple_name: String) -> String:
	var land := LandManager.new()
	match reason:
		"":
			return ""
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if state.get_player_religion().defeated_at_turn != -1 \
					else ProvinceActions.GAME_OVER_TEXT
		"busy":
			if province.temple_done_turn > 0:
				return "Budowa potrwa jeszcze %s." % UIConstants.turns_text(land.temple_turns_left(state, province))
			var sites: Array = state.province_graph.provinces_with_owner(state.player_religion_id).filter(
				func(p: Province) -> bool: return p.temple_done_turn > 0)
			return "Trwa już budowa w prowincji %s, a jednocześnie może być tylko jedna." % sites[0].display_name
		"prestige":
			return "Za mało prestiżu: %s kosztuje %d." % [temple_name, land.temple_cost(state, state.player_religion_id)]
	return "Niedostępne."

func _on_pressed() -> void:
	if Time.get_ticks_msec() < _guard_until_msec:
		return
	if LandManager.new().build_temple(state, state.get_player_religion(), province_id):
		guard_clicks()
		refresh()
		emit_signal("ordered", province_id)
