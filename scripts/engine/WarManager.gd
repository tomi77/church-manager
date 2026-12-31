class_name WarManager
extends RefCounted

# --- Stałe wojny ---
const MOBILIZATION_TURNS := 2
const OCCUPATION_TURNS := 2	# zwycięzca uderzenia umacnia się: w turze bitwy i w następnej
const WEARINESS_PER_TURN := 3.0
const WEARINESS_FORCED_PEACE := 90.0
const PEACE_WEARINESS_DECAY_PER_TURN := 1.0	# religia bez żadnej wojny (spec 02 §4)
const DECLARE_WAR_PRESTIGE := 10
const BORDER_DISPUTE_CB := "border_dispute"
const BORDER_DISPUTE_COST_MULTIPLIER := 2

# --- Prestiż za wynik wojny (spec 23, etap 6a) ---
const WIN_PRESTIGE := 20				# strona, która anektowała…
const WIN_PRESTIGE_PER_PROVINCE := 10	# …i za każdą prowincję…
const WIN_PRESTIGE_MAX := 50			# …ale razem najwyżej tyle
const DEFENSE_PRESTIGE := 20			# obrońca, który po bitwie niczego nie stracił i niczego nie zaanektował
const PROVINCE_LOSS_PRESTIGE := 15		# strona, która straciła prowincje
const PEACE_PRESTIGE_PER_TURN := 2
const PEACE_PRESTIGE_AFTER_TURNS := 10	# tyle pełnych tur bez wojny musi minąć przed pierwszą nagrodą

# --- Stałe siły militarnej ---
const BASE_POPULATION_FACTOR := 0.3
const BASE_PRESTIGE_FACTOR := 0.5

const CB_BONUS: Dictionary = {
	"krucjata": 0.30,
	"dzihad": 0.40,
	"wojna_sprawiedliwa": 0.20,
	"nawrocenie_mieczem": 0.10,
	"stlumienie_herezji": 0.15,
	"rewanz": 0.15,
	"border_dispute": 0.0,
}

# --- Stałe pokoju ---
const ACCEPT_WHITE_PEACE_WEARINESS := 40.0	# NPC przyjmuje biały pokój powyżej
const ACCEPT_ANNEXATION_WEARINESS := 60.0	# NPC oddaje okupowane prowincje powyżej
const PEACE_OFFER_COOLDOWN_TURNS := 5		# odstęp między propozycjami NPC dla gracza
const ASYMILACJA_AXIS_C_DELTA := 5.0   # Zasymiluj → anektujący przesuwa C w stronę synkretyzmu

# --- Modyfikatory terenu (strona, która trzyma prowincję) ---
const TERRAIN_DEFENDER_MODIFIERS: Dictionary = {
	"mountains": 0.15,
	"desert": 0.10,
	"fertile": 0.05,
	"plains": 0.0,
	"coast": 0.0,
}

# --- Kara za zmęczenie wojenne ---
const WEARINESS_PENALTIES: Array = [
	{"min": 75.0, "penalty": 0.30},
	{"min": 55.0, "penalty": 0.20},
	{"min": 30.0, "penalty": 0.10},
]

# --- 3 opcje Teologii klęski ---
const DEFEAT_OPTIONS: Array = [
	{"label": "Kara za grzechy", "axis": "A", "delta": 5.0},	  # Dogmatyzm
	{"label": "Wola niezbadana", "axis": "A", "delta": -8.0},	  # Mistycyzm
	{"label": "Reformujemy się", "axis": "B", "delta": -6.0},	  # Równouprawnienie
]

