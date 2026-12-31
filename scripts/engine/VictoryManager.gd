class_name VictoryManager
extends RefCounted

# Stateless manager sprawdzający warunki zwycięstwa i przegranej.
# Spec: docs/superpowers/specs/12-victory-conditions-design.md
# Wywoływany przez TurnManager.process_turn na końcu, po state.advance_turn().

# === Stałe uniwersalne — kalibracja do mapy historycznej (26 prowincji po Plan 17) ===

const TURN_LIMIT := 200								# hard cap; po tym tura wygrywa religia z najwyższym prestiżem
const TURN_LIMIT_WARNING_TURNS := 20				# od tylu tur przed końcem gra to zapowiada (spec 23, 9c-1)
const DOMINATION_PROVINCE_SHARE := 0.5				# ≥50% wszystkich prowincji
const DOMINATION_TURNS_REQUIRED := 3				# kolejnych tur ze spełnionym progiem dominacji
const PRESTIGE_HEGEMONY_RATIO := 2.0				# prestiż ≥ 2× drugiej najwyższej
const PRESTIGE_HEGEMONY_TURNS_REQUIRED := 10		# kolejnych tur ze spełnionym progiem hegemonii
const HOLY_LAND_TURNS_REQUIRED := 20				# kolejnych tur z kompletem świętych miejsc (spec 23)
const ELIMINATION_TURNS_REQUIRED := 5				# 0 prowincji przez N kolejnych tur (D1)
const VASSAL_DEFEAT_TURNS_REQUIRED := 20			# suzerain_id != "" przez N kolejnych tur (D2)
const SCHISM_GRACE_TURNS := 10						# nowa religia ze schizmy nie może wygrać przez N tur
const HOLY_LAND_FOREIGN_SITES_REQUIRED := 3			# cudze święte miejsca do „świętych miejsc” (spec 23, 9b-2)
const UNIQUE_VICTORY_TURNS_REQUIRED := 10			# siedem własnych zwycięstw religii w grze (spec 23, 9b-2)

# === Stałe unikalne per religia ===

const JUDAISM_PROVINCES_REQUIRED := 4
const JUDAISM_JERUSALEM_ID := "jerozolima"
const JUDAISM_FACTION_UNITY_TENSION_MAX := 30.0

const ZOROASTRIANISM_PROVINCES_REQUIRED := 8
const ZOROASTRIANISM_PERSEPOLIS_ID := "persepolis"

const ISLAM_PROVINCES_REQUIRED := 4
const ISLAM_MEKKA_ID := "mekka"
const ISLAM_JERUSALEM_ID := "jerozolima"

const EAST_CHRISTIANITY_IDS: Array[String] = ["konstantynopol", "lewant", "jerozolima", "aleksandria", "rzym"]
const EAST_CHRISTIANITY_REQUIRED := 5				# wszystkie wymienione

const MANICHAEISM_AXIS_C_REQUIRED := 90.0
const MANICHAEISM_DISTINCT_SOURCES_REQUIRED := 4

# === Plan 13: schizma totalna (D3 defeat) ===
const SCHISM_TOTAL_TURNS_REQUIRED := 2				# trzy frakcje w fazie 3 przez N tur → defeat

# === Plan 13: unikalne warunki — Western Christianity ===
const WESTERN_ROME_ID := "rzym"
const WESTERN_PROVINCES_REQUIRED := 5
const WESTERN_PRESTIGE_REQUIRED := 600

# === Plan 13: unikalne warunki — Hinduism ===
const HINDU_PROVINCES_REQUIRED := 2
const HINDU_DHARMA_TURNS_REQUIRED := 50

# === Plan 13: unikalne warunki — Buddhism ===
const BUDDHISM_AXIS_D_REQUIRED := 90.0
const BUDDHISM_DISTINCT_SOURCES_REQUIRED := 4

# === Plan 14: unikalne warunki — Coptic Christianity (Cytadela Pustelnicza) ===
const COPTIC_ALEKSANDRIA_ID := "aleksandria"
const COPTIC_EGIPT_ID := "egipt"
const COPTIC_ABISYNIA_ID := "abisynia"
const COPTIC_CITADEL_IDS: Array[String] = [COPTIC_ALEKSANDRIA_ID, COPTIC_EGIPT_ID, COPTIC_ABISYNIA_ID]
const COPTIC_PROVINCES_REQUIRED := 5					# święte trzy i dwie inne
const COPTIC_AXIS_D_REQUIRED := 85.0					# axis D (Transcendencja) — Coptic startuje 70, lift +15
const COPTIC_FACTION_TENSION_MAX := 50.0				# wszystkie 3 frakcje < 50 (poniżej phase 1)
const COPTIC_FACTIONS_REQUIRED := 3

