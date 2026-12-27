class_name CoalitionManager
extends RefCounted

# Koalicje przeciw napastnikom (spec 23, etap 7b). Koalicję zwołuje religia, której cel dał powód;
# nic nie powstaje samo. Wspólne bramki gracza, NPC i UI.

const PRESTIGE_COST := 20
const MIN_TENSION := 40.0			# z celem, u zwołującego i u zaproszonych
const ANNEXATION_MEMORY_TURNS := 20	# tyle tur, licząc turę aneksji, jest ona powodem (granica wyłączna)
const DISSOLUTION_TURNS := 5		# tyle tur bez powodu rozwiązuje koalicję
const LEAVE_PRESTIGE_LOSS := 10
const MIN_MEMBERS := 2
const INVITE_INTERVAL_TURNS := 10	# tyle tur przerwy między zaproszeniami gracza przeciw temu samemu celowi

func find_against(state: Node, target_id: String) -> Coalition:
	for coalition: Coalition in state.active_coalitions:
		if coalition.target_id == target_id:
			return coalition
	return null

# Czy te dwie religie są razem w którejś koalicji.
func are_partners(state: Node, a_id: String, b_id: String) -> bool:
	return state.active_coalitions.any(func(c: Coalition) -> bool: return a_id in c.members and b_id in c.members)

# Czy jedna z nich należy do koalicji przeciw drugiej.
func are_opponents(state: Node, a_id: String, b_id: String) -> bool:
	return state.active_coalitions.any(func(c: Coalition) -> bool:
		return (c.target_id == a_id and b_id in c.members) or (c.target_id == b_id and a_id in c.members))

# Którą stronę tej wojny wspiera koalicja tej religii: członka, gdy walczy z celem koalicji. "" = żadnej.
func supported_side(state: Node, war: War, religion_id: String) -> String:
	if war.has_side(religion_id):
		return ""
	for side_id: String in [war.attacker_id, war.defender_id]:
		var coalition := find_against(state, war.other_side(side_id))
		if coalition != null and side_id in coalition.members and religion_id in coalition.members:
			return side_id
	return ""

# Powód, który daje cel: "offensive_war" | "annexation" | "condemned"; "" = żaden.
func reason(state: Node, target_id: String) -> String:
	if state.active_wars.any(func(war: War) -> bool: return war.attacker_id == target_id):
		return "offensive_war"
	var target: Religion = state.get_religion(target_id)
	if target.offensive_annexation_turn != -1 \
			and state.current_turn < target.offensive_annexation_turn + ANNEXATION_MEMORY_TURNS:
		return "annexation"
	return "condemned" if state.current_turn < target.condemned_until else ""

# "" = można zwołać; inaczej "invalid" | "game_over" | "target_defeated" | "bond" | "partner" | "exists"
# | "tension" | "no_reason" | "tired" | "prestige" | "nobody".
func block_reason(state: Node, convener_id: String, target_id: String) -> String:
	var own := _convener_block_reason(state, convener_id, target_id)
	if own != "" or not willing(state, convener_id, target_id).is_empty():
		return own
	return "" if can_invite_player(state, convener_id, target_id, [convener_id]) else "nobody"

# Wszystko oprócz chętnych.
func _convener_block_reason(state: Node, convener_id: String, target_id: String) -> String:
	var convener: Religion = state.get_religion(convener_id)
	var target: Religion = state.get_religion(target_id)
	if convener == null or target == null or convener_id == target_id:
		return "invalid"
	if state.is_game_over() or convener.defeated_at_turn != -1:
		return "game_over"
	if target.defeated_at_turn != -1:
		return "target_defeated"
	if DiplomacyManager.new().has_bond(state, convener_id, target_id):
		return "bond"
	if are_partners(state, convener_id, target_id):
		return "partner"
	if find_against(state, target_id) != null:
		return "exists"
	if _tension(state, convener_id, target_id) < MIN_TENSION:
		return "tension"
	if reason(state, target_id) == "":
		return "no_reason"
	# Zmęczony nie pomoże innym, więc może zwołać tylko wtedy, gdy koalicja pomaga jemu.
	if SupportManager.new().is_tired(convener) and WarManager.new().find_war(convener_id, target_id, state) == null:
		return "tired"
	if convener.prestige < PRESTIGE_COST:
		return "prestige"
	return ""

# NPC, które przyjmą zaproszenie. Bez losowania, więc UI pokazuje to, co się naprawdę stanie.
func willing(state: Node, convener_id: String, target_id: String) -> Array[String]:
	var members: Array[String] = [convener_id]
	for religion: Religion in state.all_religions():
		if religion.id != state.player_religion_id and can_join(state, religion.id, target_id, members) \
				and AIManager.accepts_coalition(religion):
			members.append(religion.id)
	return members.slice(1)

# Czy tę religię wolno zaprosić do koalicji o takich członkach. O zgodzie decyduje ona sama.
func can_join(state: Node, religion_id: String, target_id: String, members: Array[String]) -> bool:
	if religion_id == target_id or religion_id in members or state.get_religion(religion_id).defeated_at_turn != -1:
		return false
	if _tension(state, religion_id, target_id) < MIN_TENSION \
			or DiplomacyManager.new().has_bond(state, religion_id, target_id) or are_partners(state, religion_id, target_id):
		return false
	var wm := WarManager.new()
	var sm := SupportManager.new()
	return not members.any(func(id: String) -> bool:
		return wm.find_war(religion_id, id, state) != null or sm.are_opposed(state, religion_id, id))