# --- CB z osi: każde CB wymaga zestawu reguł osi (wszystkie muszą być spełnione) ---
# Reguła: {"axis": X, "min": Y} = X >= Y; {"axis": X, "max": Y} = X <= Y
# UWAGA semantyka: min/max są INCLUSIVE na granicy (np. max=25 dopuszcza C=25).
# Spec używa strict ">" ("Ekskluzywizm >75"), ale konwencja repo (DoctrineManager.AXIS_THRESHOLDS)
# jest inclusive — celowo zachowujemy spójność.
const CB_AXIS_REQUIREMENTS: Dictionary = {
	"krucjata":			  [{"axis": "C", "max": 25.0}, {"axis": "D", "max": 40.0}],	  # Ekskl >75 + Doczesność >60
	"dzihad":			  [{"axis": "C", "max": 25.0}, {"axis": "D", "min": 70.0}],	  # Ekskl >75 + Transcendencja >70
	"wojna_sprawiedliwa": [{"axis": "B", "min": 60.0}, {"axis": "D", "max": 50.0}],	  # Hierarchia >60 + Doczesność >50
	"nawrocenie_mieczem": [{"axis": "C", "max": 40.0}, {"axis": "A", "min": 65.0}],	  # Ekskl >60 + Dogmatyzm >65
}

func available_casus_belli(attacker: Religion, defender: Religion, state: Node) -> Array[String]:
	var result: Array[String] = []
	for cb_id: String in CB_AXIS_REQUIREMENTS.keys():
		var rules: Array = CB_AXIS_REQUIREMENTS[cb_id]
		if _religion_matches_axis_rules(attacker, rules):
			result.append(cb_id)
	if defender.parent_religion_id == attacker.id and attacker.id != "":
		result.append("stlumienie_herezji")
	# Reaktywne CB Rewanż za zniewagę (Plan 07).
	# Defensywne guardy: state==null (testy bez state), attacker==defender (zdegenerowane grievance).
	if state != null \
	   and attacker.id != defender.id \
	   and attacker.interdict_grievance_from_id != "" \
	   and attacker.interdict_grievance_from_id == defender.id \
	   and attacker.interdict_grievance_until > state.current_turn:
		result.append("rewanz")
	# Zawsze ostatni: AI bierze pierwszy dostępny, a ten jest najdroższy i bez bonusu (spec 23).
	if state != null and attacker.id != defender.id and shares_border(attacker.id, defender.id, state):
		result.append(BORDER_DISPUTE_CB)
	return result

func shares_border(religion_id: String, other_id: String, state: Node) -> bool:
	for province: Province in state.province_graph.provinces_with_owner(other_id):
		if borders_province(religion_id, province.id, state):
			return true
	return false

# Graf jest symetryczny; surowe Province.neighbors z JSON nie zawsze.
func borders_province(religion_id: String, province_id: String, state: Node) -> bool:
	for neighbor_id: String in state.province_graph.get_neighbors(province_id):
		if state.province_graph.get_province(neighbor_id).owner == religion_id:
			return true
	return false

func find_war(religion_id: String, other_id: String, state: Node) -> War:
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if (war.attacker_id == religion_id and war.defender_id == other_id) \
				or (war.attacker_id == other_id and war.defender_id == religion_id):
			return war
	return null

# Która to z kolei tura bez wojny; 0 w trakcie wojny. Liczy od tury po końcu ostatniej wojny,
# a bez wojen od narodzin religii (od startu gry: tura 1).
func peace_turns(religion: Religion, state: Node) -> int:
	for war: War in state.active_wars:
		if war.state != "ENDED" and religion.id in [war.attacker_id, war.defender_id]:
			return 0
	var last_turn := religion.birth_turn
	for rel: RelationState in state.relations:
		if religion.id in [rel.religion_a_id, rel.religion_b_id]:
			last_turn = maxi(last_turn, rel.war_ended_turn)
	return state.current_turn - last_turn

func declare_cost(cb: String) -> int:
	return DECLARE_WAR_PRESTIGE * BORDER_DISPUTE_COST_MULTIPLIER if cb == BORDER_DISPUTE_CB else DECLARE_WAR_PRESTIGE

# Traktat wykluczający wojnę: "" | "alliance" | "vassal" | "coalition" (wspólne dla gracza i NPC).
func treaty_block_reason(attacker: Religion, defender: Religion, state: Node) -> String:
	if DiplomacyManager.new().get_or_create_relation(state, attacker.id, defender.id).alliance_active:
		return "alliance"
	if attacker.suzerain_id == defender.id or defender.suzerain_id == attacker.id:
		return "vassal"
	for coalition: Coalition in state.active_coalitions:
		if attacker.id in coalition.members and defender.id in coalition.members:
			return "coalition"
	return ""