# === Plan 16: unikalne warunki — Arabian Paganism (Przyjęcie Islamu) ===
const ARABIAN_MEKKA_ID := "mekka"
const ARABIAN_AXIS_A_REQUIRED := 65.0					# Islam reference 70 — margin 5
const ARABIAN_AXIS_B_REQUIRED := 60.0					# Islam reference 65 — margin 5
const ARABIAN_AXIS_C_MAX := 35.0						# Islam reference 30 — margin 5 (próg górny)
const ARABIAN_AXIS_D_REQUIRED := 70.0					# Islam reference 75 — margin 5
const ARABIAN_ACTIVE_FACTIONS_REQUIRED := 3				# wszystkie 3 startowe frakcje muszą żyć (brak schizmy)

# === Plan 17: unikalne warunki — Slavic Paganism (Ziemia Świętych Gajów) ===
const SLAVIC_SACRED_GROVES_IDS: Array[String] = ["arkona", "gnieszno", "morawy", "panonia", "gardariki", "nowogrod", "kijow"]
const SLAVIC_PROVINCES_REQUIRED := 11					# siedem gajów i cztery inne
const SLAVIC_AXIS_A_MAX := 30.0							# anti-dogmatism preserved (start 20, próg 30)
const SLAVIC_AXIS_B_MAX := 30.0							# anti-hierarchy preserved (start 25, próg 30)

# === Spec 23 etap 9c-2: warunki siedmiu własnych zwycięstw ===
# "lands" to wymienione prowincje, "total" łączna liczba razem z nimi, "axes" to [oś, próg, czy „co najmniej”].
# Liczy je goal_gaps, dla licznika i dla samouczka.
const UNIQUE_GOALS: Dictionary = {
	"zoroastrianism_renaissance": {"lands": [ZOROASTRIANISM_PERSEPOLIS_ID], "total": ZOROASTRIANISM_PROVINCES_REQUIRED},
	"coptic_citadel": {"lands": COPTIC_CITADEL_IDS, "total": COPTIC_PROVINCES_REQUIRED,
		"axes": [["D", COPTIC_AXIS_D_REQUIRED, true]], "factions": COPTIC_FACTIONS_REQUIRED,
		"tension_below": COPTIC_FACTION_TENSION_MAX},
	"arabian_submission": {"lands": [ARABIAN_MEKKA_ID], "total": 1,
		"axes": [["A", ARABIAN_AXIS_A_REQUIRED, true], ["B", ARABIAN_AXIS_B_REQUIRED, true],
			["C", ARABIAN_AXIS_C_MAX, false], ["D", ARABIAN_AXIS_D_REQUIRED, true]],
		"factions": ARABIAN_ACTIVE_FACTIONS_REQUIRED},
	"slavic_sacred_groves": {"lands": SLAVIC_SACRED_GROVES_IDS, "total": SLAVIC_PROVINCES_REQUIRED,
		"axes": [["A", SLAVIC_AXIS_A_MAX, false], ["B", SLAVIC_AXIS_B_MAX, false]]},
	"islam_caliphate": {"lands": [ISLAM_MEKKA_ID, ISLAM_JERUSALEM_ID], "total": ISLAM_PROVINCES_REQUIRED},
	"east_christianity_pentarchy": {"lands": EAST_CHRISTIANITY_IDS, "total": EAST_CHRISTIANITY_REQUIRED},
	"western_reformation": {"lands": [WESTERN_ROME_ID], "total": WESTERN_PROVINCES_REQUIRED,
		"prestige": WESTERN_PRESTIGE_REQUIRED},
}

