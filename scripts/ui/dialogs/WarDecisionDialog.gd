class_name WarDecisionDialog
extends Control

# Okienko decyzji gracza po turze: propozycja pokoju, teologia klęski, wezwanie do wsparcia, dołączenie do potępienia
# albo koalicji, propozycja dyplomatyczna NPC (spec 23).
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
			lines.append("%s okupowane prowincje: %s." % [
				"Oddasz" if wm.occupier_id(offer.war, _state) == player.id else "Odzyskasz",
				UIConstants.province_names(occupied, _state)])
	lines.append("Zmiana prestiżu po pokoju: Ty %s, oni %s." % [player.id, sender.id].map(func(id: String) -> String:
		var delta := wm.peace_prestige_change(offer.war, offer.terms, id, _state)
		return "bez zmian" if delta == 0 else "%+d" % delta))
	lines.append("Zmęczenie wojną: Ty %d, oni %d. Klęska przy %d." % [
		int(player.war_weariness), int(sender.war_weariness), int(WarManager.WEARINESS_FORCED_PEACE)])
	_body.text = "\n".join(lines)
	_add_option("Przyjmij", func() -> void: wm.answer_peace_offer(offer, true, _state))
	_add_option("Odrzuć — walczymy dalej", func() -> void: wm.answer_peace_offer(offer, false, _state))

# number z total: która to z klęsk czekających na decyzję gracza.
func show_defeat(event: DefeatEvent, number: int = 1, total: int = 1) -> void:
	var opponent: Religion = _state.get_religion(event.opponent_id)
	_title.text = "Klęska w wojnie: %s" % opponent.display_name
	if total > 1:
		_title.text += " (%d z %d)" % [number, total]
	_body.text = "Wierni są wyczerpani i pytają, dlaczego przegraliśmy. Odpowiedź zmieni doktrynę."
	if not event.lost_provinces.is_empty():
		_body.text = "Utracone prowincje: %s.\n%s" % [UIConstants.province_names(event.lost_provinces, _state), _body.text]
	for i in event.options.size():
		var option: Dictionary = event.options[i]
		var delta: float = option["delta"]
		var pole: String = UIConstants.AXIS_POLE_NAMES[option["axis"]][1 if delta > 0.0 else -1]
		_add_option("%s (%s +%d)" % [option["label"], pole, int(absf(delta))],
			func() -> void: WarManager.new().resolve_defeat(event, i, _state))