# Czy religia padłaby z wyczerpania najpóźniej w turze po mobilizacji nowej wojny (co najwyżej jedna tura walk).
func is_exhausted(religion: Religion) -> bool:
	return religion.war_weariness + weariness_per_turn(religion) * (MOBILIZATION_TURNS + 1) >= WEARINESS_FORCED_PEACE

# "" = można wypowiedzieć; inaczej "invalid" | "game_over" | "target_defeated" | "at_war" | powód z treaty_block_reason
# | "attacker_exhausted" | "defender_exhausted" | "no_casus_belli" | "prestige".
func declare_block_reason(attacker_id: String, defender_id: String, cb: String, state: Node) -> String:
	var attacker: Religion = state.get_religion(attacker_id)
	var defender: Religion = state.get_religion(defender_id)
	if attacker == null or defender == null or attacker_id == defender_id:
		return "invalid"
	if state.is_game_over() or attacker.defeated_at_turn != -1:
		return "game_over"
	if defender.defeated_at_turn != -1:
		return "target_defeated"
	if find_war(attacker_id, defender_id, state) != null:
		return "at_war"
	var treaty := treaty_block_reason(attacker, defender, state)
	if treaty != "":
		return treaty
	if is_exhausted(attacker):
		return "attacker_exhausted"
	if is_exhausted(defender):
		return "defender_exhausted"
	if not available_casus_belli(attacker, defender, state).has(cb):
		return "no_casus_belli"
	if attacker.prestige < declare_cost(cb):
		return "prestige"
	return ""

func declarable_casus_belli(attacker: Religion, defender: Religion, state: Node) -> Array[String]:
	var result: Array[String] = []
	for cb: String in available_casus_belli(attacker, defender, state):
		if declare_block_reason(attacker.id, defender.id, cb, state) == "":
			result.append(cb)
	return result

func _religion_matches_axis_rules(religion: Religion, rules: Array) -> bool:
	for rule: Dictionary in rules:
		var axis: String = rule.get("axis", "")
		var value := religion.get_axis(axis)
		if rule.has("min") and value < rule["min"]:
			return false
		if rule.has("max") and value > rule["max"]:
			return false
	return true

func declare_war(attacker_id: String, defender_id: String, cb: String, state: Node) -> War:
	var attacker: Religion = state.get_religion(attacker_id)
	if declare_block_reason(attacker_id, defender_id, cb, state) != "":
		return null
	attacker.add_prestige(-declare_cost(cb))
	var war := War.new()
	war.attacker_id = attacker_id
	war.defender_id = defender_id
	war.casus_belli = cb
	war.state = "MOBILIZING"
	war.turns_in_state = 0
	state.active_wars.append(war)
	if attacker_id == state.player_religion_id:
		state.provoked_by_player[defender_id] = true
	# Plan 07: Rewanż jest jednorazowy — wyzeruj grievance po deklaracji.
	if cb == "rewanz":
		attacker.interdict_grievance_from_id = ""
		attacker.interdict_grievance_until = 0
	var dm := DiplomacyManager.new()
	var rel := dm.get_or_create_relation(state, attacker_id, defender_id)
	rel.military_tension = clampf(rel.military_tension + DiplomacyManager.DECLARE_WAR_TENSION_INCREASE, 0.0, 100.0)
	state.record_event("war_declared", attacker_id, defender_id)
	SupportManager.new().call_supporters(state, war)
	return war

# Zmęczenie strony wojny za turę, razem z doktryną. Wspierający liczy SupportManager.
func weariness_per_turn(religion: Religion) -> float:
	return WEARINESS_PER_TURN * DoctrineEffects.new().weariness_factor(religion)