# === Spec 23 etap 3c: liczniki utrzymania ===
# Wszystkie liczniki z victory_progress; religion_id == "" oznacza każdą religię.
# Kolejność jak w check: warunki unikalne przed uniwersalnymi. Nowy licznik dopisz też tutaj.
const VICTORY_COUNTERS: Array[Dictionary] = [
	{"reason": "zoroastrianism_renaissance", "counter": "zoroastrianism_renaissance_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "zoroastrianism"},
	{"reason": "hindu_dharma", "counter": "dharma_turns",
		"required": HINDU_DHARMA_TURNS_REQUIRED, "religion_id": "hinduism"},
	{"reason": "coptic_citadel", "counter": "coptic_citadel_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "coptic_christianity"},
	{"reason": "arabian_submission", "counter": "arabian_submission_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "arabian_paganism"},
	{"reason": "slavic_sacred_groves", "counter": "slavic_sacred_groves_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "slavic_paganism"},
	{"reason": "islam_caliphate", "counter": "islam_caliphate_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "islam"},
	{"reason": "western_reformation", "counter": "western_reformation_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "western_christianity"},
	{"reason": "east_christianity_pentarchy", "counter": "east_christianity_pentarchy_turns",
		"required": UNIQUE_VICTORY_TURNS_REQUIRED, "religion_id": "eastern_christianity"},
	{"reason": "domination", "counter": "domination_turns",
		"required": DOMINATION_TURNS_REQUIRED, "religion_id": ""},
	{"reason": "prestige_hegemony", "counter": "prestige_hegemony_turns",
		"required": PRESTIGE_HEGEMONY_TURNS_REQUIRED, "religion_id": ""},
	{"reason": "holy_land", "counter": "holy_land_turns",
		"required": HOLY_LAND_TURNS_REQUIRED, "religion_id": ""},
]
# Własne zwycięstwo każdej religii w grze (ekran wyboru); te same kody zwraca evaluate_unique_victory.
const UNIQUE_VICTORIES: Dictionary = {
	"islam": "islam_caliphate",
	"western_christianity": "western_reformation",
	"eastern_christianity": "east_christianity_pentarchy",
	"zoroastrianism": "zoroastrianism_renaissance",
	"coptic_christianity": "coptic_citadel",
	"arabian_paganism": "arabian_submission",
	"slavic_paganism": "slavic_sacred_groves",
}
# Liczniki z defeat_progress; dotyczą każdej religii.
const DEFEAT_COUNTERS: Array[Dictionary] = [
	{"reason": "elimination", "counter": "zero_provinces_turns", "required": ELIMINATION_TURNS_REQUIRED},
	{"reason": "total_schism", "counter": "total_schism_turns", "required": SCHISM_TOTAL_TURNS_REQUIRED},
	{"reason": "long_vassalage", "counter": "vassalage_turns", "required": VASSAL_DEFEAT_TURNS_REQUIRED},
]

# === Public API (implementacja w kolejnych taskach) ===

func check(state: Node) -> void:
	# Spec §6: pełna pipeline. Pomijamy jeśli gra już zakończona.
	if state.game_outcome != null:
		return
	update_flags(state)
	update_counters(state)
	# Lista religii sortowana deterministycznie po id ASC (krok 4 spec).
	var religions: Array[Religion] = []
	for r: Religion in state.all_religions():
		if r.defeated_at_turn == -1:
			religions.append(r)
	religions.sort_custom(func(a: Religion, b: Religion) -> bool: return a.id < b.id)

	# Krok 4: sprawdź zwycięstwa
	for religion: Religion in religions:
		if _is_in_schism_grace(religion, state):
			continue
		var reason: String = evaluate_unique_victory(religion, state)
		if reason == "":
			reason = evaluate_universal_victory(religion, state)
		if reason != "":
			_set_outcome(state, religion.id, reason)
			return

	# Krok 5: sprawdź przegrane
	for religion: Religion in religions:
		var defeat_reason: String = evaluate_defeat(religion, state)
		if defeat_reason != "":
			religion.defeated_at_turn = state.current_turn
			religion.defeated_reason = defeat_reason
			SupportManager.new().on_defeat(state, religion.id)
			CoalitionManager.new().on_defeat(state, religion.id)

	# Krok 6: turn limit fallback. Gdy ranking pusty (wszyscy pokonani), wciąż ustaw outcome
	# z pustym winner_id — inaczej TurnManager wpada w nieskończoną pętlę po TURN_LIMIT.
	if state.current_turn >= TURN_LIMIT:
		var ranking := compute_ranking(state, true)
		var winner_id: String = ranking[0]["religion_id"] if ranking.size() > 0 else ""
		_set_outcome(state, winner_id, "turn_limit")

# Tylko odczyt, dla UI: rozpoczęte liczniki, najpierw ze spełnionym warunkiem; w obu grupach od
# najbliższej wygranej, w kolejności rozstrzygania remisów.
# turns_left = ile razy trzeba zakończyć turę, jeśli warunek się utrzyma (albo wróci jeszcze w tej turze).
func victory_progress_list(state: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state.is_game_over():
		return result
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		var progress: Dictionary = state.victory_progress.get(religion.id, {})
		# Później skończy się gra albo religia odpadnie; przy równości wygrana jest sprawdzana pierwsza.
		var last_chance := mini(TURN_LIMIT - state.current_turn, _turns_to_defeat(religion, state))
		# W okresie łaski licznik rośnie, tylko wygrana jest niemożliwa.
		var grace_left := 0
		if _is_in_schism_grace(religion, state):
			grace_left = religion.birth_turn + SCHISM_GRACE_TURNS - state.current_turn
		for order in VICTORY_COUNTERS.size():
			var counter: Dictionary = VICTORY_COUNTERS[order]
			var turns: int = progress.get(counter["counter"], 0)
			if turns <= 0 or not _counter_applies(counter, religion):
				continue
			var required: int = counter["required"]
			var turns_left := maxi(1, maxi(required - turns, grace_left))
			if turns_left > last_chance:
				continue
			result.append({
				"religion_id": religion.id,
				"reason": counter["reason"],
				"turns": mini(turns, required),
				"required": required,
				"turns_left": turns_left,
				"in_grace": grace_left > required - turns,
				# Licznik zeruje się dopiero w check, a process_turn może wcześniej przywrócić warunek.
				"condition_met": _condition_met(counter["reason"], religion, state),
				"rule": victory_rule(counter["reason"], state),
				"order": order,
			})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["condition_met"] != b["condition_met"]:
			return a["condition_met"]
		if a["turns_left"] != b["turns_left"]:
			return a["turns_left"] < b["turns_left"]
		if a["religion_id"] != b["religion_id"]:
			return a["religion_id"] < b["religion_id"]
		return a["order"] < b["order"]
	)
	return result

# Za ile tur evaluate_defeat pokona religię, jeśli nic się nie zmieni; TURN_LIMIT = nie grozi.
# Bez total_schism: process_turn zwykle rozładowuje napięcie przed check, więc ta porażka jest
# niepewna, a filtr ukryłby prawdziwe zagrożenie. long_vassalage liczy się tylko graczowi: NPC wypowiada
# zwierzchnictwo przed porażką (AIManager.should_renounce_suzerainty).
func _turns_to_defeat(religion: Religion, state: Node) -> int:
	var result := TURN_LIMIT
	if not religion.ever_owned_province:
		return result
	var skipped: Array[String] = ["total_schism"]
	if not WarManager.new().player_decides(religion.id, state):
		skipped.append("long_vassalage")
	var progress: Dictionary = state.defeat_progress.get(religion.id, {})
	for counter: Dictionary in DEFEAT_COUNTERS:
		if not counter["reason"] in skipped and _defeat_condition_met(counter["reason"], religion, state):
			var turns: int = progress.get(counter["counter"], 0)
			var required: int = counter["required"]
			result = mini(result, maxi(1, required - turns))
	return result

# Tylko odczyt, dla UI: najbliższa porażka, do której religia teraz odlicza (pusta lista = żadna). turns_left = ile
# zakończeń tury do porażki, jeśli nic się nie zmieni. Porażka po limicie tur się nie liczy, bo gra skończy się
# wcześniej. Bez total_schism: odliczanie jest niepewne (patrz _turns_to_defeat).
func defeat_countdowns(state: Node, religion: Religion) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state.is_game_over() or religion.defeated_at_turn != -1:
		return result
	# Flagę ever_owned_province ustawia dopiero check, więc przed pierwszą turą liczą się też obecne ziemie.
	if not religion.ever_owned_province and _owned_count(religion, state) == 0:
		return result
	var progress: Dictionary = state.defeat_progress.get(religion.id, {})
	# Równa limitowi zostaje, bo check ustala porażki przed limitem. Przy remisie wygrywa wcześniejsza
	# w DEFEAT_COUNTERS, w tej samej kolejności co evaluate_defeat.
	var nearest := turns_to_limit(state) + 1
	for counter: Dictionary in DEFEAT_COUNTERS:
		if counter["reason"] == "total_schism" or not _defeat_condition_met(counter["reason"], religion, state):
			continue
		var turns_left := maxi(1, counter["required"] - progress.get(counter["counter"], 0))
		if turns_left < nearest:
			nearest = turns_left
			result.assign([{"reason": counter["reason"], "turns_left": turns_left}])
	return result

# Ile zakończeń tury do limitu (check porównuje z TURN_LIMIT turę już po przejściu dalej).
func turns_to_limit(state: Node) -> int:
	return maxi(1, TURN_LIMIT - state.current_turn)

# Miejsce religii w rankingu od 1; 0 = nie ma jej w nim.
func rank_of(state: Node, religion_id: String) -> int:
	var ranking := compute_ranking(state, true)
	for i in ranking.size():
		if ranking[i]["religion_id"] == religion_id:
			return i + 1
	return 0

# Warunek zwycięstwa z tych samych stałych, które sprawdza silnik: _condition_met dla liczników,
# _*_satisfied dla zwycięstw bez licznika. Zmieniasz któryś? Popraw też opis tutaj.
func victory_rule(reason: String, state: Node) -> String:
	match reason:
		"domination":
			return "co najmniej %d%% wszystkich prowincji" % roundi(DOMINATION_PROVINCE_SHARE * 100.0)
		"prestige_hegemony":
			return "co najmniej %s-krotność prestiżu drugiej religii w rankingu (obu religiom dolicza się koszt ich świątyń)" \
					% String.num(PRESTIGE_HEGEMONY_RATIO).trim_suffix(".0")
		"holy_land":
			return "wszystkie własne święte miejsca i co najmniej %s" \
					% _counted(HOLY_LAND_FOREIGN_SITES_REQUIRED, "cudze", "cudzych")
		"zoroastrianism_renaissance":
			return _lands_rule([ZOROASTRIANISM_PERSEPOLIS_ID], ZOROASTRIANISM_PROVINCES_REQUIRED, state)
		"hindu_dharma":
			return "liczba prowincji co najmniej %d" % HINDU_PROVINCES_REQUIRED
		"coptic_citadel":
			return "%s; Transcendencja ≥%d; komplet frakcji, każda z napięciem <%d" % [
				_lands_rule(COPTIC_CITADEL_IDS, COPTIC_PROVINCES_REQUIRED, state),
				int(COPTIC_AXIS_D_REQUIRED), int(COPTIC_FACTION_TENSION_MAX)]
		"arabian_submission":
			return "%s; Dogmatyzm ≥%d, Hierarchia ≥%d, Synkretyzm ≤%d, Transcendencja ≥%d; liczba frakcji co najmniej %d" % [
				_province_names([ARABIAN_MEKKA_ID], state), int(ARABIAN_AXIS_A_REQUIRED), int(ARABIAN_AXIS_B_REQUIRED),
				int(ARABIAN_AXIS_C_MAX), int(ARABIAN_AXIS_D_REQUIRED), ARABIAN_ACTIVE_FACTIONS_REQUIRED]
		"slavic_sacred_groves":
			return "%s; Dogmatyzm ≤%d, Hierarchia ≤%d" % [
				_lands_rule(SLAVIC_SACRED_GROVES_IDS, SLAVIC_PROVINCES_REQUIRED, state),
				int(SLAVIC_AXIS_A_MAX), int(SLAVIC_AXIS_B_MAX)]
		"islam_caliphate":
			return _lands_rule([ISLAM_MEKKA_ID, ISLAM_JERUSALEM_ID], ISLAM_PROVINCES_REQUIRED, state)
		"east_christianity_pentarchy":
			return _province_names(EAST_CHRISTIANITY_IDS, state)
		"western_reformation":
			return "%s; prestiż ≥%d" % [
				_lands_rule([WESTERN_ROME_ID], WESTERN_PROVINCES_REQUIRED, state), WESTERN_PRESTIGE_REQUIRED]
	return ""

# Przez ile kolejnych tur trzeba utrzymać warunek; 0 = wystarczy go spełnić.
func victory_turns_required(reason: String) -> int:
	for counter: Dictionary in VICTORY_COUNTERS:
		if counter["reason"] == reason:
			return counter["required"]
	return 0

# Wymienione prowincje i próg liczony razem z nimi.
func _lands_rule(required_ids: Array, total: int, state: Node) -> String:
	return "%s; razem co najmniej %s" % [_province_names(required_ids, state), _counted(total, "prowincje", "prowincji")]

# Liczba z odmienionym słowem: „4 prowincje”, „5 prowincji”.
func _counted(n: int, few: String, many: String) -> String:
	var teen := n % 100 >= 12 and n % 100 <= 14
	return "%d %s" % [n, few if n % 10 >= 2 and n % 10 <= 4 and not teen else many]

# Licznik własnego zwycięstwa religii z progiem; {} = religia nie ma takiego albo odliczanie nie ruszyło.
func own_victory_countdown(religion: Religion, state: Node) -> Dictionary:
	var progress: Dictionary = state.victory_progress.get(religion.id, {})
	for counter: Dictionary in VICTORY_COUNTERS:
		var turns: int = progress.get(counter["counter"], 0)
		if counter["reason"] == UNIQUE_VICTORIES.get(religion.id, "") and turns > 0:
			return {"reason": counter["reason"], "turns": turns, "required": counter["required"]}
	return {}

func _province_names(province_ids: Array, state: Node) -> String:
	var names: Array[String] = []
	for id: String in province_ids:
		var province: Province = state.province_graph.get_province(id)
		names.append(id if province == null else province.display_name)
	return ", ".join(names)

# Wygrana obrona: po bitwie obrońca niczego nie stracił i sam nie padł. Wspólne z prestiżem za wojnę.
# Dotyczy wojny bez aneksji; po aneksji zwycięzcę wskazuje taker_id.
func is_defense_won(war: War, loser_id: String, annexed: int) -> bool:
	return _was_fought(war) and loser_id != war.defender_id and annexed == 0

func _was_fought(war: War) -> bool:
	return war.battles_won + war.battles_lost > 0

func _is_in_schism_grace(religion: Religion, state: Node) -> bool:
	return religion.parent_religion_id != "" \
			and state.current_turn - religion.birth_turn < SCHISM_GRACE_TURNS

func _set_outcome(state: Node, winner_id: String, reason: String) -> void:
	var outcome := GameOutcome.new()
	outcome.winner_id = winner_id
	outcome.reason = reason
	outcome.end_turn = state.current_turn
	outcome.ranking = compute_ranking(state, true)
	state.game_outcome = outcome

func update_flags(state: Node) -> void:
	# Spec §6 krok 2: ever_owned_province i ragnarok_triggered są trwałymi flagami
	# — raz ustawione nigdy nie resetują się. Pomijamy pokonane religie.
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		var owned_count: int = state.province_graph.provinces_with_owner(religion.id).size()
		if owned_count > 0 and not religion.ever_owned_province:
			religion.ever_owned_province = true
		# Ragnarök — tylko germanic_paganism, snapshot niepusty, jeszcze nie wytrigerowane
		if religion.id == "germanic_paganism" and not religion.ragnarok_triggered \
				and religion.starting_provinces_snapshot.size() > 0:
			var current_from_snapshot: int = 0
			for pid: String in religion.starting_provinces_snapshot:
				var p: Province = state.province_graph.get_province(pid)
				if p != null and p.owner == religion.id:
					current_from_snapshot += 1
			# Utracone >50% = obecnie kontrolowane ≤ snapshot.size() / 2 (integer division)
			if current_from_snapshot * 2 <= religion.starting_provinces_snapshot.size():
				religion.ragnarok_triggered = true

func update_counters(state: Node) -> void:
	# Spec §7: liczniki "przez N tur" — kumulatywne tylko po sobie, reset przy chwilowej utracie warunku.
	# Iterujemy religie z defeated_at_turn == -1; pokonane są pomijane.
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		_ensure_progress_entry(state.victory_progress, religion.id, {"domination_turns": 0, "prestige_hegemony_turns": 0, "dharma_turns": 0, "coptic_citadel_turns": 0, "arabian_submission_turns": 0, "slavic_sacred_groves_turns": 0, "holy_land_turns": 0, "zoroastrianism_renaissance_turns": 0, "islam_caliphate_turns": 0, "western_reformation_turns": 0, "east_christianity_pentarchy_turns": 0})
		_ensure_progress_entry(state.defeat_progress, religion.id, {"zero_provinces_turns": 0, "vassalage_turns": 0, "total_schism_turns": 0})
		var victory: Dictionary = state.victory_progress[religion.id]
		for counter: Dictionary in VICTORY_COUNTERS:
			if _counter_applies(counter, religion):
				_advance_counter(victory, counter["counter"], _condition_met(counter["reason"], religion, state))
		var defeat: Dictionary = state.defeat_progress[religion.id]
		for counter: Dictionary in DEFEAT_COUNTERS:
			_advance_counter(defeat, counter["counter"], _defeat_condition_met(counter["reason"], religion, state))

func _advance_counter(progress: Dictionary, counter: String, met: bool) -> void:
	if met:
		progress[counter] += 1
	else:
		progress[counter] = 0

func _counter_applies(counter: Dictionary, religion: Religion) -> bool:
	return counter["religion_id"] == "" or counter["religion_id"] == religion.id

# Predykaty tylko do odczytu, wspólne dla liczników i victory_progress_list.
# Zmieniasz warunek? Popraw też jego opis w victory_rule.
func _condition_met(reason: String, religion: Religion, state: Node) -> bool:
	match reason:
		"domination":
			var total: int = state.province_graph.all_provinces().size()
			return float(_owned_count(religion, state)) >= DOMINATION_PROVINCE_SHARE * total
		"prestige_hegemony":
			# Prestiż > 0, inaczej warunek byłby trywialny przy samych zerach. Jedyna niepokonana
			# religia spełnia go automatycznie (zamierzone).
			# Koszt świątyń liczy się po obu stronach porównania (spec 23, etap 9d-1).
			var renown := LandManager.new().renown(state, religion)
			return renown > 0 and renown >= PRESTIGE_HEGEMONY_RATIO * float(_second_highest_renown(state))
		"holy_land":
			return _holds_holy_land(religion, state)
		"hindu_dharma":
			return _owned_count(religion, state) >= HINDU_PROVINCES_REQUIRED
	return UNIQUE_GOALS.has(reason) and goal_gaps(reason, religion, state)["met"]

# Czego religii brakuje teraz do własnego zwycięstwa; reason musi być w UNIQUE_GOALS. Klucze: "met", "patron",
# "missing" (wymienione prowincje, których nie ma), "lands" i "total" (ile liczy się ziem i ile trzeba), "axes" (tylko
# niespełnione wpisy z UNIQUE_GOALS), "prestige", "factions" i "tension_below" (wymagana wartość, 0 = spełnione).
# Ziemie liczą się własne oraz bezpośrednich, niepokonanych wasali (spec 23, 9b-2). Kto sam ma patrona, niczego nie
# nalicza, więc jednej ziemi nie liczą dwie religie.
func goal_gaps(reason: String, religion: Religion, state: Node) -> Dictionary:
	var goal: Dictionary = UNIQUE_GOALS[reason]
	var lands := _realm_lands(religion, state)
	# Prowincja spoza mapy nie trafi na listę, więc warunek z nią jest niespełniony.
	var missing: Array[String] = []
	for id: String in goal["lands"]:
		if not id in lands:
			missing.append(id)
	var axes: Array = goal.get("axes", []).filter(func(axis: Array) -> bool:
		var value := religion.get_axis(axis[0])
		return value < axis[1] if axis[2] else value > axis[1])
	var tension_below: float = goal.get("tension_below", 0.0)
	var calm: bool = tension_below == 0.0 \
			or religion.factions.all(func(f: Faction) -> bool: return f.tension < tension_below)
	var gaps := {
		"patron": religion.suzerain_id != "",
		"missing": missing,
		"lands": lands.size(),
		"total": goal["total"],
		"axes": axes,
		"prestige": 0 if religion.prestige >= goal.get("prestige", 0) else goal["prestige"],
		"factions": 0 if religion.factions.size() >= goal.get("factions", 0) else goal["factions"],
		"tension_below": 0.0 if calm else tension_below,
	}
	gaps["met"] = not gaps["patron"] and missing.is_empty() and gaps["lands"] >= gaps["total"] and axes.is_empty() \
			and gaps["prestige"] == 0 and gaps["factions"] == 0 and calm
	return gaps

func _defeat_condition_met(reason: String, religion: Religion, state: Node) -> bool:
	match reason:
		"elimination":
			return _owned_count(religion, state) == 0
		"long_vassalage":
			return religion.suzerain_id != ""
		"total_schism":
			# Plan 13 §4: religie po schizmie mają < 3 frakcji, więc nie podlegają.
			return religion.factions.size() == 3 and religion.factions.all(
				func(f: Faction) -> bool: return f.tension >= SchismManager.PHASE3_THRESHOLD)
	return false

func _owned_count(religion: Religion, state: Node) -> int:
	return state.province_graph.provinces_with_owner(religion.id).size()

# Bez pokonanych; 0, gdy została jedna religia.
func _second_highest_renown(state: Node) -> int:
	var land := LandManager.new()
	var prestiges: Array[int] = []
	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn == -1:
			prestiges.append(land.renown(state, religion))
	prestiges.sort()
	return prestiges[-2] if prestiges.size() >= 2 else 0

func _realm_lands(religion: Religion, state: Node) -> Array[String]:
	var owners: Array[String] = [religion.id]
	for other: Religion in state.all_religions():
		if other.suzerain_id == religion.id and other.defeated_at_turn == -1:
			owners.append(other.id)
	var lands: Array[String] = []
	for province: Province in state.province_graph.all_provinces():
		if province.owner in owners:
			lands.append(province.id)
	return lands

func _ensure_progress_entry(dict: Dictionary, key: String, default: Dictionary) -> void:
	if not dict.has(key):
		dict[key] = {}
	dict[key].merge(default)	# uzupełnia brakujące liczniki, istniejących nie nadpisuje

func evaluate_universal_victory(religion: Religion, state: Node) -> String:
	# Spec §4.1: trzy uniwersalne warunki. Sprawdzane w fixed order.
	var vp: Dictionary = state.victory_progress.get(religion.id, {})

	# (1) Dominacja terytorialna
	if vp.get("domination_turns", 0) >= DOMINATION_TURNS_REQUIRED:
		return "domination"

	# (2) Hegemonia prestiżu
	if vp.get("prestige_hegemony_turns", 0) >= PRESTIGE_HEGEMONY_TURNS_REQUIRED:
		return "prestige_hegemony"

	# (3) Święta Ziemia
	if vp.get("holy_land_turns", 0) >= HOLY_LAND_TURNS_REQUIRED:
		return "holy_land"

	return ""

func _holds_holy_land(religion: Religion, state: Node) -> bool:
	# Prerequisite: religia musi mieć przynajmniej jedno własne święte miejsce.
	if religion.holy_sites.is_empty():
		return false
	# Wszystkie własne holy_sites pod kontrolą
	for site_id: String in religion.holy_sites:
		var p: Province = state.province_graph.get_province(site_id)
		if p == null or p.owner != religion.id:
			return false
	# Plus cudze święte miejsca, tylko we własnych prowincjach
	var foreign := 0
	for p: Province in state.province_graph.all_provinces():
		if p.is_holy_site and p.owner == religion.id and not religion.holy_sites.has(p.id):
			foreign += 1
	return foreign >= HOLY_LAND_FOREIGN_SITES_REQUIRED

func evaluate_unique_victory(religion: Religion, state: Node) -> String:
	# Spec §4.2: jeden unikalny warunek per religia (in-scope w Plan 12).
	# Warunki z licznikiem: wystarczy odczytać licznik, który prowadzi update_counters.
	var progress: Dictionary = state.victory_progress.get(religion.id, {})
	for counter: Dictionary in VICTORY_COUNTERS:
		if counter["religion_id"] == religion.id and progress.get(counter["counter"], 0) >= counter["required"]:
			return counter["reason"]
	match religion.id:
		"manichaeism":
			if religion.get_axis("C") >= MANICHAEISM_AXIS_C_REQUIRED \
					and religion.absorbed_idea_sources.size() >= MANICHAEISM_DISTINCT_SOURCES_REQUIRED:
				return "manichaeism_illumination"
		"judaism":
			if _judaism_return_satisfied(religion, state):
				return "judaism_return"
		"germanic_paganism":
			if _germanic_ragnarok_satisfied(religion, state):
				return "germanic_ragnarok"
		"buddhism":
			if _buddhism_middle_way_satisfied(religion, state):
				return "buddhism_middle_way"
	return ""

func _judaism_return_satisfied(religion: Religion, state: Node) -> bool:
	# Null guard: custom mapy mogą nie zawierać jerozolimy — wtedy warunek niespełniony.
	var jerusalem: Province = state.province_graph.get_province(JUDAISM_JERUSALEM_ID)
	if jerusalem == null or jerusalem.owner != religion.id:
		return false
	if state.province_graph.provinces_with_owner(religion.id).size() < JUDAISM_PROVINCES_REQUIRED:
		return false
	for f: Faction in religion.factions:
		if f.tension >= JUDAISM_FACTION_UNITY_TENSION_MAX:
			return false
	return true

func _germanic_ragnarok_satisfied(religion: Religion, state: Node) -> bool:
	if not religion.ragnarok_triggered:
		return false
	if religion.starting_provinces_snapshot.is_empty():
		return false
	for pid: String in religion.starting_provinces_snapshot:
		var p: Province = state.province_graph.get_province(pid)
		if p == null or p.owner != religion.id:
			return false
	return true

func _buddhism_middle_way_satisfied(religion: Religion, state: Node) -> bool:
	# Spec 13 §5.3: oś D (Transcendencja) >= BUDDHISM_AXIS_D_REQUIRED + ≥ BUDDHISM_DISTINCT_SOURCES_REQUIRED źródeł.
	# Analog Manicheism (oś C), Buddhism focused na D.
	if religion.get_axis("D") < BUDDHISM_AXIS_D_REQUIRED:
		return false
	return religion.absorbed_idea_sources.size() >= BUDDHISM_DISTINCT_SOURCES_REQUIRED

func evaluate_defeat(religion: Religion, state: Node) -> String:
	# Spec §5 (Plan 12) + Plan 13 §4: D1 → D3 → D2 (precedencja).
	# D1 elimination jest najdefinitywniejsza, D3 total_schism bardziej dramatyczna od D2 long_vassalage.
	if not religion.ever_owned_province:
		return ""
	var dp: Dictionary = state.defeat_progress.get(religion.id, {})
	if dp.get("zero_provinces_turns", 0) >= ELIMINATION_TURNS_REQUIRED:
		return "elimination"
	if dp.get("total_schism_turns", 0) >= SCHISM_TOTAL_TURNS_REQUIRED:
		return "total_schism"
	if dp.get("vassalage_turns", 0) >= VASSAL_DEFEAT_TURNS_REQUIRED:
		return "long_vassalage"
	return ""

func compute_ranking(state: Node, exclude_defeated: bool = true) -> Array:
	var entries: Array = []
	for r: Religion in state.all_religions():
		if exclude_defeated and r.defeated_at_turn != -1:
			continue
		entries.append({
			"religion_id": r.id,
			"prestige": r.prestige,
			"provinces": state.province_graph.provinces_with_owner(r.id).size(),
		})
	# DESC po prestiżu, tie-break po id ASC
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["prestige"] != b["prestige"]:
			return a["prestige"] > b["prestige"]
		return a["religion_id"] < b["religion_id"]
	)
	return entries
