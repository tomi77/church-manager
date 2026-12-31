class_name CultureManager
extends RefCounted

# Kultura pogan i święto (spec 23, etap 9e). Pogańska religia nie wysyła kaznodziejów: sąsiadów przyciąga
# jej kultura. Te same reguły dla gracza i NPC; rozliczenie i UI liczą tymi samymi metodami.
const OVER_CAP_RATE := 0.27		# tempo przyrostu powyżej Province.PASSIVE_PRESSURE_CAP
const REFERENCE_PROVINCES := 7	# przy tylu prowincjach siła 1; rozległa kultura jest słabsza
const MAX_SIZE_FACTOR := 3.5
const TEMPLE_BONUS := 0.5
const PLURALISM_BONUS := 0.5	# cecha Pluralizm Plemienny
const FEAST_FACTOR := 3.0
const FEAST_COST := 20
const FEAST_TURNS := 5			# tyle rozliczeń ze świętem
const NPC_FEAST_RESERVE := 60	# tyle prestiżu zostaje NPC po zapłacie
const NPC_FEAST_CHANCE := 0.2	# na turę
const CONVERSION_TAG := "culture"	# third_id zdarzenia "converted", gdy nawróciła kultura
const FEAST_EVENT := "culture_feast"

# Religie pogańskie, także ze schizmy.
func has_culture(religion: Religion) -> bool:
	return religion != null and religion.religious_family == "pagan"

# === Siła i przyrost ===

# Siła kultury prowincji ze składnikami: "total" to iloczyn mnożników "size", "believers", "temple", "trait",
# "doctrine" i "feast"; "provinces" to liczba prowincji religii, z której wynika "size".
# with_feast liczy tak, jakby święto już tu trwało (prognoza skutku).
func strength(state: Node, source: Province, with_feast: bool = false) -> Dictionary:
	var religion: Religion = state.get_religion(source.owner)
	var count: int = state.province_graph.provinces_with_owner(source.owner).size()
	var parts := {
		"provinces": count,
		"size": minf(MAX_SIZE_FACTOR, float(REFERENCE_PROVINCES) / maxi(1, count)),
		"believers": _believers(source),
		"temple": 1.0 + TEMPLE_BONUS if source.temple else 1.0,
		"trait": TraitManager.new().culture_factor(religion),
		"doctrine": DoctrineEffects.new().preacher_factor(religion),
		"feast": FEAST_FACTOR if with_feast or festival_turns_left(state, source) > 0 else 1.0,
	}
	parts["total"] = parts["size"] * parts["believers"] * parts["temple"] * parts["trait"] * parts["doctrine"] \
			* parts["feast"]
	return parts

# Obecni wierni wobec stanu początkowego.
func _believers(source: Province) -> float:
	return float(source.population) / source.base_population if source.base_population > 0 else 1.0

# O ile w najbliższym rozliczeniu wzrośnie presja tej religii w prowincji, od wszystkich sąsiednich razem:
# do 50 w pełnym tempie, nadwyżka w OVER_CAP_RATE, a gdy stop_reason != "" tylko do 50.
# feast_id to prowincja liczona tak, jakby trwało w niej święto.
func gain_per_turn(state: Node, religion_id: String, target: Province, feast_id: String = "") -> float:
	if target.owner == religion_id or target.is_protected(state.current_turn) \
			or not has_culture(state.get_religion(religion_id)):
		return 0.0
	var raw := 0.0
	for source: Province in _sources(state, religion_id, target):
		raw += TurnManager.pressure_delta(target.terrain) * strength(state, source, source.id == feast_id)["total"]
	var owner: Religion = state.get_religion(target.owner)
	if owner != null:
		raw *= TraitManager.new().incoming_pressure_factor(owner) * DoctrineEffects.new().incoming_pressure_factor(owner)
	var now := target.get_pressure(religion_id)
	var gain := minf(raw, maxf(0.0, Province.PASSIVE_PRESSURE_CAP - now))
	if raw > gain and stop_reason(state, religion_id, target) == "":
		gain += (raw - gain) * OVER_CAP_RATE
	return minf(gain, 100.0 - now)