func compute_army_strength(religion: Religion, target_province: Province, war: War, state: Node) -> float:
	# Napastnikowi w prognozie odejmujemy koszt wypowiedzenia, którego jeszcze nie zapłacił.
	var is_attacker := religion.id == war.attacker_id
	var prestige := maxi(0, religion.prestige - war.unpaid_prestige) if is_attacker else religion.prestige
	var factors := _army_factors(religion, state, prestige)
	# Powód wojny wzmacnia tylko napastnika (spec 23, etap 9b)
	var cb_modifier: float = CB_BONUS.get(war.casus_belli, 0.0) if religion.id == war.attacker_id else 0.0
	var strength := _army_power(factors, cb_modifier)
	# Teren pomaga stronie, która trzyma prowincję: właścicielowi albo okupantowi (spec 23)
	if target_province != null and religion.id == _holder_id(war, target_province, state):
		var terrain_bonus: float = TERRAIN_DEFENDER_MODIFIERS.get(target_province.terrain, 0.0)
		strength *= (1.0 + terrain_bonus)
	return strength

# Siła armii bez konkretnej wojny (spec 23, etap 9c-1): bez powodu wojny, terenu i pomocników, rozłożona
# na składniki, które sumują się do "total". "bonus" to cecha, Wezwanie Ummy i łaska z modlitwy.
func army_breakdown(religion: Religion, state: Node) -> Dictionary:
	var factors := _army_factors(religion, state, religion.prestige)
	var base: float = factors["population"] + factors["prestige"]
	var with_doctrine: float = base * factors["doctrine"]
	var rested: float = with_doctrine * (1.0 - factors["weariness"])
	var total := _army_power(factors, 0.0)
	return {"population": factors["population"], "prestige": factors["prestige"], "doctrine": with_doctrine - base,
		"weariness": rested - with_doctrine, "bonus": total - rested, "total": total}

# own_prestige: prestiż, z którego liczy się armia (w prognozie napastnika już bez kosztu wypowiedzenia).
func _army_factors(religion: Religion, state: Node, own_prestige: int) -> Dictionary:
	var pop_total := 0
	for p: Province in state.province_graph.provinces_with_owner(religion.id):
		pop_total += p.population
	var prestige := own_prestige + OwnActionManager.new().army_prestige(state, religion)
	var weariness_penalty := 0.0
	for rule: Dictionary in WEARINESS_PENALTIES:
		if religion.war_weariness >= rule["min"]:
			weariness_penalty = rule["penalty"]
			break  # WEARINESS_PENALTIES posortowane od max do min
	return {"population": float(pop_total) * BASE_POPULATION_FACTOR,
		"prestige": float(prestige) * BASE_PRESTIGE_FACTOR,
		"doctrine": DoctrineEffects.new().army_factor(religion), "weariness": weariness_penalty,
		"trait_action": TraitManager.new().army_factor(state, religion) * OwnActionManager.new().army_factor(state, religion),
		"prayer": PrayerManager.new().army_factor(state, religion)}

# Kolejność mnożeń jest częścią wyniku (zaokrąglenia), więc wspólna.
func _army_power(factors: Dictionary, cb_modifier: float) -> float:
	var base: float = factors["population"] + factors["prestige"]
	var strength: float = base * factors["doctrine"] * (1.0 + cb_modifier) * (1.0 - factors["weariness"])
	strength *= factors["trait_action"]
	strength *= factors["prayer"]
	return strength

func _holder_id(war: War, province: Province, state: Node) -> String:
	for side_id: String in [war.attacker_id, war.defender_id]:
		if provinces_occupied_by(war, side_id, state).has(province.id):
			return side_id
	return province.owner

func annexation_terms(war: War, state: Node) -> Dictionary:
	return {"annexation": {"provinces": claimable_provinces(war, occupier_id(war, state), state), "policy": "nawracaj"}}

# Pokonany gracz tylko obserwuje, więc jego religią rządzą reguły NPC.
func player_decides(religion_id: String, state: Node) -> bool:
	return religion_id == state.player_religion_id and state.get_religion(religion_id).defeated_at_turn == -1