# offer z GameState.pending_support_calls.
func show_support_call(offer: Dictionary) -> void:
	var sm := SupportManager.new()
	var player: Religion = _state.get_player_religion()
	var side: String = _state.get_religion(offer["side_id"]).display_name
	var enemy: Religion = _state.get_religion(sm.enemy_id(offer))
	var rel := DiplomacyManager.new().find_relation(_state, player.id, enemy.id)
	_title.text = "Wezwanie na pomoc: %s" % side
	var lines: Array[String] = []
	var can_help := sm.can_accept(_state, offer)
	if not can_help:
		lines.append("Twoje zmęczenie wojną to %d: od %d nie można pomagać." % [
			int(player.war_weariness), int(SupportManager.WEARINESS_LIMIT)])
	lines.append("Trwa wojna, przeciwnik: %s. Dołożysz %d%% swojej siły, ale sam nie wchodzisz w wojnę." % [
		enemy.display_name, roundi(sm.share(offer["war"], player.id, _state) * 100.0)])
	var loss := LandManager.SIDE_LOSS_RATE * sm.share(offer["war"], player.id, _state) * 100.0
	lines.append("W bitwach, w których pomagasz, będą ginąć Twoi wierni: %s najludniejszej prowincji po przegranej, %s po wygranej. Dopóki pomagasz, Twoje prowincje nie rosną." % [
		UIConstants.exact_percent(loss), UIConstants.exact_percent(loss * LandManager.WINNER_LOSS_FACTOR)])
	if not offer["as_member"]:
		lines.append("Jako sojusznik pomagasz tylko bronić i odbijać ziemie zaatakowanego.")
	lines.append("Koszt: +%d zmęczenia na turę za tę wojnę, a napięcie z przeciwnikiem wzrośnie najwyżej o %d (teraz %s). Pomoc kończy się sama z końcem wojny albo przy zmęczeniu %d." % [
		int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.TENSION_INCREASE),
		UIConstants.format_number(0.0 if rel == null else rel.military_tension), int(SupportManager.WEARINESS_LIMIT)])
	if offer["as_ally"]:
		lines.append("Odmowa zrywa sojusz: −%d prestiżu, a napięcie między wami +%d." % [
			DiplomacyManager.BREAK_ALLIANCE_PRESTIGE_LOSS, int(DiplomacyManager.BREAK_ALLIANCE_TENSION_INCREASE)])
	if offer["as_member"]:
		lines.append("Odmowa oznacza wyjście z koalicji przeciw: %s, −%d prestiżu." % [
			enemy.display_name, CoalitionManager.LEAVE_PRESTIGE_LOSS])
	var lost_ally: String = offer["side_id"] if offer["as_ally"] else ""
	var lost_target := enemy.id if offer["as_member"] else ""
	var lost := sm.lost_support(_state, player.id, lost_ally, lost_target)
	if not lost.is_empty():
		lines.append("Odmowa zakończy też Twoją pomoc w wojnach: %s." % DiplomacyTexts.war_names(_state, lost))
	var lost_help := DiplomacyTexts.lost_help(_state, player.id, lost_ally, lost_target)
	if lost_help != "":
		lines.append("Odmowa odbierze Ci wsparcie w Twoich wojnach: %s." % lost_help)
	var dropped := sm.dropped_calls(_state, offer)
	if not dropped.is_empty():
		lines.append("Odmowa odwoła też, bez osobnej kary, wezwania do wojen: %s." % DiplomacyTexts.war_names(_state, dropped))
	_body.text = "\n".join(lines)
	_add_option("Pomóż", func() -> void: sm.answer(_state, offer, true)).disabled = not can_help
	_add_option("Odmów", func() -> void: sm.answer(_state, offer, false))

# offer z GameState.pending_condemnations.
func show_condemnation(offer: Dictionary) -> void:
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(_state, _state.player_religion_id, offer["target_id"])
	_title.text = "%s przeciw: %s" % [
		ActionNames.word(offer["from_id"], "interdict"), _state.get_religion(offer["target_id"]).display_name]
	_body.text = "Autor: %s. Możesz dołączyć.\nZyskasz %d prestiżu, a napięcie z potępionym wzrośnie o %d (teraz %d). Nie daje mu to prawa do Rewanżu przeciw Tobie." % [
		_state.get_religion(offer["from_id"]).display_name, DiplomacyManager.CONDEMNATION_JOIN_PRESTIGE,
		int(DiplomacyManager.CONDEMNATION_JOIN_TENSION_INCREASE), int(rel.military_tension)]
	_add_option("Dołącz", func() -> void: dm.answer_condemnation(_state, offer, true))
	_add_option("Nie", func() -> void: dm.answer_condemnation(_state, offer, false))

