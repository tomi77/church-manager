class_name SchismManager
extends RefCounted

const PHASE1_THRESHOLD := 40.0
const PHASE2_THRESHOLD := 65.0
const PHASE3_THRESHOLD := 85.0
const SCHISM_MIN_INFLUENCE := 0.30

const TENSION_REDUCE_STLUM := 15.0
const INFLUENCE_REDUCE_STLUM := 0.10
const TENSION_REDUCE_DIALOGUJ := 8.0
const AXIS_CONCESSION_DIALOGUJ := 3.0
const TENSION_REDUCE_KONCESJA := 20.0
const KONCESJA_PRESTIGE_COST := 15
const SUPPRESS_PRESTIGE_COST := 10

const SCHISM_AXIS_OFFSET := 15.0
const SCHISM_INITIAL_PRESTIGE := 50
const SCHISM_TURNS_IN_PHASE3 := 2
const NPC_RESPONSE_TENSION := 65.0

func get_phase(faction: Faction) -> int:
	return phase_for(faction.tension)

static func phase_for(tension: float) -> int:
	if tension >= PHASE3_THRESHOLD:
		return 3
	if tension >= PHASE2_THRESHOLD:
		return 2
	if tension >= PHASE1_THRESHOLD:
		return 1
	return 0

# Prognoza dla UI: frakcja, która oderwie się po najbliższym End Turn (lub null).
# Uwzględnia krok napięcia z tury; NPC-koncesja nie dotyczy gracza.
func faction_about_to_split(state: Node, religion: Religion) -> Faction:
	if state.is_game_over():
		return null
	# Najwyżej jeden rozłam na turę: pierwsza uprawniona w kolejności tablicy.
	for faction: Faction in religion.factions:
		if _can_split(state, religion, faction, TurnManager.next_tension(religion, faction)):
			return faction
	return null

func will_split_next_turn(state: Node, religion: Religion, faction: Faction) -> bool:
	return faction_about_to_split(state, religion) == faction

# tension = napięcie w chwili rozliczenia; licznik w stanie sprzed tego rozliczenia.
func _can_split(state: Node, religion: Religion, faction: Faction, tension: float) -> bool:
	return religion.defeated_at_turn == -1 \
			and tension >= PHASE3_THRESHOLD \
			and faction.turns_in_phase3 >= SCHISM_TURNS_IN_PHASE3 - 1 \
			and faction.influence >= SCHISM_MIN_INFLUENCE \
			and religion.factions.size() >= 2 \
			and state.province_graph.provinces_with_owner(religion.id).size() >= 2

# Pierwsza tura w fazie 3 to ostrzeżenie, kolejna — rozłam.
func process_schisms(state: Node) -> void:
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		var split := false
		for faction: Faction in religion.factions.duplicate():
			if get_phase(faction) < 3:
				faction.turns_in_phase3 = 0
				continue
			# Przed zwiększeniem licznika: warunek opisuje stan sprzed tej tury.
			var eligible := _can_split(state, religion, faction, faction.tension)
			faction.turns_in_phase3 += 1
			if split or not eligible:
				continue
			# Najwyżej jedna schizma na religię na turę: skalowanie wpływów
			# mogłoby inaczej wypchnąć kolejną frakcję ponad próg.
			split = trigger_schism(faction, religion, state) != null

# Jedna reakcja na religię na turę, i tylko na frakcję co najmniej w fazie 1.
func can_respond(state: Node, religion: Religion, faction: Faction) -> bool:
	return get_phase(faction) >= 1 and religion.last_faction_response_turn != state.current_turn

# action: "suppress" | "dialog" | "concession"
func respond(state: Node, religion: Religion, faction: Faction, action: String) -> bool:
	if not can_respond(state, religion, faction):
		return false
	match action:
		"suppress":
			if not respond_stlumienie(faction, religion):
				return false
		"dialog":
			respond_dialoguj(faction, religion)
		"concession":
			if not respond_koncesja(faction, religion):
				return false
		_:
			return false
	religion.last_faction_response_turn = state.current_turn
	return true