# "" = można zaproponować (NPC się zgodzi albo gracz dostanie propozycję); inaczej "game_over"
# | "war_ended" | "invalid" | "no_occupation" | "cooldown" | "refused".
func peace_block_reason(war: War, proposer_id: String, terms: Dictionary, state: Node) -> String:
	if state.is_game_over():
		return "game_over"
	if war.state == "ENDED":
		return "war_ended"
	if proposer_id != war.attacker_id and proposer_id != war.defender_id:
		return "invalid"
	# Prowincji może żądać tylko strona, która je okupuje, więc to ona będzie nowym właścicielem.
	if terms.has("annexation") and (proposer_id != occupier_id(war, state) \
			or demanded_provinces(war, terms, state).is_empty()):
		return "no_occupation"
	var other_id := war.other_side(proposer_id)
	if player_decides(other_id, state):
		return "cooldown" if state.current_turn < war.next_peace_offer_turn else ""
	return "" if _npc_accepts_peace(other_id, terms, state) else "refused"

# Zgoda NPC kończy wojnę od razu; propozycja dla gracza czeka w pending_peace_offers.
func propose_peace(war: War, proposer_id: String, terms: Dictionary, state: Node) -> bool:
	if peace_block_reason(war, proposer_id, terms, state) != "":
		return false
	var other_id := war.other_side(proposer_id)
	if not player_decides(other_id, state):
		return conclude_peace(war, terms, state)
	var offer := PeaceOffer.new()
	offer.war = war
	offer.from_id = proposer_id
	offer.terms = terms
	war.next_peace_offer_turn = state.current_turn + PEACE_OFFER_COOLDOWN_TURNS
	state.pending_peace_offers.append(offer)
	state.record_event("peace_offer", proposer_id, other_id)
	return true

# Propozycja traci ważność, gdy wojna się skończyła albo okupant nie może już dostać żadnej z żądanych prowincji
# (nie okupuje ich albo sam przegrał).
func is_offer_valid(offer: PeaceOffer, state: Node) -> bool:
	return offer.war.state != "ENDED" \
			and (not offer.terms.has("annexation") or not demanded_provinces(offer.war, offer.terms, state).is_empty())

func answer_peace_offer(offer: PeaceOffer, accept: bool, state: Node) -> bool:
	if not state.pending_peace_offers.has(offer):
		return false
	state.pending_peace_offers.erase(offer)
	if not accept or state.is_game_over() or not is_offer_valid(offer, state):
		return false
	return conclude_peace(offer.war, offer.terms, state)

# Żądane prowincje, które okupant nadal może dostać.
func demanded_provinces(war: War, terms: Dictionary, state: Node) -> Array[String]:
	var demanded: Array = terms.get("annexation", {}).get("provinces", [])
	return claimable_provinces(war, occupier_id(war, state), state).filter(func(id: String) -> bool: return demanded.has(id))

func _npc_accepts_peace(npc_id: String, terms: Dictionary, state: Node) -> bool:
	var npc: Religion = state.get_religion(npc_id)
	# Zgodnie ze specem NPC bez prowincji przyjmuje każdy pokój, także gdy sam coś okupuje.
	if npc == null or state.province_graph.provinces_with_owner(npc_id).is_empty():
		return true
	return npc.war_weariness > (ACCEPT_ANNEXATION_WEARINESS if terms.has("annexation") else ACCEPT_WHITE_PEACE_WEARINESS)

# Kończy wojnę na podanych warunkach, bez pytania drugiej strony (zgodę sprawdza propose_peace).
func conclude_peace(war: War, terms: Dictionary, state: Node) -> bool:
	if war.state == "ENDED":
		return false
	var annexed := 0
	var taker_id := occupier_id(war, state)
	if terms.has("annexation"):
		var ann: Dictionary = terms["annexation"]
		var provinces: Array = ann.get("provinces", [])
		var policy: String = ann.get("policy", "nawracaj")
		annexed = _apply_annexation(war, taker_id, provinces, policy, state)
	if terms.has("forced_council"):
		var fc: Dictionary = terms["forced_council"]
		var axis: String = fc.get("axis", "")
		var delta: float = fc.get("delta", 0.0)
		_apply_forced_council(war, axis, delta, state)
	if terms.has("clergy_extermination"):
		var ce: Dictionary = terms["clergy_extermination"]
		var faction_id: String = ce.get("faction_id", "")
		_apply_clergy_extermination(war, faction_id, state)
	_end_war(war, "WIN" if annexed > 0 else "DRAW", "", taker_id, annexed, state)
	return true

