class_name DiplomacyManager
extends RefCounted

# --- Stałe akcji dyplomatycznych ---
const ALLIANCE_PRESTIGE_COST := 20
const INTERDICT_PRESTIGE_COST := 15
const PEACE_COUNCIL_PRESTIGE_COST := 25

# --- Stałe wskaźników i progów ---
const ALLIANCE_TRUST_THRESHOLD := 50.0		 # zaufanie co najmniej tyle albo…
const ALLIANCE_ECONOMIC_THRESHOLD := 60.0	 # …współpraca ekonomiczna co najmniej tyle, albo…
const ALLIANCE_COMMON_ENEMY_TRUST := 35.0	 # …zaufanie co najmniej tyle przy wspólnym wrogu
const COMMON_ENEMY_TENSION := 50.0			 # wspólny wróg: obie strony mają z nim napięcie co najmniej tyle
const CONSENT_TENSION_LIMIT := 50.0			 # sojusz i zgoda NPC wymagają napięcia poniżej tej wartości
const NO_CONTACT_COST_MULTIPLIER := 1.5		 # sojusz, misjonarze i sobór bez kontaktu
const ALLIANCE_EXCLUSIVITY_BLOCK := 20.0	 # C <20 (Ekskluzywizm >80); blokada sojuszu tylko gdy target Synkretyzm >60 (zob. ALLIANCE_PARTNER_SYNKRETYZM_BLOCK)
const ALLIANCE_PARTNER_SYNKRETYZM_BLOCK := 60.0	 # partner Synkretyzm >60 → wzmacnia blokadę Ekskluzywizmu
const COALITION_THREAT_THRESHOLD := 50.0
const COALITION_MEMBER_TENSION_THRESHOLD := 40.0   # NPC kwalifikuje się i akceptuje członkostwo deterministycznie powyżej tego progu
const COALITION_DISSOLUTION_THREAT := 30.0
const COALITION_DISSOLUTION_PEACE_TURNS := 5
const PEACE_TENSION_DECAY_PER_TURN := 1.0	 # zanik military_tension przy pokoju

# --- Stałe efektów akcji ---
const ALLIANCE_TENSION_DROP := 15.0			 # Napięcie militarne -15 obu stronom
const BREAK_ALLIANCE_PRESTIGE_LOSS := 10
const BREAK_ALLIANCE_TENSION_INCREASE := 20.0
const INTERDICT_TENSION_INCREASE := 20.0	 # Napięcie militarne +20
const INTERDICT_TRUST_DECREASE := 25.0		 # Zaufanie teologiczne -25
const PEACE_COUNCIL_WEARINESS_DROP := 30.0	 # war_weariness -= 30
const DECLARE_WAR_TENSION_INCREASE := 20.0	 # przy declare_war: military_tension +20

# --- Stałe threat index ---
const THREAT_PER_ACTIVE_WAR := 20.0			 # każda wojna jako atakujący
const THREAT_PER_PASSIVE_WAR := 5.0			 # każda wojna jako broniący (mniejszy wkład, bo defensywa)
const THREAT_MAX := 100.0

# --- Stałe modyfikatorów osi (Plan 05) ---
const HIERARCHIA_COST_THRESHOLD := 60.0		 # B>60 → tańsze akcje
const HIERARCHIA_COST_MULTIPLIER := 0.8		 # -20% kosztu prestiżu
const SYNKRETYZM_TRUST_LOW_THRESHOLD := 60.0	 # C>60 → +20% trust gain
const SYNKRETYZM_TRUST_HIGH_THRESHOLD := 75.0	 # C>75 → +35% trust gain
const SYNKRETYZM_TRUST_LOW_MULTIPLIER := 1.20
const SYNKRETYZM_TRUST_HIGH_MULTIPLIER := 1.35

# --- Stałe Soboru Ekumenicznego (Plan 05) ---
const COUNCIL_PRESTIGE_COST := 30
const COUNCIL_PRESTIGE_GAIN := 15			   # dla obu stron, po opłaceniu kosztu
const COUNCIL_TRUST_THRESHOLD := 40.0		   # zaufanie powyżej
const COUNCIL_SYNKRETYZM_THRESHOLD := 35.0	   # Synkretyzm zwołującego co najmniej
const COUNCIL_MIN_AXIS_DELTA := 3.0			   # najmniejsze przesunięcie strony; różnica osi poniżej 2 × tyle blokuje sobór
const COUNCIL_MAX_AXIS_DELTA := 8.0			   # największe przesunięcie strony
const COUNCIL_TRUST_GAIN := 15.0
const COUNCIL_REPEAT_TURNS := 10			   # po soborze w turze T ta sama para znowu od T+10
const COUNCIL_TENSION_DROP := 10.0
const BLOCK_TENSION_FOR_DIALOGUE := 85.0	   # napięcie >85 blokuje dialog

# --- Stałe Misjonarzy Wymiennych (Plan 05) ---
const MISSIONARIES_PRESTIGE_COST := 10
const MISSIONARIES_TRUST_THRESHOLD := 30.0
const MISSIONARIES_TURNS := 3
const MISSIONARIES_MAX_EXCHANGES := 3		   # tyle wysłanych wymian w toku na religię; jedna wymiana na parę
const MISSIONARIES_TRUST_GAIN := 10.0
const MISSIONARIES_EXCLUSIVITY_BLOCK := 20.0   # C<20 → Ekskluzywizm>80 source blokuje wysyłkę misjonarzy. Celowo odrębne od ALLIANCE_EXCLUSIVITY_BLOCK — declare_alliance ma węższą blokadę (Task 6: + Synkretyzm partnera).

