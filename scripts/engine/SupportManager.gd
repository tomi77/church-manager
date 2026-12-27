class_name SupportManager
extends RefCounted

# Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
# Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.
# Wezwanie to słownik {war, religion_id: wezwany, side_id: komu ma pomóc, as_ally}. NPC odpowiada od razu,
# a do gracza trafia przez GameState.pending_support_calls.

const SHARE := 0.30				# część siły wspierającego
const SHARE_WITHOUT_CONTACT := 0.15	# gdy nie styka się z żadną z walczących stron
const MAX_SUPPORT := 1.0		# wsparcie najwyżej podwaja siłę strony
const WEARINESS_PER_TURN := 1.0
const WEARINESS_LIMIT := 60.0	# od tego zmęczenia nikt nie wspiera ani nie przyjmuje wezwania
const TENSION_INCREASE := 10.0	# raz na wojnę, z przeciwnikiem wspieranej strony

# Kto wspiera tę stronę, każdy raz, także gdy jest i sojusznikiem, i członkiem koalicji.
func supporters(war: War, side_id: String) -> Array[String]:
	var result: Array[String] = []
	if side_id == war.defender_id:
		result.assign(war.ally_supporters)
	for id: String in war.coalition_supporters:
		if war.coalition_supporters[id] == side_id and not result.has(id):
			result.append(id)
	return result

func is_supporting(state: Node, religion_id: String) -> bool:
	return state.active_wars.any(func(war: War) -> bool: return war.is_supported_by(religion_id))

func is_tired(religion: Religion) -> bool:
	return religion.war_weariness >= WEARINESS_LIMIT

# Kto pomaga tej stronie w walce o tę prowincję. Sojusznik tylko na własnej ziemi obrońcy, koalicja wszędzie.
func helpers(war: War, side_id: String, province: Province) -> Array[String]:
	return supporters(war, side_id).filter(func(id: String) -> bool:
		return war.coalition_supporters.has(id) or province.owner == war.defender_id)

# Siła dokładana do `own_strength` tej strony. Teren jej nie zwiększa: dostaje go tylko ten, kto trzyma prowincję.
func support_strength(war: War, side_id: String, province: Province, own_strength: float, state: Node) -> float:
	var wm := WarManager.new()
	var total := 0.0
	for id: String in helpers(war, side_id, province):
		total += share(war, id, state) * wm.compute_army_strength(state.get_religion(id), null, war, state)
	return minf(total, own_strength * MAX_SUPPORT)

func share(war: War, religion_id: String, state: Node) -> float:
	var dm := DiplomacyManager.new()
	for side_id: String in [war.attacker_id, war.defender_id]:
		if dm.has_contact(state, religion_id, side_id):
			return SHARE
	return SHARE_WITHOUT_CONTACT

# Kogo wezwać po wypowiedzeniu tej wojny. Tylko odczyt, także dla prognozy przed wypowiedzeniem.
func callees(state: Node, war: War) -> Array[Dictionary]:
	var dm := DiplomacyManager.new()
	var result: Array[Dictionary] = []
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1 or war.has_side(religion.id):
			continue
		var rel := dm.find_relation(state, religion.id, war.defender_id)
		if rel != null and rel.alliance_active:
			result.append({"war": war, "religion_id": religion.id, "side_id": war.defender_id, "as_ally": true})
	return result

# Wojny, w których ta religia przestanie pomagać, gdy straci sojusz z `ally_id` albo miejsce w koalicji przeciw
# `target_id` ("" = ta więź zostaje). Kto pomaga też w drugiej roli, pomaga dalej.
func lost_support(state: Node, religion_id: String, ally_id: String, target_id: String) -> Array[War]:
	var result: Array[War] = []
	for war: War in state.active_wars:
		var stays_ally := war.ally_supporters.has(religion_id) and war.defender_id != ally_id
		var stays_member := war.coalition_supporters.has(religion_id) \
				and war.other_side(war.coalition_supporters[religion_id]) != target_id
		if war.is_supported_by(religion_id) and not stays_ally and not stays_member:
			result.append(war)
	return result

func call_supporters(state: Node, war: War) -> void:
	for offer: Dictionary in callees(state, war):
		var religion: Religion = state.get_religion(offer["religion_id"])
		if religion.id == state.player_religion_id:
			state.pending_support_calls.append(offer)
			state.record_event("support_called", offer["side_id"], religion.id, "", 0, enemy_id(offer))
		else:
			_settle(state, offer, AIManager.accepts_support_call(state, religion, enemy_id(offer)))

func enemy_id(offer: Dictionary) -> String:
	return offer["war"].other_side(offer["side_id"])