# Jedyne miejsce, w którym kończy się wojna, więc nagrody liczą się dokładnie raz.
# loser_id == "" przy pokoju bez wymuszonej porażki; taker_id liczy się tylko przy annexed > 0.
# Okupacja nie zmieniała właściciela, więc bez aneksji prowincje po prostu zostają u niego.
func _end_war(war: War, outcome: String, loser_id: String, taker_id: String, annexed: int, state: Node) -> void:
	war.state = "ENDED"
	war.outcome = outcome
	state.active_wars.erase(war)
	SupportManager.new().end_war(state, war)
	DiplomacyManager.new().get_or_create_relation(state, war.attacker_id, war.defender_id).war_ended_turn = state.current_turn
	for offer: PeaceOffer in state.pending_peace_offers.duplicate():
		if offer.war == war:
			state.pending_peace_offers.erase(offer)
	state.record_event("war_ended", war.attacker_id, war.defender_id)
	if annexed > 0 and taker_id == war.attacker_id:
		state.get_religion(taker_id).offensive_annexation_turn = state.current_turn
	for side_id: String in [war.attacker_id, war.defender_id]:
		_change_war_prestige(side_id, war.other_side(side_id), _war_prestige(war, side_id, loser_id, taker_id, annexed), state)

# Nagroda albo strata jednej strony za wynik wojny. Zdobywca dostaje nagrodę za zwycięstwo w obu rolach;
# nagroda za obronę jest dla obrońcy, który nic nie stracił i nic nie zdobył.
func _war_prestige(war: War, religion_id: String, loser_id: String, taker_id: String, annexed: int) -> int:
	if annexed > 0:
		return mini(WIN_PRESTIGE_MAX, WIN_PRESTIGE + WIN_PRESTIGE_PER_PROVINCE * annexed) if religion_id == taker_id \
				else -PROVINCE_LOSS_PRESTIGE
	return DEFENSE_PRESTIGE if religion_id == war.defender_id \
			and VictoryManager.new().is_defense_won(war, loser_id, annexed) else 0

# Prognoza dla UI: o ile zmieni się prestiż tej strony, jeśli pokój na tych warunkach stanie teraz.
func peace_prestige_change(war: War, terms: Dictionary, religion_id: String, state: Node) -> int:
	var delta := _war_prestige(war, religion_id, "", occupier_id(war, state), demanded_provinces(war, terms, state).size())
	return maxi(delta, -state.get_religion(religion_id).prestige)

# Zdarzenie podaje faktyczną zmianę: prestiż nie spada poniżej zera.
func _change_war_prestige(religion_id: String, opponent_id: String, delta: int, state: Node) -> void:
	var religion: Religion = state.get_religion(religion_id)
	if religion == null:
		return
	var before := religion.prestige
	religion.add_prestige(delta)
	if religion.prestige != before:
		state.record_event("war_prestige", religion_id, opponent_id, "", religion.prestige - before)

func _apply_annexation(war: War, taker_id: String, province_ids: Array, policy: String, state: Node) -> int:
	var taker: Religion = state.get_religion(taker_id)
	var taken := 0
	var claimable := claimable_provinces(war, taker_id, state)
	for province_id in province_ids:
		if not claimable.has(province_id):
			continue  # tylko okupowane i nadal należące do przeciwnika
		var province: Province = state.province_graph.get_province(province_id)
		var lost_temple := province.change_owner(taker_id)
		state.record_event("annexed", war.other_side(taker_id), taker_id, province_id)
		if lost_temple:
			LandManager.new().record_temple_lost(state, war.other_side(taker_id), province_id)
		taken += 1
		match policy:
			"wypedz":
				province.population = 0
			"nawracaj":
				pass  # zostaje populacja i pressure
			"zasymiluj":
				if taker != null:
					taker.shift_axis("C", ASYMILACJA_AXIS_C_DELTA)
	return taken

func _apply_forced_council(war: War, axis: String, delta: float, state: Node) -> void:
	var defender: Religion = state.get_religion(war.defender_id)
	if defender == null or axis == "":
		return
	defender.shift_axis(axis, delta)

