class_name AidManager
extends RefCounted

# Pomoc przy cudzym kataklizmie (spec 23, etap 9f): ludzie naprawdę przechodzą z prowincji do prowincji i zostają,
# a z nimi rośnie presja ich religii. Bez kosztu w prestiżu; te same reguły dla gracza i NPC.
const PEOPLE := 50
const MAX_PRESSURE := 15.0
const TRUST := 8.0
const TENSION_DROP := 10.0
const PRESSURE_TAG := "pressure"	# third_id zdarzenia "aid_sent", gdy presja pomagającego wzrosła
const NPC_MIN_TRUST := 20.0		# NPC pomaga dopiero powyżej takiego zaufania
const NPC_CHANCE := 0.25		# na turę i prowincję, której może pomóc

# "" = można wysłać; inaczej "invalid" | "game_over" | "no_disaster" | "own" | "sent" (raz na kataklizm)
# | "war" (z właścicielem) | "people" (żadna własna prowincja nie ma z czego oddać).
func block_reason(state: Node, helper: Religion, province_id: String) -> String:
	var target: Province = state.province_graph.get_province(province_id)
	if helper == null or target == null:
		return "invalid"
	if state.is_game_over() or helper.defeated_at_turn != -1:
		return "game_over"
	if target.disaster == "":
		return "no_disaster"
	if target.owner == helper.id:
		return "own"
	if target.aided_by.has(helper.id):
		return "sent"
	if WarManager.new().find_war(helper.id, target.owner, state) != null:
		return "war"
	return "people" if source(state, helper.id, province_id) == null else ""

# Skąd pójdą ludzie: najbliższa (liczbą granic) własna prowincja, którą na to stać i której nie okupuje wróg,
# z równie bliskich najludniejsza. Bez drogi lądem dowolna. null = żadna.
func source(state: Node, helper_id: String, target_id: String) -> Province:
	var occupied: Array[String] = []
	for war: War in state.active_wars:
		if war.state != "ENDED" and war.has_side(helper_id):
			occupied.append_array(WarManager.new().occupied_provinces(war, state))
	var able: Array = state.province_graph.provinces_with_owner(helper_id).filter(func(p: Province) -> bool:
		return _can_spare(p) and not p.id in occupied)
	var seen := {target_id: true}
	var ring: Array[String] = [target_id]
	while not ring.is_empty() and not able.is_empty():
		var near := able.filter(func(p: Province) -> bool: return p.id in ring)
		if not near.is_empty():
			return _most_populous(near)
		var next: Array[String] = []
		for id in ring:
			for neighbor: String in state.province_graph.get_neighbors(id):
				if not seen.has(neighbor):
					seen[neighbor] = true
					next.append(neighbor)
		ring = next
	return _most_populous(able)

# Zostaje co najmniej połowa stanu ze startu gry, tak jak po kataklizmie.
func _can_spare(province: Province) -> bool:
	return province.population - PEOPLE >= maxi(1, ceili(province.base_population / 2.0))

# Ilu ludzi z pomocy przybyło w trwającym kataklizmie.
func newcomers(province: Province) -> int:
	return PEOPLE * province.aided_by.size()

func _most_populous(provinces: Array) -> Province:
	var best: Province = null
	for province: Province in provinces:
		if best == null or province.population > best.population:
			best = province
	return best

# Faktyczne zmiany po obcięciu do zakresów: {"pressure", "trust", "tension"} (napięcie jako liczba dodatnia).
# Presja to udział przybyszów wśród mieszkańców; Święty Ogień jej nie dopuszcza.
func effect(state: Node, helper_id: String, target: Province) -> Dictionary:
	var rel := DiplomacyManager.new().get_or_create_relation(state, helper_id, target.owner)
	var share := minf(MAX_PRESSURE, 100.0 * PEOPLE / (target.population + PEOPLE))
	return {
		"pressure": 0.0 if target.is_protected(state.current_turn) \
				else minf(share, 100.0 - target.get_pressure(helper_id)),
		"trust": minf(TRUST, 100.0 - rel.theological_trust),
		"tension": minf(TENSION_DROP, rel.military_tension),
	}

func send(state: Node, helper: Religion, province_id: String) -> bool:
	if block_reason(state, helper, province_id) != "":
		return false
	var target: Province = state.province_graph.get_province(province_id)
	var home := source(state, helper.id, province_id)
	var change := effect(state, helper.id, target)
	home.population -= PEOPLE
	target.population += PEOPLE
	target.aided_by[helper.id] = home.id
	if change["pressure"] > 0.0:
		target.add_pressure(helper.id, change["pressure"])
	var rel := DiplomacyManager.new().get_or_create_relation(state, helper.id, target.owner)
	rel.change_trust(change["trust"], "aid", helper.id, state.current_turn)
	rel.military_tension -= change["tension"]
	state.record_event("aid_sent", helper.id, target.owner, province_id, PEOPLE, PRESSURE_TAG if change["pressure"] > 0.0 else "")
	return true
