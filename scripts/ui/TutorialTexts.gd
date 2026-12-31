class_name TutorialTexts
extends RefCounted

# Samouczek (spec 23, etap 9c-2): zadania listy „Pierwsze kroki” według religii, ich cele i teksty okna powitalnego.
# Tylko odczyt stanu; liczby, koszty i to, co wolno, pochodzą z silnika.

const PROVINCE := "province"
const FACTIONS := "factions"
const TEMPLE := "temple"
const ENVOYS := "envoys"
const PREACHERS := "preachers"
const FEAST := "feast"
const DOCTRINE := "doctrine"

# Religie, których droga do zwycięstwa nie zaczyna się od mapy albo prowadzi przez doktrynę (tabela w specu).
const NO_PROVINCE_TASK: Array[String] = ["arabian_paganism"]
const DOCTRINE_TASK: Array[String] = ["arabian_paganism", "coptic_christianity"]

const SHORT_OF_PRESTIGE := "Brakuje prestiżu: wróć, gdy go uzbierasz."
const OTHER_VICTORIES := "Inne zwycięstwa, dla każdego: dominacja terytorialna, hegemonia prestiżu i Święta Ziemia."

static func task_ids(state: Node) -> Array[String]:
	var player: Religion = state.get_player_religion()
	var base := UIConstants.base_religion(player.id)
	var pagan := CultureManager.new().has_culture(player)
	var ids: Array[String] = []
	if not base in NO_PROVINCE_TASK:
		ids.append(PROVINCE)
	ids.append_array([FACTIONS, TEMPLE, ENVOYS])
	if not pagan:
		ids.append(PREACHERS)
	else:
		ids.append(FEAST)
	if base in DOCTRINE_TASK:
		ids.append(DOCTRINE)
	return ids

# {"id", "title", "why", "cost" (0 = za darmo), "target": "province" | "religion" | "factions" | "faith" | "" (nie ma dokąd),
# "target_id"}
static func task(state: Node, id: String) -> Dictionary:
	var result := _task_of(state, id)
	result["id"] = id
	return result

static func _task_of(state: Node, id: String) -> Dictionary:
	var player: Religion = state.get_player_religion()
	match id:
		PROVINCE:
			return _province_task(state, player)
		FACTIONS:
			return _task("Sprawdź, czego chcą frakcje", "Gdy ich napięcie urośnie za bardzo, grozi %s." \
					% ActionNames.lower(player.id, "schism"), 0, "factions")
		TEMPLE:
			return _temple_task(state, player)
		ENVOYS:
			return _envoy_task(state, player)
		PREACHERS:
			return _preacher_task(state, player)
		FEAST:
			return _feast_task(state, player)
		DOCTRINE:
			return _doctrine_task(state, player)
	return {}

# Czy widać po stanie gry, że to już zrobione. Obejrzenie prowincji i frakcji zapisuje dopiero lista.
static func is_done(state: Node, id: String) -> bool:
	var player: Religion = state.get_player_religion()
	var own: Array = state.province_graph.provinces_with_owner(player.id)
	match id:
		TEMPLE:
			return own.any(func(p: Province) -> bool: return p.temple or p.temple_done_turn > 0)
		ENVOYS:
			return state.relations.any(func(r: RelationState) -> bool: return r.envoy_sender_id == player.id)
		PREACHERS:
			return state.preacher_missions.any(func(m: PreacherMission) -> bool: return m.source_id == player.id)
		FEAST:
			var culture := CultureManager.new()
			return own.any(func(p: Province) -> bool: return culture.festival_turns_left(state, p) > 0)
		DOCTRINE:
			# Któraś oś z celu ruszyła w jego stronę od początku gry.
			return _goal(player).get("axes", []).any(func(axis: Array) -> bool:
				var moved: float = player.get_axis(axis[0]) - player.baseline_axes.get(axis[0], player.get_axis(axis[0]))
				return moved > 0.0 if axis[2] else moved < 0.0)
	return false

# Prowincje, których obejrzenie zalicza zadanie: brakujące wymagane, a gdy wszystkie są własne,
# obca przy granicy z najmniejszą liczbą wiernych. Pierwsza jest celem zadania.
static func wanted_provinces(state: Node) -> Array[String]:
	var player: Religion = state.get_player_religion()
	var reason: String = VictoryManager.UNIQUE_VICTORIES.get(player.id, "")
	var result: Array[String] = []
	if reason != "":
		result.assign(VictoryManager.new().goal_gaps(reason, player, state)["missing"])
	if result.is_empty():
		var near := _foreign_neighbors(state, player)
		if not near.is_empty():
			result.append(near[0].id)
	return result