func _apply_clergy_extermination(war: War, faction_id: String, state: Node) -> void:
	var defender: Religion = state.get_religion(war.defender_id)
	if defender == null or faction_id == "":
		return
	var target: Faction = defender.get_faction(faction_id)
	if target == null:
		return
	var redistributed := target.influence
	defender.factions.erase(target)
	if defender.factions.size() > 0:
		var share := redistributed / float(defender.factions.size())
		for f: Faction in defender.factions:
			f.influence += share

func force_loss(war: War, loser_id: String, state: Node) -> void:
	if war.state == "ENDED":
		return
	# Spec 23: zwycięzca bierze to, co okupuje; okupacja pokonanego przepada.
	var winner_id := war.other_side(loser_id)
	var lost := claimable_provinces(war, winner_id, state)
	var annexed := _apply_annexation(war, winner_id, lost, "nawracaj", state)
	_end_war(war, "LOSS", loser_id, winner_id, annexed, state)
	var ev := DefeatEvent.new()
	ev.religion_id = loser_id
	ev.opponent_id = winner_id
	ev.cb = war.casus_belli
	ev.lost_provinces = lost
	ev.options = DEFEAT_OPTIONS.duplicate(true)
	state.pending_defeat_events.append(ev)

func resolve_defeat(event: DefeatEvent, option_index: int, state: Node) -> void:
	if option_index < 0 or option_index >= event.options.size():
		return
	var option: Dictionary = event.options[option_index]
	var religion: Religion = state.get_religion(event.religion_id)
	if religion == null:
		return
	religion.shift_axis(option.get("axis", ""), option.get("delta", 0.0))
	state.pending_defeat_events.erase(event)

# Prowincje przeciwnika, które ta strona zajęła w tej wojnie. Okupacja nie zmienia właściciela;
# prowincja przejęta w schizmie, nawróceniu albo innej wojnie przestaje być okupowana (spec 23).
func provinces_occupied_by(war: War, side_id: String, state: Node) -> Array[String]:
	var owner_id := war.other_side(side_id)
	return war.taken_by(side_id).filter(func(province_id: String) -> bool:
		var province: Province = state.province_graph.get_province(province_id)
		return province != null and province.owner == owner_id)

# Prowincje, które ta strona może dostać po wojnie: okupowane, chyba że sama już przegrała. Pokonana religia
# zawiera tylko biały pokój i nie bierze ziemi także po klęsce przeciwnika (spec 23, etap 7b).
func claimable_provinces(war: War, side_id: String, state: Node) -> Array[String]:
	var side: Religion = state.get_religion(side_id)
	if side == null or side.defeated_at_turn != -1:
		return []
	return provinces_occupied_by(war, side_id, state)

# Kto okupuje w tej wojnie; "" = nikt. Najwyżej jedna strona, bo strona, której ziemię trzyma wróg, może tylko odbijać.
func occupier_id(war: War, state: Node) -> String:
	for side_id: String in [war.attacker_id, war.defender_id]:
		if not provinces_occupied_by(war, side_id, state).is_empty():
			return side_id
	return ""

# Wszystkie prowincje okupowane w tej wojnie; kto je trzyma, mówi occupier_id.
func occupied_provinces(war: War, state: Node) -> Array[String]:
	return provinces_occupied_by(war, war.attacker_id, state) + provinces_occupied_by(war, war.defender_id, state)

# Prowincja utracona przez właściciela nie wraca do okupacji bez nowej bitwy, nawet gdy ten ją odzyska.
func drop_lost_occupations(war: War, state: Node) -> void:
	war.contested_provinces = provinces_occupied_by(war, war.attacker_id, state)
	war.counter_provinces = provinces_occupied_by(war, war.defender_id, state)