# --- Stałe efektów zwrotnych Misjonarzy (Plan 05) ---
const DOGMATYZM_RESISTANCE_THRESHOLD := 70.0   # A>70 → -50% siła obcej idei
const DOGMATYZM_IDEA_DELTA_MULTIPLIER := 0.5
const EKSKLUZYWIZM_FACTION_THRESHOLD := 30.0   # C<30 → Ekskluzywizm >70 → bump frakcji
const EKSKLUZYWIZM_FACTION_TENSION_BUMP := 10.0

# UWAGA: w Plan 06 mamy dwa "5-turowe" timery o RÓŻNYCH semantykach:
# vassal_council_cooldown_until używa `<=` (5 tur blokady); interdict_immunity_until używa `>` (4 tury blokady).

# --- Stałe Wasalstwa (Plan 06) ---
const SUZERAINTY_DOGMATYZM_BLOCK := 80.0	   # A>=80 blokuje uznanie zwierzchnictwa (spec 03 sek.3)
const SUZERAINTY_TRUST_THRESHOLD := 40.0	   # trust>40 wymagane
const VASSAL_PROVINCE_RATIO := 2			   # klient NPC: patron ma co najmniej tyle razy więcej prowincji
const VASSAL_THREAT_TENSION := 70.0		   # klient NPC: takie napięcie z kimś innym niż patron to zagrożenie
const SUZERAINTY_PATRON_PRESTIGE_GAIN := 20	   # one-time bonus prestiżu patrona
const SUZERAINTY_ECON_GAIN := 20.0			   # one-time bonus economic_cooperation
const RENOUNCE_PRESTIGE_LOSS := 10
const RENOUNCE_TENSION_INCREASE := 30.0
const RELEASE_TENSION_DROP := 10.0
const VASSALAGE_REPEAT_TURNS := 10			   # po rozstaniu w turze T ta sama para znowu od T+10; chroni też przed zbieraniem premii

# --- Stałe ekonomii (Plan 06) ---
const PASSIVE_INCOME_PER_TURN := 5			   # bazowy dochód zasobów wszystkich religii
const TRIBUTE_PER_TURN := 3					   # przepływ klient → patron

# --- Stałe Buntu (Plan 06) ---
const REVOLT_FACTION_TENSION_THRESHOLD := 80.0 # tension dominującej frakcji klienta > 80 → bunt
const REVOLT_TENSION_INCREASE := 30.0		   # military_tension klient↔patron po buncie
const REVOLT_TENSION_RELIEF := 40.0			   # spadek tension dominującej frakcji klienta po buncie

# --- Stałe Soboru Wasalnego (Plan 06) ---
const VASSAL_COUNCIL_HIERARCHIA_THRESHOLD := 75.0  # B>75 patrona
const VASSAL_COUNCIL_PRESTIGE_COST := 30
const VASSAL_COUNCIL_MIN_AXIS_DELTA := 3.0
const VASSAL_COUNCIL_MAX_AXIS_DELTA := 8.0
const VASSAL_COUNCIL_CLIENT_TENSION_BUMP := 15.0   # bump tension dominującej frakcji klienta
const VASSAL_COUNCIL_COOLDOWN_TURNS := 5

# --- Stałe Soboru Ludowego (Plan 06) ---
const PEOPLE_COUNCIL_ROWNOUPRAWNIENIE_THRESHOLD := 30.0	 # B<30 (Równouprawnienie >70)
const PEOPLE_COUNCIL_PRESTIGE_COST := 15
const PEOPLE_COUNCIL_IMMUNITY_TURNS := 5   # uwaga: interdict_block_reason używa `>` (nie `<=` jak vassal cooldown) → immunity wygasa DOKŁADNIE na turze T+5 (efektywnie 4 tury blokady)

# --- Stałe Grievance po Interdykcie (Plan 07) ---
# Pełne tury po turze interdyktu T: Rewanż działa do T+10 włącznie. interdict_grievance_until = T+11
# jest granicą wyłączną, więc ostatnia tura to wartość minus 1.
const GRIEVANCE_WINDOW_TURNS := 10

# --- Potępienie (spec 23, etap 5b) ---
const CONDEMNATION_THREAT := 15.0
const CONDEMNATION_TURNS := 10	# rozliczenia tur T..T+9; granica wyłączna
const CONDEMNATION_JOIN_TENSION := 50.0
const CONDEMNATION_JOIN_PRESTIGE := 5
const CONDEMNATION_JOIN_TENSION_INCREASE := 10.0
const INTERDICT_REPEAT_TURNS := 10	# po interdykcie w turze T ten sam autor potępi tę religię znowu od T+10

# --- Stałe trust bootstrap (Plan 21) ---
const AFFINITY_SAME_FAMILY := 35.0
const AFFINITY_RELATED_FAMILY := 20.0
const AFFINITY_CROSS_FAMILY := 5.0
const TRUST_AFFINITY_DRIFT_PER_TURN := 0.5
const RELATED_FAMILY_PAIRS := [
	["abrahamic", "iranian"],    # monoteistyczny ferment (Sassanid ↔ Bizancjum)
	["iranian", "dharmic"],      # Indo-Iranian roots + Manichaeism syncretism
	["iranian", "pagan"],        # Indo-European common roots (Avesta ↔ Rig Veda)
]

# --- Stałe economic bootstrap (Plan 22) ---
const ECON_AFFINITY_STRONG_BORDER := 30.0      # 3+ par sąsiednich prowincji
const ECON_AFFINITY_LIMITED_CONTACT := 15.0    # 1-2 pary
const ECON_AFFINITY_NO_CONTACT := 5.0          # 0 par (symboliczny baseline)
const ECON_AFFINITY_DRIFT_PER_TURN := 0.5
const ECON_STRONG_BORDER_PAIRS_THRESHOLD := 3  # próg par dla "strong border"