# false = wojna, sojusz albo któraś ze stron zniknęły przed odpowiedzią.
func is_call_valid(state: Node, offer: Dictionary) -> bool:
	return state.pending_support_calls.has(offer) and not state.is_game_over()

# Zmęczony gracz może tylko odmówić, tak jak NPC.
func can_accept(state: Node, offer: Dictionary) -> bool:
	return is_call_valid(state, offer) and not is_tired(state.get_religion(offer["religion_id"]))

func answer(state: Node, offer: Dictionary, accept: bool) -> bool:
	var valid := is_call_valid(state, offer)
	if valid and accept and not can_accept(state, offer):
		return false
	state.pending_support_calls.erase(offer)
	if valid:
		_settle(state, offer, accept)
	return valid

# Początek rozliczenia tury: wezwanie bez odpowiedzi to odmowa. UI nie pozwala zakończyć tury przed odpowiedzią.
func refuse_unanswered(state: Node) -> void:
	for offer: Dictionary in state.pending_support_calls.duplicate():
		answer(state, offer, false)

func _settle(state: Node, offer: Dictionary, accept: bool) -> void:
	if accept:
		add(state, offer["war"], offer["religion_id"], offer["side_id"], true)
		return
	state.record_event("support_refused", offer["religion_id"], offer["side_id"], "", 0, enemy_id(offer))
	DiplomacyManager.new().break_alliance(state, offer["religion_id"], offer["side_id"])

# Usuwa wezwania, które straciły sens: to nie odmowa.
func _drop_calls(state: Node, is_void: Callable) -> void:
	state.pending_support_calls.assign(state.pending_support_calls.filter(
		func(offer: Dictionary) -> bool: return not is_void.call(offer)))

# Każdy koniec wojny (WarManager._end_war).
func end_war(state: Node, war: War) -> void:
	war.ally_supporters.clear()
	war.coalition_supporters.clear()
	_drop_calls(state, func(offer: Dictionary) -> bool: return offer["war"] == war)

func add(state: Node, war: War, religion_id: String, side_id: String, as_ally: bool) -> void:
	var is_new := not war.is_supported_by(religion_id)
	if not as_ally:
		war.coalition_supporters[religion_id] = side_id
	elif not war.ally_supporters.has(religion_id):
		war.ally_supporters.append(religion_id)
	if not is_new:
		return
	var enemy := war.other_side(side_id)
	state.record_event("support_given", religion_id, side_id, "", 0, enemy)
	# Kto stracił więź i wrócił do tej wojny w innej roli, drugi raz napięcia nie podnosi.
	var pair := "%s>%s" % [religion_id, enemy]
	if war.tension_raised.has(pair):
		return
	war.tension_raised.append(pair)
	var rel := DiplomacyManager.new().get_or_create_relation(state, religion_id, enemy)
	rel.military_tension = clampf(rel.military_tension + TENSION_INCREASE, 0.0, 100.0)

# Wołane raz na turę, po zmęczeniu walczących. Wyczerpany wycofuje się bez kary i w tej wojnie już nie wraca.
func tire(state: Node) -> void:
	for war: War in state.active_wars:
		for religion: Religion in state.all_religions():
			if war.is_supported_by(religion.id):
				religion.war_weariness = clampf(religion.war_weariness + WEARINESS_PER_TURN, 0.0, 100.0)
	for war: War in state.active_wars:
		for side_id: String in [war.attacker_id, war.defender_id]:
			for id: String in supporters(war, side_id):
				if is_tired(state.get_religion(id)):
					war.drop_supporter(id)
					war.withdrawn.append(id)
					state.record_event("support_ended", id, side_id, "", 0, war.other_side(side_id))

# Zerwany sojusz kończy pomoc sojusznika po obu stronach; pomoc z koalicji zostaje.
func end_allied_support(state: Node, a_id: String, b_id: String) -> void:
	for war: War in state.active_wars:
		if war.defender_id == a_id:
			war.ally_supporters.erase(b_id)
		elif war.defender_id == b_id:
			war.ally_supporters.erase(a_id)
	_drop_calls(state, func(offer: Dictionary) -> bool:
		return offer["religion_id"] in [a_id, b_id] and offer["side_id"] in [a_id, b_id])

# Pokonana religia nikogo nie wspiera i nikt nie wspiera jej.
func on_defeat(state: Node, religion_id: String) -> void:
	for war: War in state.active_wars:
		war.drop_supporter(religion_id)
		if war.has_side(religion_id):
			for id: String in supporters(war, religion_id):
				war.drop_supporter(id)
	_drop_calls(state, func(offer: Dictionary) -> bool: return religion_id in [offer["religion_id"], offer["side_id"]])