func respond_stlumienie(faction: Faction, religion: Religion) -> bool:
	if religion.prestige < SUPPRESS_PRESTIGE_COST:
		return false
	religion.add_prestige(-SUPPRESS_PRESTIGE_COST)
	faction.tension = maxf(0.0, faction.tension - TENSION_REDUCE_STLUM)
	faction.influence = maxf(0.0, faction.influence - INFLUENCE_REDUCE_STLUM)
	return true

func respond_dialoguj(faction: Faction, religion: Religion) -> void:
	faction.tension = maxf(0.0, faction.tension - TENSION_REDUCE_DIALOGUJ)
	for pref: Dictionary in faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		var direction: int = pref.get("direction", 1)
		if axis != "" and religion.axes.has(axis):
			religion.shift_axis(axis, AXIS_CONCESSION_DIALOGUJ * direction)
			break  # Reaguj tylko na pierwszą preferencję z ważną osią

func respond_koncesja(faction: Faction, religion: Religion) -> bool:
	if religion.prestige < KONCESJA_PRESTIGE_COST:
		return false
	religion.add_prestige(-KONCESJA_PRESTIGE_COST)
	faction.tension = maxf(0.0, faction.tension - TENSION_REDUCE_KONCESJA)
	return true

func trigger_schism(faction: Faction, religion: Religion, state: Node) -> Religion:
	if faction.influence < SCHISM_MIN_INFLUENCE:
		return null
	var new_rel := Religion.new()
	new_rel.id = religion.id + "_" + faction.id + "_schizma"
	new_rel.parent_religion_id = religion.id
	new_rel.display_name = "%s (%s)" % [faction.display_name, ActionNames.word(religion.id, "schism")]
	new_rel.prestige = SCHISM_INITIAL_PRESTIGE
	new_rel.birth_turn = state.current_turn	# spec 12 §6: schism grace 10 tur od narodzin
	new_rel.color = religion.color
	new_rel.accent_color = religion.accent_color
	for axis: String in religion.axes.keys():
		new_rel.axes[axis] = religion.get_axis(axis)
	for pref: Dictionary in faction.axis_preferences:
		var axis: String = pref.get("axis", "")
		var direction: int = pref.get("direction", 1)
		if axis != "" and new_rel.axes.has(axis):
			new_rel.axes[axis] = clampf(new_rel.get_axis(axis) + SCHISM_AXIS_OFFSET * direction, 0.0, 100.0)
	new_rel.factions.append(faction)
	faction.tension = 0.0  # Nowa religia startuje ze zresetowaną tensją frakcji
	religion.factions.erase(faction)
	state.add_religion(new_rel)
	new_rel.icon = religion.icon
	new_rel.religious_family = religion.religious_family
	new_rel.baseline_axes = new_rel.axes.duplicate()
	faction.turns_in_phase3 = 0
	# Prowincje dzielone według wpływu frakcji sprzed przeskalowania.
	_transfer_provinces(religion, new_rel, faction.influence, state)
	state.record_event("schism", religion.id, new_rel.id)
	faction.influence = 1.0
	var total := 0.0
	for f: Faction in religion.factions:
		total += f.influence
	if total > 0.0:
		for f: Faction in religion.factions:
			f.influence /= total
	return new_rel

# Święte miejsca przechodzą na końcu; rodzicowi zostaje co najmniej jedna prowincja.
func _transfer_provinces(parent: Religion, child: Religion, influence: float, state: Node) -> void:
	var owned: Array = state.province_graph.provinces_with_owner(parent.id)
	if owned.size() < 2:
		return
	owned.sort_custom(func(a: Province, b: Province) -> bool:
		if a.is_holy_site != b.is_holy_site:
			return b.is_holy_site
		return a.id < b.id)
	var count: int = maxi(1, int(floor(owned.size() * influence)))
	for i in mini(count, owned.size() - 1):
		if owned[i].change_owner(child.id):
			LandManager.new().record_temple_lost(state, parent.id, owned[i].id)
	child.ever_owned_province = true
