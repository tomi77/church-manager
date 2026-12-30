class_name LandManager
extends RefCounted

# Własne ziemie (spec 23, etap 9d-1): wzrost wiernych w pokoju, straty w bitwach, świątynie, zaufanie za wspólną wojnę.

const GROWTH_RATE := 0.01			# przyrost wiernych prowincji na turę…
const GROWTH_MIN := 2				# …nie mniej niż tylu
const CAP_FACTOR := 1.5				# limit wzrostu względem wiernych ze startu gry
const SIDE_LOSS_RATE := 0.10		# tyle wiernych traci strona po przegranej bitwie…
const WINNER_LOSS_FACTOR := 0.5		# …a po wygranej ta część tego; pomagający jeszcze razy swój udział w sile
const COMRADE_TRUST_PER_TURN := 2.0	# za wspólnego wroga, najwyżej do progu sojuszu

# --- Świątynie ---
const TEMPLE_COST := 60				# prestiż za pierwszą…
const TEMPLE_COST_STEP := 20		# …i tyle więcej za każdą stojącą
const TEMPLE_BUILD_TURNS := 5		# budowa z tury N stoi od tury N + tyle
const TEMPLE_GROWTH_RATE := 0.02	# zamiast GROWTH_RATE
const TEMPLE_CAP_FACTOR := 2.0		# zamiast CAP_FACTOR
const TEMPLE_PRESTIGE_PER_TURN := 1
const NPC_TEMPLE_CHANCE := 0.2		# na turę, gdy NPC może budować
const NPC_TEMPLE_RESERVE := 60		# tyle prestiżu NPC zostawia po zapłacie (Zachód: próg swojego zwycięstwa)

func population_cap(province: Province) -> int:
	return int(province.base_population * (TEMPLE_CAP_FACTOR if province.temple else CAP_FACTOR))

func _growth_rate(province: Province) -> float:
	return TEMPLE_GROWTH_RATE if province.temple else GROWTH_RATE

# "" = rośnie; inaczej "war" (właściciel jest stroną wojny) | "support" (pomaga w wojnie)
# | "disaster" (głód albo zaraza) | "full" (limit).
func growth_block_reason(state: Node, province: Province) -> String:
	if state.active_wars.any(func(war: War) -> bool: return war.state != "ENDED" and war.has_side(province.owner)):
		return "war"
	if SupportManager.new().is_supporting(state, province.owner):
		return "support"
	if DisasterManager.LOSS_RATES.has(province.disaster) or province.growth_blocked_turn == state.current_turn:
		return "disaster"
	return "full" if province.population >= population_cap(province) else ""

# Ilu wiernych przybędzie w najbliższym wzroście; 0, gdy prowincja nie rośnie. Bez odpływu: ten liczy forecast_change.
func growth_per_turn(state: Node, province: Province) -> int:
	return _growth_from(state, province, province.population)

func _growth_from(state: Node, province: Province, population: int) -> int:
	if growth_block_reason(state, province) in ["war", "support", "disaster"]:
		return 0
	var step := maxi(GROWTH_MIN, roundi(population * _growth_rate(province))) \
			* PrayerManager.new().growth_factor(state, state.get_religion(province.owner))
	return clampi(population_cap(province) - population, 0, step)

# Odpływ wiernych po kroku napięć (frakcja co najmniej w fazie 2). Wspólny dla rozliczenia i prognozy.
func population_after_exodus(population: int, tensions: Array) -> int:
	if tensions.any(func(tension: float) -> bool: return SchismManager.phase_for(tension) >= 2):
		return maxi(0, population - TurnManager.BELIEVER_EXODUS_PER_TURN)
	return population