# === Cele zadań ===

static func _task(title: String, why: String, cost: int, target: String, target_id: String = "") -> Dictionary:
	return {"title": title, "why": why, "cost": cost, "target": target, "target_id": target_id}

static func _province_task(state: Node, player: Religion) -> Dictionary:
	var wanted := wanted_provinces(state)
	if wanted.is_empty():
		return _task("Obejrzyj prowincję", "Przy Twoich ziemiach nie ma teraz obcej prowincji.", 0, "")
	var province: Province = state.province_graph.get_province(wanted[0])
	var gaps := VictoryManager.new().goal_gaps(VictoryManager.UNIQUE_VICTORIES[player.id], player, state)
	var why := "Potrzebna do Twojego zwycięstwa."
	if not province.id in gaps["missing"]:
		var short: int = gaps["total"] - gaps["lands"]
		why = "Do zwycięstwa brakuje Ci jeszcze %d prowincji. Tu, przy granicy, jest najmniej wiernych." % short \
				if short > 0 else "Obca ziemia przy Twojej granicy."
	return _task("Obejrzyj: %s" % province.display_name, why, 0, "province", province.id)

static func _temple_task(state: Node, player: Religion) -> Dictionary:
	var land := LandManager.new()
	var names := UIConstants.temple_names(player.id)
	var cost := land.temple_cost(state, player.id)
	var title := "Zbuduj %s" % names["accusative"]
	var places := _open_places(state.province_graph.provinces_with_owner(player.id), func(p: Province) -> String:
		return land.temple_block_reason(state, player, p.id))
	if places.is_empty():
		return _task(title, "Nie masz teraz prowincji, w której można budować.", cost, "")
	var best: Province = places[0]
	for province: Province in places:
		if province.population > best.population:
			best = province
	return _placed(title, "%s: co turę +%d prestiżu i szybszy przyrost wiernych." \
			% [best.display_name, LandManager.TEMPLE_PRESTIGE_PER_TURN], cost, player, "province", best.id)

static func _envoy_task(state: Node, player: Religion) -> Dictionary:
	var dm := DiplomacyManager.new()
	var title := ActionNames.word(player.id, "exchange_send")
	var best: Religion = null
	var best_cost := 0
	var blocked: Religion = null
	for other: Religion in _others(state, player):
		var reason := dm.missionaries_block_reason(state, player.id, other.id)
		if not reason in ["", "prestige"]:
			if blocked == null:
				blocked = other
			continue
		var cost := dm.missionaries_cost(state, player.id, other.id)
		if best == null or cost < best_cost:
			best = other
			best_cost = cost
	if best == null:
		var why := "Nie ma teraz do kogo." if blocked == null \
				else "%s. %s" % [blocked.display_name, DiplomacyTexts.missionaries(state, player.id, blocked.id)]
		return _task(title, why, 0, "")
	return _placed(title, "%s. Przyjęcie podnosi zaufanie, a ono otwiera drogę do sojuszu." % best.display_name,
			best_cost, player, "religion", best.id)

# Wolimy prowincję potrzebną do zwycięstwa, potem tę z najmniejszą liczbą wiernych.
static func _preacher_task(state: Node, player: Religion) -> Dictionary:
	var pm := PreacherManager.new()
	var title := "Wyślij kaznodziejów"
	var near := _foreign_neighbors(state, player)
	var places := _open_places(near, func(p: Province) -> String: return pm.block_reason(state, player.id, p.id))
	if places.is_empty():
		var why := "Przy Twoich ziemiach nie ma teraz obcej prowincji."
		if not near.is_empty():
			why = "%s: %s" % [near[0].display_name, ProvinceActions.PREACH_BLOCK_TEXTS.get(
					pm.block_reason(state, player.id, near[0].id), "nie można ich tam teraz wysłać.")]
		return _task(title, why, PreacherManager.PRESTIGE_COST, "")
	var wanted := wanted_provinces(state)
	var best: Province = places[0]
	for province: Province in places:
		if province.id in wanted:
			best = province
			break
	var why := "%s (%s): nawrócona prowincja przejdzie do Ciebie." \
			% [best.display_name, state.get_religion(best.owner).display_name]
	var warning := ProvinceActions.aggression_warning(state, best.owner)
	if warning != "":
		why += "\n" + warning
	return _placed(title, why, PreacherManager.PRESTIGE_COST, player, "province", best.id)