# "" = ta strona może uderzyć; inaczej "game_over" | "war_ended" | "mobilizing" | "resting" | "used"
# | "invalid_target" | "occupied" | "own_land_first" | "not_adjacent". Wspólna bramka gracza, AI i UI.
# Własna prowincja jest celem tylko pod okupacją (odbicie, bez wymogu granicy).
func attack_block_reason(war: War, striker_id: String, province_id: String, state: Node) -> String:
	var striker: Religion = state.get_religion(striker_id)
	if state.is_game_over() or (striker != null and striker.defeated_at_turn != -1):
		return "game_over"
	match war.state:
		"ENDED": return "war_ended"
		"MOBILIZING": return "mobilizing"
	if state.current_turn < war.resting_until.get(striker_id, 0):
		return "resting"
	if war.last_strike_turn.get(striker_id, 0) == state.current_turn:
		return "used"
	var enemy_id := war.other_side(striker_id)
	var target: Province = state.province_graph.get_province(province_id)
	if striker == null or not war.has_side(striker_id) or target == null or state.get_religion(enemy_id) == null:
		return "invalid_target"
	var lost := provinces_occupied_by(war, enemy_id, state)
	if target.owner == striker_id:
		return "" if lost.has(province_id) else "invalid_target"
	if target.owner != enemy_id:
		return "invalid_target"
	if provinces_occupied_by(war, striker_id, state).has(province_id):
		return "occupied"
	if not lost.is_empty():
		return "own_land_first"
	if not borders_province(striker_id, province_id, state):
		return "not_adjacent"
	return ""

func attackable_provinces(war: War, striker_id: String, state: Node) -> Array[String]:
	var result: Array[String] = []
	for owner_id: String in [war.other_side(striker_id), striker_id]:
		for province: Province in state.province_graph.provinces_with_owner(owner_id):
			if attack_block_reason(war, striker_id, province.id, state) == "":
				result.append(province.id)
	return result

# Wojna, w której przeciwnik okupuje tę prowincję tej religii; przy kilku najpierw ta, w której można uderzyć już teraz.
func recapture_war(religion_id: String, province_id: String, state: Node) -> War:
	var found: War = null
	for war: War in state.active_wars:
		if war.state == "ENDED" or not war.has_side(religion_id) \
				or not provinces_occupied_by(war, war.other_side(religion_id), state).has(province_id):
			continue
		if attack_block_reason(war, religion_id, province_id, state) == "":
			return war
		if found == null:
			found = war
	return found

func win_chance(war: War, striker_id: String, province_id: String, state: Node) -> float:
	var target: Province = state.province_graph.get_province(province_id)
	var strike := _side_strength(war, striker_id, target, state) \
			* TraitManager.new().strike_factor(state, striker_id, target)
	var defense := _side_strength(war, war.other_side(striker_id), target, state)
	var total := strike + defense
	return 0.5 if total <= 0.0 else strike / total

# Własna siła strony razem ze wsparciem sojuszników i koalicji.
func _side_strength(war: War, side_id: String, target: Province, state: Node) -> float:
	var own := compute_army_strength(state.get_religion(side_id), target, war, state)
	return own + SupportManager.new().support_strength(war, side_id, target, own, state)

# rng == null: globalny randf(); testy i AI podają własny, seedowany.
func attack_province(war: War, striker_id: String, province_id: String, state: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	# Bez tego stara okupacja mogłaby wrócić, gdy okupuje już druga strona.
	drop_lost_occupations(war, state)
	var reason := attack_block_reason(war, striker_id, province_id, state)
	if reason != "":
		return {"victory": false, "p_win": 0.0, "error": reason}
	var p_win := win_chance(war, striker_id, province_id, state)
	var roll := randf() if rng == null else rng.randf()
	var victory := roll < p_win
	LandManager.new().apply_battle_losses(war, state.province_graph.get_province(province_id),
			striker_id if victory else war.other_side(striker_id), state)
	war.last_strike_turn[striker_id] = state.current_turn
	if victory == (striker_id == war.attacker_id):
		war.battles_won += 1
	else:
		war.battles_lost += 1
	if victory:
		var enemy_id := war.other_side(striker_id)
		war.resting_until[striker_id] = state.current_turn + OCCUPATION_TURNS
		if state.province_graph.get_province(province_id).owner == striker_id:
			war.taken_by(enemy_id).erase(province_id)
			state.record_event("recaptured", enemy_id, striker_id, province_id)
		else:
			war.taken_by(striker_id).append(province_id)
			state.record_event("occupied", enemy_id, striker_id, province_id)
	return {"victory": victory, "p_win": p_win, "error": ""}