# O ilu zmieni się liczba wiernych w najbliższym rozliczeniu: odpływ, kataklizm, potem wzrost. Bez bitew, nawróceń i nowych kataklizmów.
func forecast_change(state: Node, province: Province) -> int:
	var religion: Religion = state.get_religion(province.owner)
	var population := province.population
	if religion != null:
		population = population_after_exodus(population, TurnManager.forecast_tensions(state, religion))
	population -= DisasterManager.new().turn_loss(province, population)
	return population + _growth_from(state, province, population) - province.population

func total_population(state: Node, religion_id: String) -> int:
	var total := 0
	for province: Province in state.province_graph.provinces_with_owner(religion_id):
		total += province.population
	return total

# Raz na turę, po odpływie wiernych.
func grow(state: Node) -> void:
	for province: Province in state.province_graph.all_provinces():
		province.population += growth_per_turn(state, province)

# Stojące świątynie religii.
func temple_count(state: Node, religion_id: String) -> int:
	return state.province_graph.provinces_with_owner(religion_id).filter(
		func(p: Province) -> bool: return p.temple).size()

func temple_cost(state: Node, religion_id: String) -> int:
	return TEMPLE_COST + TEMPLE_COST_STEP * temple_count(state, religion_id)

# "" = można budować; inaczej "game_over" | "invalid" | "not_owned" | "built" | "busy" | "prestige".
# Wspólna bramka gracza, NPC i UI. Wojny nie sprawdza: w czasie wojny nie budują tylko NPC.
func temple_block_reason(state: Node, religion: Religion, province_id: String) -> String:
	if state.is_game_over() or (religion != null and religion.defeated_at_turn != -1):
		return "game_over"
	var province: Province = state.province_graph.get_province(province_id)
	if religion == null or province == null:
		return "invalid"
	if province.owner != religion.id:
		return "not_owned"
	if province.temple:
		return "built"
	if state.province_graph.provinces_with_owner(religion.id).any(
			func(p: Province) -> bool: return p.temple_done_turn > 0):
		return "busy"
	return "prestige" if religion.prestige < temple_cost(state, religion.id) else ""

func build_temple(state: Node, religion: Religion, province_id: String) -> bool:
	if temple_block_reason(state, religion, province_id) != "":
		return false
	var cost := temple_cost(state, religion.id)
	var province: Province = state.province_graph.get_province(province_id)
	religion.add_prestige(-cost)
	province.temple_cost = cost
	province.temple_done_turn = state.current_turn + TEMPLE_BUILD_TURNS
	return true

# Ile razy trzeba zakończyć turę, zanim świątynia stanie; 0, gdy nic się tu nie buduje.
func temple_turns_left(state: Node, province: Province) -> int:
	return maxi(0, province.temple_done_turn - state.current_turn) if province.temple_done_turn > 0 else 0

# Raz na turę, przed advance_turn i po wzroście: prestiż ze stojących świątyń, potem ukończone budowy.
# Nowa świątynia działa więc od następnego rozliczenia.
func advance_temples(state: Node) -> void:
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn == -1:
			religion.add_prestige(TEMPLE_PRESTIGE_PER_TURN * temple_count(state, religion.id))
	for province: Province in state.province_graph.all_provinces():
		if province.temple_done_turn > 0 and state.current_turn + 1 >= province.temple_done_turn:
			province.temple = true
			province.temple_done_turn = 0
			state.record_event("temple_built", province.owner, "", province.id)

# Po Province.change_owner, które zabrało świątynię albo budowę, i po zburzeniu przez kataklizm (cause).
func record_temple_lost(state: Node, old_owner: String, province_id: String, cause: String = "") -> void:
	state.record_event("temple_lost", old_owner, "", province_id, 0, cause)

# Prestiż do hegemonii: koszt stojących i budowanych świątyń liczy się tak, jakby nie został wydany.
func renown(state: Node, religion: Religion) -> int:
	var total := religion.prestige
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		total += province.temple_cost
	return total

