class_name WarDecisionDialog
extends Control

# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski albo dołączenie do potępienia (spec 23).
# Nie ma przycisku zamknięcia: decyzja jest wymagana przed zakończeniem tury.
signal resolved

var _state: Node = null

@onready var _title: Label = %TitleLabel
@onready var _body: Label = %BodyLabel
@onready var _options: VBoxContainer = %OptionsBox

func _ready() -> void:
	%BackgroundDim.color = UIConstants.COLOR_MODAL_DIM

func bind_state(s: Node) -> void:
	_state = s

func show_peace_offer(offer: PeaceOffer) -> void:
	var wm := WarManager.new()
	var sender: Religion = _state.get_religion(offer.from_id)
	var player: Religion = _state.get_player_religion()
	var lines: Array[String] = []
	if offer.terms.has("annexation"):
		_title.text = "%s żąda ziem za pokój" % sender.display_name
		lines.append("Oddasz: %s." % UIConstants.province_names(wm.demanded_provinces(offer.war, offer.terms, _state), _state))
	else:
		_title.text = "%s proponuje biały pokój" % sender.display_name
		var occupied := wm.occupied_provinces(offer.war, _state)
		if occupied.is_empty():
			lines.append("Granice się nie zmienią.")
		else:
			lines.append("Okupowane prowincje wrócą do właściciela: %s." % UIConstants.province_names(occupied, _state))
	lines.append("Zmiana prestiżu po pokoju: Ty %s, oni %s." % [player.id, sender.id].map(func(id: String) -> String:
		var delta := wm.peace_prestige_change(offer.war, offer.terms, id, _state)
		return "bez zmian" if delta == 0 else "%+d" % delta))
	lines.append("Zmęczenie wojną: Ty %d, oni %d. Klęska przy %d." % [
		int(player.war_weariness), int(sender.war_weariness), int(WarManager.WEARINESS_FORCED_PEACE)])
	_body.text = "\n".join(lines)
	_add_option("Przyjmij", func() -> void: wm.answer_peace_offer(offer, true, _state))
	_add_option("Odrzuć — walczymy dalej", func() -> void: wm.answer_peace_offer(offer, false, _state))

func show_defeat(event: DefeatEvent) -> void:
	var opponent: Religion = _state.get_religion(event.opponent_id)
	_title.text = "Klęska w wojnie: %s" % opponent.display_name
	_body.text = "Wierni są wyczerpani i pytają, dlaczego przegraliśmy. Odpowiedź zmieni doktrynę."
	if not event.lost_provinces.is_empty():
		_body.text = "Utracone prowincje: %s.\n%s" % [UIConstants.province_names(event.lost_provinces, _state), _body.text]
	for i in event.options.size():
		var option: Dictionary = event.options[i]
		var delta: float = option["delta"]
		var pole: String = UIConstants.AXIS_POLE_NAMES[option["axis"]][1 if delta > 0.0 else -1]
		_add_option("%s (%s +%d)" % [option["label"], pole, int(absf(delta))],
			func() -> void: WarManager.new().resolve_defeat(event, i, _state))

# offer z GameState.pending_condemnations.
func show_condemnation(offer: Dictionary) -> void:
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(_state, _state.player_religion_id, offer["target_id"])
	_title.text = "Potępienie: %s" % _state.get_religion(offer["target_id"]).display_name
	_body.text = "Interdykt rzuca: %s. Możesz dołączyć.\nZyskasz %d prestiżu, a napięcie z potępionym wzrośnie o %d (teraz %d). Nie daje mu to prawa do Rewanżu przeciw Tobie." % [
		_state.get_religion(offer["from_id"]).display_name, DiplomacyManager.CONDEMNATION_JOIN_PRESTIGE,
		int(DiplomacyManager.CONDEMNATION_JOIN_TENSION_INCREASE), int(rel.military_tension)]
	_add_option("Dołącz", func() -> void: dm.answer_condemnation(_state, offer, true))
	_add_option("Nie", func() -> void: dm.answer_condemnation(_state, offer, false))

func focus_first_option() -> void:
	(_options.get_child(0) as Button).grab_focus()

func _add_option(text: String, action: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(func() -> void:
		action.call()
		emit_signal("resolved"))
	_options.add_child(btn)