# Tam, gdzie święto przyciągnie sąsiadów najmocniej.
static func _feast_task(state: Node, player: Religion) -> Dictionary:
	var culture := CultureManager.new()
	var title := "Urządź %s" % UIConstants.feast_name(player.id).to_lower()
	var places := _open_places(state.province_graph.provinces_with_owner(player.id), func(p: Province) -> String:
		return culture.feast_block_reason(state, player.id, p.id))
	if places.is_empty():
		return _task(title, "Żadna Twoja prowincja nie ma teraz sąsiada, którego święto by przyciągnęło.",
				CultureManager.FEAST_COST, "")
	var best: Province = null
	var best_gain := -1.0
	for province: Province in places:
		var gain := 0.0
		for effect: Dictionary in culture.feast_effect(state, province.id):
			gain += effect["after"] - effect["before"]
		if gain > best_gain:
			best = province
			best_gain = gain
	return _placed(title, "%s: przez %d tur Twoja kultura %s razy mocniej przyciąga stąd sąsiadów." % [best.display_name,
			CultureManager.FEAST_TURNS, UIConstants.format_number(CultureManager.FEAST_FACTOR)],
			CultureManager.FEAST_COST, player, "province", best.id)

static func _doctrine_task(state: Node, player: Religion) -> Dictionary:
	var dm := DoctrineManager.new()
	var title := "Zmień doktrynę pod swój cel"
	var cost := dm.action_cost(DoctrineManager.ACTION_EDICT)
	var goal := _goal(player)
	var wanted: Array[String] = []
	var allowed := false
	for axis: Array in VictoryManager.new().goal_gaps(VictoryManager.UNIQUE_VICTORIES[player.id], player, state)["axes"]:
		wanted.append(_axis_text(axis))
		var reason := dm.block_reason(state, player, DoctrineManager.ACTION_EDICT, axis[0], 1 if axis[2] else -1)
		allowed = allowed or reason in ["", "prestige"]
	if wanted.is_empty():
		return _task(title, "Osie z Twojego celu są już, gdzie trzeba." if goal.has("axes") \
				else "Twój cel nie wymaga zmiany doktryny.", cost, "")
	if not allowed:
		return _task(title, "Doktrynę zmieniasz raz na turę: spróbuj w następnej.", cost, "")
	return _placed(title, "%s albo %s w oknie Wiara. Cel: %s." % [ActionNames.word(player.id, "edict"),
			ActionNames.lower(player.id, "council"), ", ".join(wanted)], cost, player, "faith", "")

# Cel z miejscem; bez prestiżu nadal prowadzi tam, gdzie będzie można.
static func _placed(title: String, why: String, cost: int, player: Religion, target: String, target_id: String) -> Dictionary:
	if player.prestige < cost:
		why += "\n" + SHORT_OF_PRESTIGE
	return _task(title, why, cost, target, target_id)

# Prowincje, w których silnik pozwala na akcję, a gdy takich nie ma, te, w których brakuje tylko prestiżu.
static func _open_places(provinces: Array, block_reason: Callable) -> Array:
	var places := provinces.filter(func(p: Province) -> bool: return block_reason.call(p) == "")
	return places if not places.is_empty() \
			else provinces.filter(func(p: Province) -> bool: return block_reason.call(p) == "prestige")

# Obce prowincje przy granicy gracza (bez ziem jego wasali), od najmniejszej liczby wiernych.
static func _foreign_neighbors(state: Node, player: Religion) -> Array:
	var graph: ProvinceGraph = state.province_graph
	var found := {}
	for own: Province in graph.provinces_with_owner(player.id):
		for id: String in graph.get_neighbors(own.id):
			var near: Province = graph.get_province(id)
			var owner: Religion = state.get_religion(near.owner)
			if near.owner != player.id and (owner == null or owner.suzerain_id != player.id):
				found[id] = near
	var result := found.values()
	result.sort_custom(func(a: Province, b: Province) -> bool:
		return a.population < b.population if a.population != b.population else a.id < b.id)
	return result

# Pozostałe religie, które mają ziemie, zawsze w tej samej kolejności.
static func _others(state: Node, player: Religion) -> Array:
	var others: Array = state.all_religions().filter(func(r: Religion) -> bool:
		return r.id != player.id and not state.province_graph.provinces_with_owner(r.id).is_empty())
	others.sort_custom(func(a: Religion, b: Religion) -> bool: return a.id < b.id)
	return others