# offer z GameState.pending_coalition_invites.
func show_coalition_invite(offer: Dictionary) -> void:
	var cm := CoalitionManager.new()
	var target: Religion = _state.get_religion(offer["target_id"])
	var coalition := cm.find_against(_state, target.id)
	var convener_id: String = offer["from_id"]
	var members: Array[String] = [convener_id]
	var who := "Bez Twojej zgody koalicja nie powstanie."
	if coalition != null:
		convener_id = coalition.convener_id	# mógł uprzedzić zapraszającego
		members = coalition.members
		who = "Członkowie: %s." % DiplomacyTexts.names(_state, members)
	_title.text = "Koalicja przeciw: %s" % target.display_name
	var lines: Array[String] = ["Zwołuje: %s. %s" % [_state.get_religion(convener_id).display_name, who],
		"Powód: cel %s." % DiplomacyTexts.COALITION_REASONS[cm.reason(_state, target.id)],
		"Członkowie wspierają się w wojnach z celem i nie wypowiadają wojen sobie nawzajem. Wsparcie to %d%% siły (%d%% bez kontaktu z walczącymi), +%d zmęczenia na turę za każdą wojnę, a napięcie z celem wzrośnie najwyżej o %d.%s" % [
			roundi(SupportManager.SHARE * 100.0), roundi(SupportManager.SHARE_WITHOUT_CONTACT * 100.0),
			int(SupportManager.WEARINESS_PER_TURN), int(SupportManager.TENSION_INCREASE),
			DiplomacyTexts.coalition_starts_now(_state, target.id, members)]]
	var losses := DiplomacyTexts.coalition_losses(_state, target.id, members)
	if losses != "":
		lines.append(losses)
	lines.append("Odmowa teraz nic nie kosztuje. Późniejsze wyjście albo odmowa wsparcia: −%d prestiżu." % CoalitionManager.LEAVE_PRESTIGE_LOSS)
	_body.text = "\n".join(lines)
	_add_option("Dołącz", func() -> void: cm.answer_invite(_state, offer, true))
	_add_option("Odmów", func() -> void: cm.answer_invite(_state, offer, false))

# offer z GameState.pending_proposals. Prognoza soboru liczona teraz, bo osie mogły się zmienić od rozliczenia tury.
func show_proposal(offer: Dictionary) -> void:
	var sender_id: String = offer["from_id"]
	var sender: String = _state.get_religion(sender_id).display_name
	var rel := DiplomacyManager.new().get_or_create_relation(_state, _state.player_religion_id, sender_id)
	var relation := "Teraz zaufanie %s, napięcie %s." % [
		UIConstants.format_number(rel.theological_trust), UIConstants.format_number(rel.military_tension)]
	var lines: Array[String] = []
	match offer["kind"]:
		"alliance":
			_title.text = "Propozycja sojuszu: %s" % sender
			lines = ["Sojusz wyklucza wojnę między wami i obniża napięcie o %d. %s" % [
					int(DiplomacyManager.ALLIANCE_TENSION_DROP), relation],
				"Koszt ponosi druga strona. Odmowa nic nie kosztuje."]
		"council":
			_title.text = "Zaproszenie na %s: %s" % [ActionNames.word(sender_id, "joint_acc"), sender]
			lines = [DiplomacyTexts.council_forecast(_state, _state.player_religion_id, sender_id, offer["axis"]),
				"Obie strony zyskają po %d prestiżu, zaufanie wzrośnie o %s, a napięcie spadnie o %d. %s" % [
					DiplomacyManager.COUNCIL_PRESTIGE_GAIN,
					UIConstants.format_number(DiplomacyManager.new().council_trust_gain(_state.get_religion(sender_id))),
					int(DiplomacyManager.COUNCIL_TENSION_DROP), relation],
				"Koszt ponosi druga strona. Odmowa nic nie kosztuje."]
		"patronage":
			_title.text = "Prośba o patronat: %s" % sender
			lines = ["Ta religia czuje się zagrożona i chce zostać Twoim wasalem. Zyskasz +%d prestiżu i +%d współpracy gospodarczej, a wojna między wami będzie wykluczona. %s" % [
					TraitManager.new().vassal_prestige(_state.get_player_religion()), int(DiplomacyManager.SUZERAINTY_ECON_GAIN), relation],
				"Wasal może później wypowiedzieć zwierzchnictwo; napięcie między wami wzrośnie wtedy o %d." % int(DiplomacyManager.RENOUNCE_TENSION_INCREASE),
				"Odmowa nic nie kosztuje."]
	_body.text = "\n".join(lines)
	var pm := ProposalManager.new()
	_add_option("Przyjmij", func() -> void: pm.answer(_state, offer, true))
	_add_option("Odmów", func() -> void: pm.answer(_state, offer, false))

func focus_first_option() -> void:
	for option: Button in _options.get_children():
		if not option.disabled:
			option.grab_focus()
			return

func _add_option(text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.pressed.connect(func() -> void:
		action.call()
		emit_signal("resolved"))
	_options.add_child(btn)
	return btn