# Wierni ginący w jednej bitwie (spec 23). Wołać przed zmianą stanu bitwy: kto pomagał i z jakim udziałem,
# zależy od właściciela prowincji i okupacji.
func apply_battle_losses(war: War, target: Province, winner_id: String, state: Node) -> void:
	var sm := SupportManager.new()
	var losses: Array[Dictionary] = []
	for side_id: String in [war.attacker_id, war.defender_id]:
		var enemy_id := war.other_side(side_id)
		var rate := SIDE_LOSS_RATE * (WINNER_LOSS_FACTOR if side_id == winner_id else 1.0)
		losses.append({"kind": "battle_losses", "from_id": side_id, "to_id": enemy_id, "third_id": "",
			"province": _battlefield(side_id, target, state), "rate": rate})
		for helper_id: String in sm.helpers(war, side_id, target):
			losses.append({"kind": "support_losses", "from_id": helper_id, "to_id": side_id, "third_id": enemy_id,
				"province": _most_populous(state.province_graph.provinces_with_owner(helper_id)),
				"rate": rate * sm.share(war, helper_id, state)})
	for loss: Dictionary in losses:
		var province: Province = loss["province"]
		if province == null:
			continue
		var dead := mini(province.population, roundi(province.population * loss["rate"]))
		if dead <= 0:
			continue
		province.population -= dead
		state.record_event(loss["kind"], loss["from_id"], loss["to_id"], province.id, dead, loss["third_id"])

# Gdzie giną wierni strony: właściciel w atakowanej prowincji, druga strona w najludniejszej własnej obok,
# a bez sąsiedniej w najludniejszej w ogóle.
func _battlefield(side_id: String, target: Province, state: Node) -> Province:
	if target.owner == side_id:
		return target
	var own: Array = state.province_graph.provinces_with_owner(side_id)
	var neighbors: Array = state.province_graph.get_neighbors(target.id)
	var adjacent := _most_populous(own.filter(func(p: Province) -> bool: return p.id in neighbors))
	return adjacent if adjacent != null else _most_populous(own)

func _most_populous(provinces: Array) -> Province:
	var best: Province = null
	for province: Province in provinces:
		if best == null or province.population > best.population:
			best = province
	return best

# Religie walczące ze wspólnym wrogiem, jako strona albo pomagający, zyskują do siebie zaufanie: raz na parę,
# bez względu na liczbę wrogów. Nie dotyczy par, które same stoją po przeciwnych stronach którejś wojny.
func build_comrade_trust(state: Node) -> void:
	var sm := SupportManager.new()
	var camps: Array[Array] = []	# dla każdej wojny: dwa obozy (strona i jej pomagający)
	var allies := {}	# wróg → zbiór religii, które z nim walczą
	for war: War in state.active_wars:
		if war.state == "ENDED":
			continue
		var sides: Array = []
		for side_id: String in [war.attacker_id, war.defender_id]:
			var camp: Array[String] = [side_id]
			camp.append_array(sm.supporters(war, side_id))
			sides.append(camp)
			var enemy_id := war.other_side(side_id)
			if not allies.has(enemy_id):
				allies[enemy_id] = {}
			for id: String in camp:
				allies[enemy_id][id] = true
		camps.append(sides)
	var done := {}
	var dm := DiplomacyManager.new()
	for enemy_id: String in allies:
		var ids: Array = allies[enemy_id].keys()
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var rel := dm.get_or_create_relation(state, ids[i], ids[j])
				if done.has(rel) or _face_each_other(camps, ids[i], ids[j]):
					continue
				done[rel] = true
				if rel.theological_trust < DiplomacyManager.ALLIANCE_TRUST_THRESHOLD:
					rel.theological_trust = minf(DiplomacyManager.ALLIANCE_TRUST_THRESHOLD,
							rel.theological_trust + COMRADE_TRUST_PER_TURN)

func _face_each_other(camps: Array[Array], a_id: String, b_id: String) -> bool:
	return camps.any(func(sides: Array) -> bool:
		return (a_id in sides[0] and b_id in sides[1]) or (a_id in sides[1] and b_id in sides[0]))