func _pair_key(a: String, b: String) -> Array:
	var pair: Array = [a, b]
	pair.sort()
	return pair

# Sam odczyt; null = pary jeszcze nic nie łączy. Do przeglądania osób trzecich: samo sprawdzenie nie może zakładać im relacji, bo ruszyłby ich dryf.
func find_relation(state: Node, a: String, b: String) -> RelationState:
	var key := _pair_key(a, b)
	for rel: RelationState in state.relations:
		if rel.religion_a_id == key[0] and rel.religion_b_id == key[1]:
			return rel
	return null

func get_or_create_relation(state: Node, a: String, b: String) -> RelationState:
	var found := find_relation(state, a, b)
	if found != null:
		return found
	var key := _pair_key(a, b)
	var new_rel := RelationState.new()
	new_rel.religion_a_id = key[0]
	new_rel.religion_b_id = key[1]
	state.relations.append(new_rel)
	return new_rel

func compute_threat_index(state: Node, religion_id: String) -> float:
	var threat := 0.0
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if war.attacker_id == religion_id:
			threat += THREAT_PER_ACTIVE_WAR
		elif war.defender_id == religion_id:
			threat += THREAT_PER_PASSIVE_WAR
	var religion: Religion = state.get_religion(religion_id)
	if religion != null and religion.condemned_until > state.current_turn:
		threat += CONDEMNATION_THREAT
	return clampf(threat, 0.0, THREAT_MAX)

# --- Wspólne części bramek (spec 23, etap 6a) ---

# Początek każdej bramki, w której jedna religia zwraca się do drugiej: "" | "invalid" | "game_over" | "target_defeated".
func _parties_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	if source == null or target == null or source_id == target_id:
		return "invalid"
	if state.is_game_over() or source.defeated_at_turn != -1:
		return "game_over"
	return "target_defeated" if target.defeated_at_turn != -1 else ""

# Kontakt: wspólna granica albo jedna prowincja pomiędzy.
func has_contact(state: Node, a_id: String, b_id: String) -> bool:
	var graph: ProvinceGraph = state.province_graph
	for province: Province in graph.provinces_with_owner(a_id):
		for near_id: String in graph.get_neighbors(province.id):
			if graph.get_province(near_id).owner == b_id:
				return true
			for far_id: String in graph.get_neighbors(near_id):
				if graph.get_province(far_id).owner == b_id:
					return true
	return false

# Koszt sojuszu, misjonarzy i soboru: zniżka za Hierarchię, dopłata bez kontaktu.
func action_cost(state: Node, base_cost: int, source_id: String, target_id: String) -> int:
	var cost := base_cost * _axis_cost_modifier(state.get_religion(source_id))
	return roundi(cost if has_contact(state, source_id, target_id) else cost * NO_CONTACT_COST_MULTIPLIER)

# Trzecia religia, z którą obie strony mają wysokie napięcie; "" = żadna.
func common_enemy(state: Node, a_id: String, b_id: String) -> String:
	for other: Religion in state.all_religions():
		if other.id in [a_id, b_id] or other.defeated_at_turn != -1:
			continue
		var with_a := find_relation(state, a_id, other.id)
		var with_b := find_relation(state, b_id, other.id)
		if with_a != null and with_a.military_tension >= COMMON_ENEMY_TENSION \
				and with_b != null and with_b.military_tension >= COMMON_ENEMY_TENSION:
			return other.id
	return ""