static func _goal(player: Religion) -> Dictionary:
	return VictoryManager.UNIQUE_GOALS.get(VictoryManager.UNIQUE_VICTORIES.get(player.id, ""), {})

# „Transcendencja co najmniej 85”.
static func _axis_text(axis: Array) -> String:
	return "%s %s %d" % [UIConstants.AXIS_POLE_NAMES[axis[0]][1], "co najmniej" if axis[2] else "najwyżej", int(axis[1])]

# === Okno powitalne ===

static func welcome(state: Node) -> Dictionary:
	var player: Religion = state.get_player_religion()
	var reason: String = VictoryManager.UNIQUE_VICTORIES.get(player.id, "")
	var vm := VictoryManager.new()
	var count: int = state.province_graph.provinces_with_owner(player.id).size()
	return {
		"identity": "Twoja wiara: %s. Masz %s." % [player.display_name, _provinces(count)],
		"trait": TraitTexts.line(player),
		"goal": "Utrzymaj przez %d tur: %s. Liczą się też ziemie Twoich wasali." \
				% [vm.victory_turns_required(reason), vm.victory_rule(reason, state)],
		"missing": "%s\n%s" % [missing_text(state), OTHER_VICTORIES],
		"threats": threats_text(state),
	}

# Czego brakuje teraz, po jednym braku w wierszu.
static func missing_text(state: Node) -> String:
	var player: Religion = state.get_player_religion()
	var reason: String = VictoryManager.UNIQUE_VICTORIES.get(player.id, "")
	var gaps := VictoryManager.new().goal_gaps(reason, player, state)
	var lines: Array[String] = []
	if gaps["patron"]:
		lines.append("niezależności: masz patrona")
	if not gaps["missing"].is_empty():
		lines.append("prowincji: %s" % UIConstants.province_names(gaps["missing"], state))
	if gaps["lands"] < gaps["total"]:
		lines.append("ziem: masz %s z %d" % [_provinces(gaps["lands"]), gaps["total"]])
	if not gaps["axes"].is_empty():
		lines.append("doktryny: %s" % ", ".join(gaps["axes"].map(func(axis: Array) -> String:
			return "%s (masz %s)" % [_axis_text(axis), UIConstants.format_number(player.get_axis(axis[0]))])))
	if gaps["prestige"] > 0:
		lines.append("prestiżu: masz %d z %d" % [player.prestige, gaps["prestige"]])
	if gaps["factions"] > 0:
		lines.append("kompletu frakcji (%d)" % gaps["factions"])
	if gaps["tension_below"] > 0.0:
		lines.append("spokoju: napięcie każdej frakcji poniżej %d" % int(gaps["tension_below"]))
	if lines.is_empty():
		return "Masz już wszystko. Utrzymaj to."
	return "Teraz brakuje:\n• " + "\n• ".join(lines)

static func threats_text(state: Node) -> String:
	var player: Religion = state.get_player_religion()
	var attacks: Array[String] = ["wojna"]
	if not CultureManager.new().has_culture(player):
		attacks.append("kaznodzieje")
	attacks.append(ActionNames.lower(player.id, "interdict"))
	return "\n".join([
		"• Przez pierwsze %d tur nikt nie wypowie Ci wojny ani nie nawróci Twoich ziem. Ochronę u danej religii kończy Twój atak na nią (%s)." \
				% [TurnManager.NPC_GRACE_TURNS, ", ".join(attacks)],
		"• Przegrasz po %d turach bez żadnej prowincji, po %d turach z patronem albo gdy trzy frakcje naraz buntują się przez %d tury." \
				% [VictoryManager.ELIMINATION_TURNS_REQUIRED, VictoryManager.VASSAL_DEFEAT_TURNS_REQUIRED,
				VictoryManager.SCHISM_TOTAL_TURNS_REQUIRED],
		"• Rywale też mają swoje cele. Po turze %d wygrywa najwyższy prestiż." % (VictoryManager.TURN_LIMIT - 1),
	])

# „1 prowincję / 4 prowincje / 7 prowincji”, po „masz”.
static func _provinces(n: int) -> String:
	var teen := n % 100 >= 12 and n % 100 <= 14
	if n == 1:
		return "1 prowincję"
	return "%d %s" % [n, "prowincje" if n % 10 >= 2 and n % 10 <= 4 and not teen else "prowincji"]
