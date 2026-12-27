class_name SupportManager
extends RefCounted

# Wsparcie w cudzej wojnie: sojusznicy zaatakowanego i członkowie koalicji (spec 23, etap 7b).
# Kto komu pomaga, zapisuje War; siłę wsparcia dolicza WarManager.win_chance.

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

# Pokonana religia nikogo nie wspiera i nikt nie wspiera jej.
func on_defeat(state: Node, religion_id: String) -> void:
	for war: War in state.active_wars:
		war.drop_supporter(religion_id)
		if war.has_side(religion_id):
			for id: String in supporters(war, religion_id):
				war.drop_supporter(id)