# "" = można zawrzeć; inaczej powód z _parties_block_reason | "allied" | "at_war" | "tension" | "exclusivity"
# | "closeness" | "prestige". Wspólna bramka gracza, NPC i UI. Nie ma osobnej zgody NPC: warunki dotyczą pary,
# więc NPC zgadza się zawsze, gdy bramka puszcza.
func alliance_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var parties := _parties_block_reason(state, source_id, target_id)
	if parties != "":
		return parties
	var source: Religion = state.get_religion(source_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	if rel.alliance_active:
		return "allied"
	if WarManager.new().find_war(source_id, target_id, state) != null:
		return "at_war"
	if rel.military_tension >= CONSENT_TENSION_LIMIT:
		return "tension"
	if source.get_axis("C") < ALLIANCE_EXCLUSIVITY_BLOCK \
			and state.get_religion(target_id).get_axis("C") > ALLIANCE_PARTNER_SYNKRETYZM_BLOCK:
		return "exclusivity"
	if rel.theological_trust < ALLIANCE_TRUST_THRESHOLD and rel.economic_cooperation < ALLIANCE_ECONOMIC_THRESHOLD \
			and (rel.theological_trust < ALLIANCE_COMMON_ENEMY_TRUST or common_enemy(state, source_id, target_id) == ""):
		return "closeness"
	if source.prestige < action_cost(state, ALLIANCE_PRESTIGE_COST, source_id, target_id):
		return "prestige"
	return ""

func declare_alliance(state: Node, source_id: String, target_id: String) -> bool:
	if alliance_block_reason(state, source_id, target_id) != "":
		return false
	state.get_religion(source_id).add_prestige(-action_cost(state, ALLIANCE_PRESTIGE_COST, source_id, target_id))
	var rel := get_or_create_relation(state, source_id, target_id)
	rel.alliance_active = true
	rel.military_tension = clampf(rel.military_tension - ALLIANCE_TENSION_DROP, 0.0, 100.0)
	state.record_event("alliance_made", source_id, target_id)
	return true

# Bez karencji: sojusz od razu przestaje blokować wojnę; inne bramki działają dalej (spec 23).
func break_alliance(state: Node, source_id: String, target_id: String) -> bool:
	var source: Religion = state.get_religion(source_id)
	if source == null or state.get_religion(target_id) == null or source_id == target_id:
		return false
	var rel := get_or_create_relation(state, source_id, target_id)
	if state.is_game_over() or source.defeated_at_turn != -1 or not rel.alliance_active:
		return false
	rel.alliance_active = false
	rel.alliance_ended_turn = state.current_turn
	source.add_prestige(-BREAK_ALLIANCE_PRESTIGE_LOSS)
	rel.military_tension = clampf(rel.military_tension + BREAK_ALLIANCE_TENSION_INCREASE, 0.0, 100.0)
	state.record_event("alliance_broken", source_id, target_id)
	return true

# "" = można rzucić; inaczej "invalid" | "game_over" | "target_defeated" | "immune" | "repeat" | "prestige". Wspólna bramka gracza, AI i UI.
func interdict_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var parties := _parties_block_reason(state, source_id, target_id)
	if parties != "":
		return parties
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	# Świeży Sobór Ludowy chroni przed interdyktem (Plan 06).
	if target.interdict_immunity_until > state.current_turn:
		return "immune"
	if source.last_interdicts.has(target_id) \
			and state.current_turn < int(source.last_interdicts[target_id]) + INTERDICT_REPEAT_TURNS:
		return "repeat"
	if source.prestige < INTERDICT_PRESTIGE_COST:
		return "prestige"
	return ""

func proclaim_interdict(state: Node, source_id: String, target_id: String) -> bool:
	if interdict_block_reason(state, source_id, target_id) != "":
		return false
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	source.add_prestige(-INTERDICT_PRESTIGE_COST)
	source.last_interdicts[target_id] = state.current_turn
	if source_id == state.player_religion_id:
		state.provoked_by_player[target_id] = true	# jak wojna i kaznodzieje
	rel.military_tension = clampf(rel.military_tension + INTERDICT_TENSION_INCREASE, 0.0, 100.0)
	rel.theological_trust = clampf(rel.theological_trust - INTERDICT_TRUST_DECREASE, 0.0, 100.0)
	# Nowa uraza zastępuje poprzednią; daje CB Rewanż przeciw autorowi.
	target.interdict_grievance_from_id = source_id
	target.interdict_grievance_until = state.current_turn + GRIEVANCE_WINDOW_TURNS + 1
	target.condemned_until = state.current_turn + CONDEMNATION_TURNS
	state.record_event("interdict", source_id, target_id)
	for joiner_id: String in condemnation_joiners(state, source_id, target_id):
		if joiner_id == state.player_religion_id:
			state.pending_condemnations.append({"from_id": source_id, "target_id": target_id})
		else:
			join_condemnation(state, joiner_id, source_id, target_id)
	return true

# Sojusz albo wasalstwo w dowolną stronę. Obie religie muszą istnieć.
func has_bond(state: Node, a_id: String, b_id: String) -> bool:
	if state.get_religion(a_id).suzerain_id == b_id or state.get_religion(b_id).suzerain_id == a_id:
		return true
	return get_or_create_relation(state, a_id, b_id).alliance_active

# Religie z powodem, by dołączyć: NPC dołączają od razu, gracz dostaje propozycję.
func condemnation_joiners(state: Node, from_id: String, target_id: String) -> Array[String]:
	var result: Array[String] = []
	for rel: RelationState in state.relations:
		if rel.military_tension < CONDEMNATION_JOIN_TENSION or not target_id in [rel.religion_a_id, rel.religion_b_id]:
			continue
		var other_id := rel.religion_b_id if rel.religion_a_id == target_id else rel.religion_a_id
		if can_join_condemnation(state, other_id, from_id, target_id):
			result.append(other_id)
	return result

# Bez progu napięcia: ten liczy się tylko w chwili rzucenia interdyktu.
func can_join_condemnation(state: Node, religion_id: String, from_id: String, target_id: String) -> bool:
	var religion: Religion = state.get_religion(religion_id)
	var target: Religion = state.get_religion(target_id)
	if religion == null or target == null or religion_id == from_id or religion_id == target_id:
		return false
	if state.is_game_over() or religion.defeated_at_turn != -1 or target.defeated_at_turn != -1:
		return false
	return not has_bond(state, religion_id, target_id)

func join_condemnation(state: Node, religion_id: String, from_id: String, target_id: String) -> bool:
	if not can_join_condemnation(state, religion_id, from_id, target_id):
		return false
	state.get_religion(religion_id).add_prestige(CONDEMNATION_JOIN_PRESTIGE)
	var rel := get_or_create_relation(state, religion_id, target_id)
	rel.military_tension = clampf(rel.military_tension + CONDEMNATION_JOIN_TENSION_INCREASE, 0.0, 100.0)
	state.record_event("condemnation_joined", religion_id, target_id)
	return true

func answer_condemnation(state: Node, offer: Dictionary, accept: bool) -> bool:
	if not state.pending_condemnations.has(offer):
		return false
	state.pending_condemnations.erase(offer)
	return accept and join_condemnation(state, state.player_religion_id, offer["from_id"], offer["target_id"])

func evaluate_coalitions(state: Node) -> void:
	var aggressors: Dictionary = {}	 # agresor_id -> Array[String] (ofiary)
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if not aggressors.has(war.attacker_id):
			aggressors[war.attacker_id] = []
		aggressors[war.attacker_id].append(war.defender_id)
	for aggressor_id: String in aggressors.keys():
		if compute_threat_index(state, aggressor_id) < COALITION_THREAT_THRESHOLD:
			continue
		if _has_active_coalition(state, aggressor_id):
			continue
		var victims: Array = aggressors[aggressor_id]
		var members: Array[String] = []
		for religion: Religion in state.all_religions():
			if religion.id == aggressor_id or religion.id in victims:
				continue
			var rel := get_or_create_relation(state, religion.id, aggressor_id)
			if rel.military_tension >= COALITION_MEMBER_TENSION_THRESHOLD:
				members.append(religion.id)
		if members.size() >= 2:
			var c := Coalition.new()
			c.target_id = aggressor_id
			c.members = members
			state.active_coalitions.append(c)

func compute_affinity(rel_a: Religion, rel_b: Religion) -> float:
	# Plan 21 §4.2: returns baseline trust affinity for a pair.
	if rel_a == null or rel_b == null:
		return AFFINITY_CROSS_FAMILY
	if rel_a.religious_family == "" or rel_b.religious_family == "":
		return AFFINITY_CROSS_FAMILY
	if rel_a.religious_family == rel_b.religious_family:
		return AFFINITY_SAME_FAMILY
	for pair: Array in RELATED_FAMILY_PAIRS:
		if (rel_a.religious_family in pair) and (rel_b.religious_family in pair):
			return AFFINITY_RELATED_FAMILY
	return AFFINITY_CROSS_FAMILY

func compute_economic_affinity(rel_a: Religion, rel_b: Religion, graph: ProvinceGraph) -> float:
	# Plan 22 §4.2: returns baseline economic_cooperation for a pair based on
	# adjacent provinces in the graph.
	if rel_a == null or rel_b == null or graph == null:
		return ECON_AFFINITY_NO_CONTACT
	if rel_a.id == rel_b.id:
		return ECON_AFFINITY_NO_CONTACT  # self-pair defensive (nie zachodzi w state.relations)
	var pairs := _count_adjacent_province_pairs(graph, rel_a.id, rel_b.id)
	if pairs >= ECON_STRONG_BORDER_PAIRS_THRESHOLD:
		return ECON_AFFINITY_STRONG_BORDER
	if pairs >= 1:
		return ECON_AFFINITY_LIMITED_CONTACT
	return ECON_AFFINITY_NO_CONTACT


func _count_adjacent_province_pairs(graph: ProvinceGraph, religion_a_id: String, religion_b_id: String) -> int:
	var count := 0
	for p: Province in graph.provinces_with_owner(religion_a_id):
		for neighbor_id: String in graph.get_neighbors(p.id):
			var n: Province = graph.get_province(neighbor_id)
			if n != null and n.owner == religion_b_id:
				count += 1
	return count

func _has_active_coalition(state: Node, target_id: String) -> bool:
	for c: Coalition in state.active_coalitions:
		if c.target_id == target_id:
			return true
	return false

func dissolve_coalitions(state: Node) -> void:
	var still_active: Array[Coalition] = []
	for c: Coalition in state.active_coalitions:
		c.turns_active += 1
		if compute_threat_index(state, c.target_id) < COALITION_DISSOLUTION_THREAT:
			continue
		if _aggressor_has_offensive_war(state, c.target_id):
			c.turns_without_conflict = 0
		else:
			c.turns_without_conflict += 1
		if c.turns_without_conflict >= COALITION_DISSOLUTION_PEACE_TURNS:
			continue
		still_active.append(c)
	state.active_coalitions = still_active

func auto_join_allies_to_coalitions(state: Node) -> void:
	for c: Coalition in state.active_coalitions:
		# Snapshot zapobiega kaskadzie: tylko członkowie z momentu wywołania mogą wciągać nowych sojuszników (1 poziom per plan).
		var snapshot: Array[String] = []
		for m: String in c.members:
			snapshot.append(m)
		for member_id: String in snapshot:
			for rel: RelationState in state.relations:
				if not rel.alliance_active:
					continue
				var ally_id := ""
				if rel.religion_a_id == member_id:
					ally_id = rel.religion_b_id
				elif rel.religion_b_id == member_id:
					ally_id = rel.religion_a_id
				if ally_id == "" or ally_id == c.target_id or ally_id in c.members:
					continue
				c.members.append(ally_id)

func auto_join_vassals_to_coalitions(state: Node) -> void:
	# Plan 07 sek.2: klient z `suzerain_id` automatycznie dołącza do koalicji, w której jest jego patron.
	# Snapshot zapobiega kaskadzie: tylko obecni członkowie z momentu wywołania mogą wciągać wasali
	# (1 poziom propagacji per tura).
	for c: Coalition in state.active_coalitions:
		var snapshot: Array[String] = []
		for m: String in c.members:
			snapshot.append(m)
		for member_id: String in snapshot:
			if member_id == c.target_id:
				continue
			for client: Religion in state.all_religions():
				if client.suzerain_id != member_id:
					continue
				if state.get_religion(client.suzerain_id) == null:
					continue  # patron usunięty z gry — klient osierocony nie podąża
				if client.suzerain_id == c.target_id:
					continue  # vetto: klient nie atakuje swojego patrona
				if client.id == c.target_id:
					continue  # klient nie jest członkiem swojej własnej koalicji
				if client.id in c.members:
					continue  # idempotentność — brak duplikatów
				c.members.append(client.id)

func _aggressor_has_offensive_war(state: Node, aggressor_id: String) -> bool:
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		if war.attacker_id == aggressor_id:
			return true
	return false

func peace_council(state: Node, religion_id: String) -> bool:
	var religion: Religion = state.get_religion(religion_id)
	if religion == null:
		return false
	if religion.prestige < PEACE_COUNCIL_PRESTIGE_COST:
		return false
	religion.add_prestige(-PEACE_COUNCIL_PRESTIGE_COST)
	religion.war_weariness = clampf(religion.war_weariness - PEACE_COUNCIL_WEARINESS_DROP, 0.0, 100.0)
	return true

# Ile zwołujący przesunie się na osi ku drugiej stronie, ze znakiem; ta przesunie się o tyle samo naprzeciw.
# Połowa różnicy, najwyżej COUNCIL_MAX_AXIS_DELTA; 0 = różnica za mała.
func council_shift(state: Node, source_id: String, target_id: String, axis: String) -> float:
	var half_gap: float = (state.get_religion(target_id).get_axis(axis) - state.get_religion(source_id).get_axis(axis)) / 2.0
	if absf(half_gap) < COUNCIL_MIN_AXIS_DELTA:
		return 0.0
	return signf(half_gap) * minf(absf(half_gap), COUNCIL_MAX_AXIS_DELTA)

# Sama oś, bez reszty warunków: "" | "invalid" | "axis_gap" | "npc_axis" (frakcje NPC są przeciw).
func council_axis_block_reason(state: Node, source_id: String, target_id: String, axis: String) -> String:
	var target: Religion = state.get_religion(target_id)
	if not target.axes.has(axis):
		return "invalid"
	var shift := council_shift(state, source_id, target_id, axis)
	if is_zero_approx(shift):
		return "axis_gap"
	if not WarManager.new().player_decides(target_id, state) and AIManager.net_support(target, axis, -shift) < 0.0:
		return "npc_axis"
	return ""

# "" = można zwołać (NPC się zgodzi albo gracz dostanie propozycję); inaczej powód z _parties_block_reason
# | "at_war" | "syncretism" | "trust" | "repeat" | "tension" | "npc_tension" | powód z council_axis_block_reason | "prestige".
# axis == "": czy da się zwołać sobór na którejkolwiek osi.
func council_block_reason(state: Node, source_id: String, target_id: String, axis: String = "") -> String:
	var parties := _parties_block_reason(state, source_id, target_id)
	if parties != "":
		return parties
	var source: Religion = state.get_religion(source_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	var wm := WarManager.new()
	if wm.find_war(source_id, target_id, state) != null:
		return "at_war"
	if source.get_axis("C") < COUNCIL_SYNKRETYZM_THRESHOLD:
		return "syncretism"
	if rel.theological_trust <= COUNCIL_TRUST_THRESHOLD:
		return "trust"
	if rel.council_turn != -1 and state.current_turn < rel.council_turn + COUNCIL_REPEAT_TURNS:
		return "repeat"
	if wm.player_decides(target_id, state):
		if rel.military_tension > BLOCK_TENSION_FOR_DIALOGUE:
			return "tension"
	elif rel.military_tension >= CONSENT_TENSION_LIMIT:
		return "npc_tension"
	var axis_reason := _any_axis_block_reason(state, source_id, target_id) if axis == "" \
			else council_axis_block_reason(state, source_id, target_id, axis)
	if axis_reason != "":
		return axis_reason
	return "prestige" if source.prestige < action_cost(state, COUNCIL_PRESTIGE_COST, source_id, target_id) else ""

func _any_axis_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var result := "axis_gap"
	for axis: String in state.get_religion(source_id).axes:
		var reason := council_axis_block_reason(state, source_id, target_id, axis)
		if reason == "":
			return ""
		if reason == "npc_axis":
			result = reason
	return result

func ecumenical_council(state: Node, source_id: String, target_id: String, axis: String) -> bool:
	if axis == "" or council_block_reason(state, source_id, target_id, axis) != "":
		return false
	var source: Religion = state.get_religion(source_id)
	var target: Religion = state.get_religion(target_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	var trust_gain := COUNCIL_TRUST_GAIN * _axis_trust_gain_modifier(source)	# przed przesunięciem osi
	var shift := council_shift(state, source_id, target_id, axis)
	source.add_prestige(-action_cost(state, COUNCIL_PRESTIGE_COST, source_id, target_id))
	source.shift_axis(axis, shift)
	target.shift_axis(axis, -shift)
	for religion: Religion in [source, target]:
		religion.add_prestige(COUNCIL_PRESTIGE_GAIN)
	rel.theological_trust = clampf(rel.theological_trust + trust_gain, 0.0, 100.0)
	rel.military_tension = clampf(rel.military_tension - COUNCIL_TENSION_DROP, 0.0, 100.0)
	rel.council_turn = state.current_turn
	state.record_event("council_held", source_id, target_id)
	return true

# Wymiany, które zaczęła ta religia. Każda to dwie misje, po jednej w każdą stronę; cudzych nie liczymy.
func missionary_exchanges(state: Node, religion_id: String) -> int:
	return state.missionary_missions.filter(func(m: MissionaryMission) -> bool:
		return m.initiator_id == religion_id and m.source_id == religion_id).size()

# "" = można wysłać; inaczej powód z _parties_block_reason | "pair_active" | "limit"
# | "exclusivity" | "tension" | "trust" | "prestige". Druga strona nie wyraża zgody.
func missionaries_block_reason(state: Node, source_id: String, target_id: String) -> String:
	var parties := _parties_block_reason(state, source_id, target_id)
	if parties != "":
		return parties
	for mission: MissionaryMission in state.missionary_missions:
		if mission.source_id == source_id and mission.target_id == target_id:
			return "pair_active"
	if missionary_exchanges(state, source_id) >= MISSIONARIES_MAX_EXCHANGES:
		return "limit"
	var source: Religion = state.get_religion(source_id)
	if source.get_axis("C") < MISSIONARIES_EXCLUSIVITY_BLOCK:
		return "exclusivity"
	var rel := get_or_create_relation(state, source_id, target_id)
	if rel.military_tension > BLOCK_TENSION_FOR_DIALOGUE:
		return "tension"
	if rel.theological_trust <= MISSIONARIES_TRUST_THRESHOLD:
		return "trust"
	return "prestige" if source.prestige < action_cost(state, MISSIONARIES_PRESTIGE_COST, source_id, target_id) else ""

func send_missionaries(state: Node, source_id: String, target_id: String) -> bool:
	if missionaries_block_reason(state, source_id, target_id) != "":
		return false
	var source: Religion = state.get_religion(source_id)
	var rel := get_or_create_relation(state, source_id, target_id)
	var gain_modifier := _axis_trust_gain_modifier(source)
	source.add_prestige(-action_cost(state, MISSIONARIES_PRESTIGE_COST, source_id, target_id))
	var m1 := MissionaryMission.new()
	m1.initiator_id = source_id
	m1.source_id = source_id
	m1.target_id = target_id
	m1.turns_remaining = MISSIONARIES_TURNS
	state.missionary_missions.append(m1)
	var m2 := MissionaryMission.new()
	m2.initiator_id = source_id
	m2.source_id = target_id
	m2.target_id = source_id
	m2.turns_remaining = MISSIONARIES_TURNS
	state.missionary_missions.append(m2)
	var gain := MISSIONARIES_TRUST_GAIN * gain_modifier
	rel.theological_trust = clampf(rel.theological_trust + gain, 0.0, 100.0)
	state.record_event("missionaries_sent", source_id, target_id)
	return true

# --- Helpery modyfikatorów osi (Plan 05) ---

func _axis_cost_modifier(religion: Religion) -> float:
	# Hierarchia (oś B) >60 → -20% koszt prestiżu wszystkich akcji
	if religion.get_axis("B") > HIERARCHIA_COST_THRESHOLD:
		return HIERARCHIA_COST_MULTIPLIER
	return 1.0

func _axis_trust_gain_modifier(religion: Religion) -> float:
	# Synkretyzm (oś C) >75 → +35%, >60 → +20% trust gain z akcji teologicznych
	var c := religion.get_axis("C")
	if c > SYNKRETYZM_TRUST_HIGH_THRESHOLD:
		return SYNKRETYZM_TRUST_HIGH_MULTIPLIER
	if c > SYNKRETYZM_TRUST_LOW_THRESHOLD:
		return SYNKRETYZM_TRUST_LOW_MULTIPLIER
	return 1.0

# --- Akcje wasalstwa (Plan 06) ---

# Zagrożenie przez kogoś innego niż except_id: trwająca wojna albo wysokie napięcie.
# Religia, która przegrała, nikomu już nie zagraża.
func is_threatened(state: Node, religion_id: String, except_id: String = "") -> bool:
	var wm := WarManager.new()
	for other: Religion in state.all_religions():
		if other.id in [religion_id, except_id] or other.defeated_at_turn != -1:
			continue
		var rel := find_relation(state, religion_id, other.id)
		if wm.find_war(religion_id, other.id, state) != null \
				or (rel != null and rel.military_tension >= VASSAL_THREAT_TENSION):
			return true
	return false

# "" = można zawrzeć; inaczej "invalid" | "game_over" | "target_defeated" (któraś ze stron) | "has_patron" | "loop"
# | "patron_is_vassal" | "at_war" | "parted" | "dogmatism" | "trust", a gdy odmawia NPC: "npc_advantage" | "npc_threat" (klient) | "npc_tension" (patron).
# Kto proponuje, nie ma znaczenia. Gracz o swoją stronę dba sam, więc odmowa dotyczy tylko NPC.
func suzerainty_block_reason(state: Node, client_id: String, patron_id: String) -> String:
	var client: Religion = state.get_religion(client_id)
	var patron: Religion = state.get_religion(patron_id)
	if client == null or patron == null or client_id == patron_id:
		return "invalid"
	if state.is_game_over():
		return "game_over"
	if client.defeated_at_turn != -1 or patron.defeated_at_turn != -1:
		return "target_defeated"
	if client.suzerain_id != "":
		return "has_patron"
	if _is_under(state, patron, client_id):
		return "loop"
	if patron.suzerain_id != "":
		return "patron_is_vassal"
	var wm := WarManager.new()
	if wm.find_war(client_id, patron_id, state) != null:
		return "at_war"
	var rel := get_or_create_relation(state, client_id, patron_id)
	if rel.vassalage_ended_turn != -1 and state.current_turn < rel.vassalage_ended_turn + VASSALAGE_REPEAT_TURNS:
		return "parted"
	if client.get_axis("A") >= SUZERAINTY_DOGMATYZM_BLOCK:
		return "dogmatism"
	if rel.theological_trust <= SUZERAINTY_TRUST_THRESHOLD:
		return "trust"
	if not wm.player_decides(client_id, state):
		var graph: ProvinceGraph = state.province_graph
		if graph.provinces_with_owner(patron_id).size() < VASSAL_PROVINCE_RATIO * graph.provinces_with_owner(client_id).size():
			return "npc_advantage"
		if not is_threatened(state, client_id, patron_id):
			return "npc_threat"
	if not wm.player_decides(patron_id, state) and rel.military_tension >= CONSENT_TENSION_LIMIT:
		return "npc_tension"
	return ""

# Czy religia podlega other_id, także przez innych patronów. Licznik chroni przed pętlą w uszkodzonym stanie.
func _is_under(state: Node, religion: Religion, other_id: String) -> bool:
	for i in state.all_religions().size():
		if religion == null or religion.suzerain_id == "":
			return false
		if religion.suzerain_id == other_id:
			return true
		religion = state.get_religion(religion.suzerain_id)
	return false

# Kolejność: (client, patron). Asymetryczne z vassal_council.
func recognize_suzerainty(state: Node, client_id: String, patron_id: String) -> bool:
	if suzerainty_block_reason(state, client_id, patron_id) != "":
		return false
	var client: Religion = state.get_religion(client_id)
	var patron: Religion = state.get_religion(patron_id)
	var rel := get_or_create_relation(state, client_id, patron_id)
	client.suzerain_id = patron_id
	patron.add_prestige(SUZERAINTY_PATRON_PRESTIGE_GAIN)
	rel.economic_cooperation = clampf(rel.economic_cooperation + SUZERAINTY_ECON_GAIN, 0.0, 100.0)
	state.record_event("vassalage_accepted", client_id, patron_id)
	return true

# Wasal zrywa sam: płaci prestiżem i napięciem. Bez karencji: wasalstwo od razu przestaje blokować wojnę; inne bramki działają dalej (spec 23).
func renounce_suzerainty(state: Node, client_id: String) -> bool:
	var client: Religion = state.get_religion(client_id)
	if client == null or client.suzerain_id == "" or state.is_game_over() or client.defeated_at_turn != -1:
		return false
	var patron_id := client.suzerain_id
	var rel := end_vassalage(state, client)
	client.add_prestige(-RENOUNCE_PRESTIGE_LOSS)
	rel.military_tension = clampf(rel.military_tension + RENOUNCE_TENSION_INCREASE, 0.0, 100.0)
	state.record_event("vassalage_renounced", client_id, patron_id)
	return true

func release_vassal(state: Node, patron_id: String, client_id: String) -> bool:
	var patron: Religion = state.get_religion(patron_id)
	var client: Religion = state.get_religion(client_id)
	if patron == null or client == null or client.suzerain_id != patron_id:
		return false
	if state.is_game_over() or patron.defeated_at_turn != -1:
		return false
	var rel := end_vassalage(state, client)
	rel.military_tension = clampf(rel.military_tension - RELEASE_TENSION_DROP, 0.0, 100.0)
	state.record_event("vassal_released", patron_id, client_id)
	return true

# Wspólne dla wypowiedzenia, zwolnienia i buntu: zaczyna przerwę pary i zeruje licznik porażki, bo klient może od razu
# przejść pod innego patrona. Zwraca relację z dawnym patronem.
func end_vassalage(state: Node, client: Religion) -> RelationState:
	var rel := get_or_create_relation(state, client.id, client.suzerain_id)
	client.suzerain_id = ""
	rel.vassalage_ended_turn = state.current_turn
	if state.defeat_progress.has(client.id):
		state.defeat_progress[client.id]["vassalage_turns"] = 0
	return rel

# "" = można zwołać; inaczej powód z _parties_block_reason | "not_vassal" | "hierarchy" | "cooldown" | "prestige".
func vassal_council_block_reason(state: Node, patron_id: String, client_id: String) -> String:
	var parties := _parties_block_reason(state, patron_id, client_id)
	if parties != "":
		return parties
	if state.get_religion(client_id).suzerain_id != patron_id:
		return "not_vassal"
	var patron: Religion = state.get_religion(patron_id)
	if patron.get_axis("B") <= VASSAL_COUNCIL_HIERARCHIA_THRESHOLD:
		return "hierarchy"
	if state.current_turn <= get_or_create_relation(state, patron_id, client_id).vassal_council_cooldown_until:
		return "cooldown"
	return "prestige" if patron.prestige < VASSAL_COUNCIL_PRESTIGE_COST else ""

# Patron inicjuje — kolejność: (patron, client). Asymetryczne z recognize_suzerainty.
func vassal_council(state: Node, patron_id: String, client_id: String, axis: String, delta: float) -> bool:
	# Spec 07 sek.2: bez kierunku ustępstwa akcja nic nie robi
	if is_zero_approx(delta) or vassal_council_block_reason(state, patron_id, client_id) != "":
		return false
	var patron: Religion = state.get_religion(patron_id)
	var client: Religion = state.get_religion(client_id)
	var rel := get_or_create_relation(state, patron_id, client_id)
	# Delta clampowana z zachowaniem znaku
	var sign_val := signf(delta)
	var clamped_abs := clampf(absf(delta), VASSAL_COUNCIL_MIN_AXIS_DELTA, VASSAL_COUNCIL_MAX_AXIS_DELTA)
	var final_delta := clamped_abs * sign_val
	patron.add_prestige(-VASSAL_COUNCIL_PRESTIGE_COST)
	client.shift_axis(axis, final_delta)
	var dom := client.dominant_faction()
	if dom != null:
		dom.add_tension(VASSAL_COUNCIL_CLIENT_TENSION_BUMP)
	rel.vassal_council_cooldown_until = state.current_turn + VASSAL_COUNCIL_COOLDOWN_TURNS
	return true

func people_council(state: Node, source_id: String) -> bool:
	var source: Religion = state.get_religion(source_id)
	if source == null:
		return false
	# Spec 07 sek.2: B<30 (Równouprawnienie >70); próg ostry
	if source.get_axis("B") >= PEOPLE_COUNCIL_ROWNOUPRAWNIENIE_THRESHOLD:
		return false
	if source.prestige < PEOPLE_COUNCIL_PRESTIGE_COST:
		return false
	source.add_prestige(-PEOPLE_COUNCIL_PRESTIGE_COST)
	source.interdict_immunity_until = state.current_turn + PEOPLE_COUNCIL_IMMUNITY_TURNS
	return true
