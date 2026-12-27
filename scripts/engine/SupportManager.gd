class_name SupportManager
extends RefCounted

# Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
# Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.
# Wezwanie to słownik {war, religion_id: wezwany, side_id: komu ma pomóc, as_ally, as_member (koalicji)}.
# NPC odpowiada od razu, a do gracza trafia przez GameState.pending_support_calls.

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
		return war.coalition_supporters.get(id, "") == side_id or province.owner == war.defender_id)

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
	var cm := CoalitionManager.new()
	var result: Array[Dictionary] = []
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1 or war.has_side(religion.id):
			continue
		var rel := dm.find_relation(state, religion.id, war.defender_id)
		var as_ally := rel != null and rel.alliance_active
		var member_side := cm.supported_side(state, war, religion.id)
		# Zmęczony członek, który sam walczy z celem, nie jest wzywany, więc nie wylatuje z własnej koalicji.
		if member_side != "" and is_tired(religion) \
				and WarManager.new().find_war(religion.id, war.other_side(member_side), state) != null:
			member_side = ""
		if as_ally or member_side != "":
			var side_id := war.defender_id if as_ally else member_side
			result.append({"war": war, "religion_id": religion.id, "side_id": side_id, "as_ally": as_ally,
				"as_member": member_side == side_id})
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

# Kto przestanie pomagać tej stronie wojny, gdy straci ona sojusz z `ally_id` albo miejsce w koalicji przeciw
# `target_id` ("" = ta więź zostaje).
func lost_helpers(war: War, side_id: String, ally_id: String, target_id: String) -> Array[String]:
	return supporters(war, side_id).filter(func(id: String) -> bool:
		var stays_ally := side_id == war.defender_id and war.ally_supporters.has(id) and id != ally_id
		var stays_member: bool = war.coalition_supporters.get(id, "") == side_id and war.other_side(side_id) != target_id
		return not stays_ally and not stays_member)

# Wojny, do których inne czekające wezwania znikną razem z rolami, które odbierze odmowa tego jednego.
func dropped_calls(state: Node, offer: Dictionary) -> Array[War]:
	var result: Array[War] = []
	for other: Dictionary in state.pending_support_calls:
		var stays_ally: bool = other["as_ally"] and not (offer["as_ally"] and other["side_id"] == offer["side_id"])
		var stays_member: bool = other["as_member"] and not (offer["as_member"] and enemy_id(other) == enemy_id(offer))
		if other["war"] != offer["war"] and not stays_ally and not stays_member:
			result.append(other["war"])
	return result

# Wojna, której jeszcze nie ma, z tymi, którzy odpowiedzą na wezwanie: do oceny szans przed wypowiedzeniem.
# Nigdy nie trafia do GameState, nic nie zmienia i nie losuje. Siłę napastnika liczy po zapłacie za to CB.
# O graczu zakładamy, że pomoże, jeśli może.
func forecast(state: Node, attacker_id: String, defender_id: String, cb: String) -> War:
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = cb
	war.unpaid_prestige = WarManager.new().declare_cost(cb)
	war.state = "BATTLING"
	for offer: Dictionary in callees(state, war):
		var religion: Religion = state.get_religion(offer["religion_id"])
		var helps := not is_tired(religion) if religion.id == state.player_religion_id \
				else AIManager.accepts_support_call(state, religion, enemy_id(offer))
		if helps and offer["as_ally"]:
			war.ally_supporters.append(religion.id)
		if helps and offer["as_member"]:
			war.coalition_supporters[religion.id] = offer["side_id"]
	return war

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

# false = wojna, obie role albo któraś ze stron zniknęły przed odpowiedzią albo gra się skończyła.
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
	var religion_id: String = offer["religion_id"]
	var side_id: String = offer["side_id"]
	var enemy := enemy_id(offer)
	if accept:
		if offer["as_ally"]:
			add(state, offer["war"], religion_id, side_id, true)
		if offer["as_member"]:
			add(state, offer["war"], religion_id, side_id, false)
	else:
		state.record_event("support_refused", religion_id, side_id, "", 0, enemy)
		if offer["as_ally"]:
			DiplomacyManager.new().break_alliance(state, religion_id, side_id)
		if offer["as_member"]:
			CoalitionManager.new().leave(state, religion_id, enemy)

# Usuwa wezwania, które straciły sens: to nie odmowa.
func _drop_calls(state: Node, is_void: Callable) -> void:
	state.pending_support_calls.assign(state.pending_support_calls.filter(
		func(offer: Dictionary) -> bool: return not is_void.call(offer)))

# Po powstaniu koalicji i po dołączeniu do niej: zgoda na koalicję to zgoda na jej trwające wojny.
func start_coalition_support(state: Node, coalition: Coalition) -> void:
	var cm := CoalitionManager.new()
	for war: War in state.active_wars:
		if not war.has_side(coalition.target_id):
			continue	# członkowie mogą należeć też do innych koalicji
		for id: String in coalition.members:
			var side_id := cm.supported_side(state, war, id)
			if side_id != "" and not war.coalition_supporters.has(id) and is_fit(state, war, id):
				add(state, war, id, side_id, false)

# Czy ta religia nie jest zbyt zmęczona, żeby zacząć pomagać w trwającej wojnie.
func is_fit(state: Node, war: War, religion_id: String) -> bool:
	return not war.withdrawn.has(religion_id) and not is_tired(state.get_religion(religion_id))

# Po każdym wyjściu z koalicji i po jej rozpadzie: pomoc i wezwania, których nic już nie uzasadnia.
func drop_stale_coalition_support(state: Node) -> void:
	var cm := CoalitionManager.new()
	for war: War in state.active_wars:
		for id: String in war.coalition_supporters.keys():
			if cm.supported_side(state, war, id) != war.coalition_supporters[id]:
				war.coalition_supporters.erase(id)
	for offer: Dictionary in state.pending_support_calls:
		if offer["as_member"]:
			offer["as_member"] = cm.supported_side(state, offer["war"], offer["religion_id"]) == offer["side_id"]
	_drop_calls(state, _has_no_role)

func _has_no_role(offer: Dictionary) -> bool:
	return not offer["as_ally"] and not offer["as_member"]

# Czy któraś z tych religii pomaga w wojnie przeciw drugiej albo należy do koalicji przeciw niej.
func are_opposed(state: Node, a_id: String, b_id: String) -> bool:
	return CoalitionManager.new().are_opponents(state, a_id, b_id) or state.active_wars.any(func(war: War) -> bool:
		return (war.has_side(b_id) and a_id in supporters(war, war.other_side(b_id))) \
				or (war.has_side(a_id) and b_id in supporters(war, war.other_side(a_id))))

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
	for offer: Dictionary in state.pending_support_calls:
		if offer["religion_id"] in [a_id, b_id] and offer["side_id"] in [a_id, b_id]:
			offer["as_ally"] = false
	_drop_calls(state, _has_no_role)

# Pokonana religia nikogo nie wspiera i nikt nie wspiera jej. Wezwanie do jej wojny znika bez kary po obu stronach.
func on_defeat(state: Node, religion_id: String) -> void:
	for war: War in state.active_wars:
		war.drop_supporter(religion_id)
		if war.has_side(religion_id):
			for id: String in supporters(war, religion_id):
				war.drop_supporter(id)
	_drop_calls(state, func(offer: Dictionary) -> bool:
		return offer["religion_id"] == religion_id or offer["war"].has_side(religion_id))