# Co zatrzymuje kulturę powyżej 50: "" (działa) | "no_culture" | "defeated" | "no_border" | "no_believers" (żadna
# sąsiednia prowincja nie ma wiernych) | "war" | "alliance" | "early" (ochrona gracza na początku gry).
# Gdy nie "", presja powyżej 50 opada. Ostatnia prowincja nie zatrzymuje przyrostu, tylko nawrócenie
# (PreacherManager.is_last_province).
func stop_reason(state: Node, religion_id: String, target: Province) -> String:
	var religion: Religion = state.get_religion(religion_id)
	if not has_culture(religion):
		return "no_culture"
	if religion.defeated_at_turn != -1:
		return "defeated"
	var sources := _sources(state, religion_id, target)
	if target.owner == religion_id or sources.is_empty():
		return "no_border"
	if sources.all(func(source: Province) -> bool: return _believers(source) <= 0.0):
		return "no_believers"
	if WarManager.new().find_war(religion_id, target.owner, state) != null:
		return "war"
	if DiplomacyManager.new().get_or_create_relation(state, religion_id, target.owner).alliance_active:
		return "alliance"
	if _is_early_protection(state, religion_id, target):
		return "early"
	return ""

# Ochrona początku gry jak przy kaznodziejach: kultura NPC nie nawraca ziem gracza przez pierwsze tury, chyba że
# gracz sam zaatakował tę religię.
func _is_early_protection(state: Node, religion_id: String, target: Province) -> bool:
	return target.owner == state.player_religion_id and state.current_turn <= TurnManager.NPC_GRACE_TURNS \
			and not state.provoked_by_player.has(religion_id)

# Czy kultura podtrzymuje presję powyżej 50.
func holds(state: Node, religion_id: String, target: Province) -> bool:
	return stop_reason(state, religion_id, target) == ""

# Sąsiednie prowincje religii.
func _sources(state: Node, religion_id: String, target: Province) -> Array[Province]:
	var result: Array[Province] = []
	for id: String in state.province_graph.get_neighbors(target.id):
		var province: Province = state.province_graph.get_province(id)
		if province != null and province.owner == religion_id:
			result.append(province)
	return result

# === Święto ===

# Ile rozliczeń ze świętem zostało w prowincji (0 = nie trwa).
func festival_turns_left(state: Node, province: Province) -> int:
	return maxi(0, province.festival_until - state.current_turn)

# Prowincja z trwającym świętem tej religii; null = nie świętuje.
func festival_province(state: Node, religion_id: String) -> Province:
	for province: Province in state.province_graph.provinces_with_owner(religion_id):
		if festival_turns_left(state, province) > 0:
			return province
	return null

# Skutek święta w prowincji dla każdej obcej sąsiedniej: {"province_id", "before", "after"}, gdzie before i after
# to przyrost presji właściciela święta na turę bez niego i z nim.
func feast_effect(state: Node, province_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var religion_id: String = state.province_graph.get_province(province_id).owner
	for id: String in state.province_graph.get_neighbors(province_id):
		var target: Province = state.province_graph.get_province(id)
		if target != null and target.owner != religion_id:
			result.append({"province_id": id, "before": gain_per_turn(state, religion_id, target),
				"after": gain_per_turn(state, religion_id, target, province_id)})
	return result

# "" = można świętować; inaczej "invalid" | "game_over" | "no_culture" | "not_owned" | "festival" (trwa już
# w tej religii) | "no_target" (żadnemu sąsiadowi nic nie doda) | "prestige".
func feast_block_reason(state: Node, religion_id: String, province_id: String) -> String:
	var religion: Religion = state.get_religion(religion_id)
	var province: Province = state.province_graph.get_province(province_id)
	if religion == null or province == null:
		return "invalid"
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return "game_over"
	if not has_culture(religion):
		return "no_culture"
	if province.owner != religion_id:
		return "not_owned"
	if festival_province(state, religion_id) != null:
		return "festival"
	if not feast_effect(state, province_id).any(func(e: Dictionary) -> bool: return e["after"] > e["before"]):
		return "no_target"
	return "prestige" if religion.prestige < FEAST_COST else ""

# Nie podnosi napięcia i nie znosi ochrony początkowej.
func start_feast(state: Node, religion_id: String, province_id: String) -> bool:
	if feast_block_reason(state, religion_id, province_id) != "":
		return false
	state.get_religion(religion_id).add_prestige(-FEAST_COST)
	state.province_graph.get_province(province_id).festival_until = state.current_turn + FEAST_TURNS
	state.record_event(FEAST_EVENT, religion_id, "", province_id)
	return true