# Zmęczonego gracza nikt nie pyta, tak jak zmęczony NPC nie przyjmuje.
func can_invite_player(state: Node, convener_id: String, target_id: String, members: Array[String]) -> bool:
	var player: Religion = state.get_player_religion()
	return player != null and player.id != convener_id and not SupportManager.new().is_tired(player) \
			and state.current_turn >= int(state.coalition_invite_after.get(target_id, 0)) \
			and can_join(state, player.id, target_id, members)

# NPC odpowiadają od razu, gracz w okienku. Gdy zgodzić się może tylko gracz, koalicja czeka na jego odpowiedź.
func convene(state: Node, convener_id: String, target_id: String) -> bool:
	if block_reason(state, convener_id, target_id) != "":
		return false
	var members: Array[String] = [convener_id]
	members.append_array(willing(state, convener_id, target_id))
	var asks_player := can_invite_player(state, convener_id, target_id, members)
	if members.size() >= MIN_MEMBERS:
		_form(state, target_id, members)
	if asks_player:
		state.pending_coalition_invites.append({"from_id": convener_id, "target_id": target_id})
		state.coalition_invite_after[target_id] = state.current_turn + INVITE_INTERVAL_TURNS
	return true

# false = powód, zapraszający, cel albo koalicja zniknęły przed odpowiedzią.
func is_invite_valid(state: Node, offer: Dictionary) -> bool:
	# Powód sprawdzamy zawsze: działająca koalicja żyje jeszcze DISSOLUTION_TURNS tur po jego zniknięciu.
	if not state.pending_coalition_invites.has(offer) or state.is_game_over() or reason(state, offer["target_id"]) == "":
		return false
	var coalition := find_against(state, offer["target_id"])
	if coalition != null:
		# Zanim gracz odpowie, koalicję mógł zwołać ktoś inny; liczy się to, że zapraszający w niej jest.
		return offer["from_id"] in coalition.members \
				and can_join(state, state.player_religion_id, offer["target_id"], coalition.members)
	return _convener_block_reason(state, offer["from_id"], offer["target_id"]) == "" \
			and can_join(state, state.player_religion_id, offer["target_id"], [offer["from_id"]])

func answer_invite(state: Node, offer: Dictionary, accept: bool) -> bool:
	var joins := accept and is_invite_valid(state, offer)
	state.pending_coalition_invites.erase(offer)
	if not joins:
		return false
	var player_id: String = state.player_religion_id
	var coalition := find_against(state, offer["target_id"])
	if coalition == null:
		_form(state, offer["target_id"], [offer["from_id"], player_id])
		return true
	coalition.members.append(player_id)
	state.record_event("coalition_joined", player_id, offer["target_id"])
	SupportManager.new().start_coalition_support(state, coalition)
	return true

func _form(state: Node, target_id: String, members: Array[String]) -> void:
	var coalition := Coalition.new()
	coalition.target_id = target_id
	coalition.convener_id = members[0]
	coalition.members = members
	state.active_coalitions.append(coalition)
	state.get_religion(members[0]).add_prestige(-PRESTIGE_COST)
	state.record_event("coalition_formed", members[0], target_id, "", 0, _player_member(state, coalition))
	SupportManager.new().start_coalition_support(state, coalition)

# Wyjście na własne życzenie albo odmowa wsparcia.
func leave(state: Node, religion_id: String, target_id: String) -> bool:
	var coalition := find_against(state, target_id)
	if coalition == null or religion_id not in coalition.members or state.is_game_over() \
			or state.get_religion(religion_id).defeated_at_turn != -1:
		return false
	state.get_religion(religion_id).add_prestige(-LEAVE_PRESTIGE_LOSS)
	state.record_event("coalition_left", religion_id, target_id, "", 0, _player_member(state, coalition))
	_remove_member(state, coalition, religion_id)
	return true

func _remove_member(state: Node, coalition: Coalition, religion_id: String) -> void:
	coalition.members.erase(religion_id)
	SupportManager.new().drop_stale_coalition_support(state)
	if coalition.members.size() < MIN_MEMBERS:
		_dissolve(state, coalition)

func _dissolve(state: Node, coalition: Coalition) -> void:
	state.active_coalitions.erase(coalition)
	SupportManager.new().drop_stale_coalition_support(state)
	state.record_event("coalition_dissolved", coalition.convener_id, coalition.target_id, "", 0, _player_member(state, coalition))

# Raz na turę.
func process(state: Node) -> void:
	for coalition: Coalition in state.active_coalitions.duplicate():
		coalition.turns_without_reason = 0 if reason(state, coalition.target_id) != "" \
				else coalition.turns_without_reason + 1
		if coalition.turns_without_reason >= DISSOLUTION_TURNS:
			_dissolve(state, coalition)

# Pokonana religia odpada z koalicji bez kary, a przeciw niej koalicja nie ma już sensu.
func on_defeat(state: Node, religion_id: String) -> void:
	for coalition: Coalition in state.active_coalitions.duplicate():
		if coalition.target_id == religion_id:
			_dissolve(state, coalition)
		elif religion_id in coalition.members:
			_remove_member(state, coalition, religion_id)

# Dla podsumowania tury: zdarzenie koalicji gracza należy do jego spraw, także gdy zwołał ją kto inny.
func _player_member(state: Node, coalition: Coalition) -> String:
	return state.player_religion_id if state.player_religion_id in coalition.members else ""

# Bez relacji nie ma napięcia; get_or_create_relation tworzyłoby relacje od samego sprawdzania.
func _tension(state: Node, a_id: String, b_id: String) -> float:
	var rel := DiplomacyManager.new().find_relation(state, a_id, b_id)
	return 0.0 if rel == null else rel.military_tension
