class_name VictoryManager
extends RefCounted

# Stateless manager sprawdzający warunki zwycięstwa i przegranej.
# Spec: docs/superpowers/specs/12-victory-conditions-design.md
# Wywoływany przez TurnManager.process_turn na końcu, po state.advance_turn().

# === Stałe uniwersalne — kalibracja do mapy historycznej (26 prowincji po Plan 17) ===

const TURN_LIMIT := 200								# hard cap; po tym tura wygrywa religia z najwyższym prestiżem
const DOMINATION_PROVINCE_SHARE := 0.5				# ≥50% wszystkich prowincji
const DOMINATION_TURNS_REQUIRED := 3				# kolejnych tur ze spełnionym progiem dominacji
const PRESTIGE_HEGEMONY_RATIO := 2.0				# prestiż ≥ 2× drugiej najwyższej
const PRESTIGE_HEGEMONY_TURNS_REQUIRED := 10		# kolejnych tur ze spełnionym progiem hegemonii
const HOLY_LAND_TURNS_REQUIRED := 20				# kolejnych tur z kompletem świętych miejsc (spec 23)
const ELIMINATION_TURNS_REQUIRED := 5				# 0 prowincji przez N kolejnych tur (D1)
const VASSAL_DEFEAT_TURNS_REQUIRED := 20			# suzerain_id != "" przez N kolejnych tur (D2)
const SCHISM_GRACE_TURNS := 10						# nowa religia ze schizmy nie może wygrać przez N tur

# === Stałe unikalne per religia ===

const JUDAISM_PROVINCES_REQUIRED := 4
const JUDAISM_JERUSALEM_ID := "jerozolima"
const JUDAISM_FACTION_UNITY_TENSION_MAX := 30.0

const ZOROASTRIANISM_PROVINCES_REQUIRED := 3
const ZOROASTRIANISM_PERSEPOLIS_ID := "persepolis"
const ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED := 20	# trwałość warunków przez 20 tur (spec 23)

const ISLAM_PROVINCES_REQUIRED := 5
const ISLAM_MEKKA_ID := "mekka"
const ISLAM_JERUSALEM_ID := "jerozolima"

const EAST_CHRISTIANITY_VASSALS_REQUIRED := 3

const MANICHAEISM_AXIS_C_REQUIRED := 90.0
const MANICHAEISM_DISTINCT_SOURCES_REQUIRED := 4

# === Plan 13: schizma totalna (D3 defeat) ===
const SCHISM_TOTAL_TURNS_REQUIRED := 2				# trzy frakcje w fazie 3 przez N tur → defeat

# === Plan 13: unikalne warunki — Western Christianity ===
const WESTERN_ROME_ID := "rzym"
const WESTERN_VASSALS_REQUIRED := 4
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
const COPTIC_AXIS_D_REQUIRED := 85.0					# axis D (Transcendencja) — Coptic startuje 70, lift +15
const COPTIC_FACTION_TENSION_MAX := 50.0				# wszystkie 3 frakcje < 50 (poniżej phase 1)
const COPTIC_CITADEL_TURNS_REQUIRED := 20				# trwałość 6 warunków przez 20 tur

# === Plan 16: unikalne warunki — Arabian Paganism (Przyjęcie Islamu) ===
const ARABIAN_MEKKA_ID := "mekka"
const ARABIAN_AXIS_A_REQUIRED := 65.0					# Islam reference 70 — margin 5
const ARABIAN_AXIS_B_REQUIRED := 60.0					# Islam reference 65 — margin 5
const ARABIAN_AXIS_C_MAX := 35.0						# Islam reference 30 — margin 5 (próg górny)
const ARABIAN_AXIS_D_REQUIRED := 70.0					# Islam reference 75 — margin 5
const ARABIAN_ACTIVE_FACTIONS_REQUIRED := 3				# wszystkie 3 startowe frakcje muszą żyć (brak schizmy)
const ARABIAN_SUBMISSION_TURNS_REQUIRED := 15			# trwałość 6 warunków przez 15 tur

# === Plan 17: unikalne warunki — Slavic Paganism (Ziemia Świętych Gajów) ===
const SLAVIC_SACRED_GROVES_IDS: Array[String] = ["arkona", "gnieszno", "morawy", "panonia", "gardariki", "nowogrod", "kijow"]
const SLAVIC_AXIS_A_MAX := 30.0							# anti-dogmatism preserved (start 20, próg 30)
const SLAVIC_AXIS_B_MAX := 30.0							# anti-hierarchy preserved (start 25, próg 30)
const SLAVIC_SACRED_GROVES_TURNS_REQUIRED := 20			# trwałość 9 warunków przez 20 tur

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

	# Krok 6: turn limit fallback. Gdy ranking pusty (wszyscy pokonani), wciąż ustaw outcome
	# z pustym winner_id — inaczej TurnManager wpada w nieskończoną pętlę po TURN_LIMIT.
	if state.current_turn >= TURN_LIMIT:
		var ranking := compute_ranking(state, true)
		var winner_id: String = ranking[0]["religion_id"] if ranking.size() > 0 else ""
		_set_outcome(state, winner_id, "turn_limit")

# Spec 23: wygrana wojna. loser_id == "" przy pokoju bez wymuszonej porażki.
# Bez bitwy nie liczy się ani obrona, ani wymuszona porażka obrońcy.
func record_war_result(war: War, loser_id: String, annexed: int, state: Node) -> void:
	var defender: Religion = state.get_religion(war.defender_id)
	var fought := war.battles_won + war.battles_lost > 0
	if defender != null and fought and loser_id != war.defender_id and annexed == 0:
		defender.homeland_secured = true
	var attacker: Religion = state.get_religion(war.attacker_id)
	if attacker != null and loser_id != war.attacker_id and (annexed > 0 or (fought and loser_id == war.defender_id)):
		attacker.homeland_secured = true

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
	var total_provinces: int = state.province_graph.all_provinces().size()
	var domination_threshold: float = DOMINATION_PROVINCE_SHARE * total_provinces

	# Drugi najwyższy prestiż (potrzebny do warunku Hegemonia Prestiżu).
	# Pomijamy pokonane religie ze second_highest.
	var prestiges: Array = []
	for r: Religion in state.all_religions():
		if r.defeated_at_turn == -1:
			prestiges.append(r.prestige)
	prestiges.sort()
	prestiges.reverse()
	var second_highest: int = prestiges[1] if prestiges.size() >= 2 else 0

	for religion: Religion in state.all_religions():
		if religion.defeated_at_turn != -1:
			continue
		_ensure_progress_entry(state.victory_progress, religion.id, {"domination_turns": 0, "prestige_hegemony_turns": 0, "dharma_turns": 0, "coptic_citadel_turns": 0, "arabian_submission_turns": 0, "slavic_sacred_groves_turns": 0, "holy_land_turns": 0, "zoroastrianism_renaissance_turns": 0})
		_ensure_progress_entry(state.defeat_progress, religion.id, {"zero_provinces_turns": 0, "vassalage_turns": 0, "total_schism_turns": 0})

		# Dominacja
		var owned: int = state.province_graph.provinces_with_owner(religion.id).size()
		if float(owned) >= domination_threshold:
			state.victory_progress[religion.id]["domination_turns"] += 1
		else:
			state.victory_progress[religion.id]["domination_turns"] = 0

		# Hegemonia prestiżu
		var has_hegemony: bool = religion.prestige >= PRESTIGE_HEGEMONY_RATIO * float(second_highest)
		# Edge case: jedna religia w grze → second_highest = 0, każda > 0 spełnia automatycznie.
		# To jest zamierzone — gdy zostaje tylko jedna religia, wygrywa hegemonią natychmiast.
		# Dodatkowy guard: hegemonia wymaga prestiżu > 0 (inaczej trywialnie spełnione przy wszystkich 0).
		if has_hegemony and religion.prestige > 0:
			state.victory_progress[religion.id]["prestige_hegemony_turns"] += 1
		else:
			state.victory_progress[religion.id]["prestige_hegemony_turns"] = 0

		# Spec 23: Święta Ziemia — komplet własnych świętych miejsc + co najmniej jedno cudze.
		if _holds_holy_land(religion, state):
			state.victory_progress[religion.id]["holy_land_turns"] += 1
		else:
			state.victory_progress[religion.id]["holy_land_turns"] = 0

		# Spec 23: Renesans Saszański — Persepolis + ≥ ZOROASTRIANISM_PROVINCES_REQUIRED prowincji.
		if religion.id == "zoroastrianism":
			if _holds_renaissance_lands(religion, state):
				state.victory_progress[religion.id]["zoroastrianism_renaissance_turns"] += 1
			else:
				state.victory_progress[religion.id]["zoroastrianism_renaissance_turns"] = 0

		# Plan 13 §5.2: hindu dharma — kontrola ≥ HINDU_PROVINCES_REQUIRED prowincji.
		# Tylko Hinduizm — inne religie mają default 0 i nie podlegają.
		if religion.id == "hinduism":
			if owned >= HINDU_PROVINCES_REQUIRED:
				state.victory_progress[religion.id]["dharma_turns"] += 1
			else:
				state.victory_progress[religion.id]["dharma_turns"] = 0

		# Plan 14 §5.5: coptic_citadel_turns — kontrola 3 prowincji + axis D + faction unity; spec 23: + homeland_secured.
		if religion.id == "coptic_christianity":
			var citadel_active: bool = _update_homeland_secured(religion, COPTIC_CITADEL_IDS, state) \
					and _owns_all(religion, COPTIC_CITADEL_IDS, state)
			if religion.get_axis("D") < COPTIC_AXIS_D_REQUIRED:
				citadel_active = false
			elif religion.factions.size() < 3:
				citadel_active = false
			else:
				for f: Faction in religion.factions:
					if f.tension >= COPTIC_FACTION_TENSION_MAX:
						citadel_active = false
						break
			if citadel_active:
				state.victory_progress[religion.id]["coptic_citadel_turns"] += 1
			else:
				state.victory_progress[religion.id]["coptic_citadel_turns"] = 0

		# Plan 16 §4.5: arabian_submission_turns — kontrola mekki + axes islamskie + faction survival.
		if religion.id == "arabian_paganism":
			var submission_active: bool = true
			# Warunek 1: kontrola mekki (null guard).
			var mekka: Province = state.province_graph.get_province(ARABIAN_MEKKA_ID)
			if mekka == null or mekka.owner != religion.id:
				submission_active = false
			# Warunki 2-5: osie islamskie.
			elif religion.get_axis("A") < ARABIAN_AXIS_A_REQUIRED:
				submission_active = false
			elif religion.get_axis("B") < ARABIAN_AXIS_B_REQUIRED:
				submission_active = false
			elif religion.get_axis("C") > ARABIAN_AXIS_C_MAX:
				submission_active = false
			elif religion.get_axis("D") < ARABIAN_AXIS_D_REQUIRED:
				submission_active = false
			# Warunek 6: faction survival.
			elif religion.factions.size() < ARABIAN_ACTIVE_FACTIONS_REQUIRED:
				submission_active = false
			if submission_active:
				state.victory_progress[religion.id]["arabian_submission_turns"] += 1
			else:
				state.victory_progress[religion.id]["arabian_submission_turns"] = 0

		# Plan 17 §5.5: slavic_sacred_groves_turns — kontrola 7 prowincji + osie preserved.
		if religion.id == "slavic_paganism":
			# Warunek 1: kontrola wszystkich 7 prowincji.
			var groves_active: bool = _update_homeland_secured(religion, SLAVIC_SACRED_GROVES_IDS, state) \
					and _owns_all(religion, SLAVIC_SACRED_GROVES_IDS, state)
			# Warunki 2-3: osie A i B preserved (tylko jeśli groves_active wciąż true).
			if groves_active and religion.get_axis("A") > SLAVIC_AXIS_A_MAX:
				groves_active = false
			if groves_active and religion.get_axis("B") > SLAVIC_AXIS_B_MAX:
				groves_active = false
			if groves_active:
				state.victory_progress[religion.id]["slavic_sacred_groves_turns"] += 1
			else:
				state.victory_progress[religion.id]["slavic_sacred_groves_turns"] = 0

		# Defeat counters
		if owned == 0:
			state.defeat_progress[religion.id]["zero_provinces_turns"] += 1
		else:
			state.defeat_progress[religion.id]["zero_provinces_turns"] = 0

		if religion.suzerain_id != "":
			state.defeat_progress[religion.id]["vassalage_turns"] += 1
		else:
			state.defeat_progress[religion.id]["vassalage_turns"] = 0

		# Plan 13 §4: total_schism — wszystkie 3 frakcje w fazie 3 (tension >= PHASE3_THRESHOLD).
		# Religie ze schism mają < 3 frakcji (utracona została do nowej religii) — wtedy guard fail.
		var all_phase_3: bool = religion.factions.size() == 3
		if all_phase_3:
			for f: Faction in religion.factions:
				if f.tension < SchismManager.PHASE3_THRESHOLD:
					all_phase_3 = false
					break
		if all_phase_3:
			state.defeat_progress[religion.id]["total_schism_turns"] += 1
		else:
			state.defeat_progress[religion.id]["total_schism_turns"] = 0

# Spec 23: flagę ustawia też record_war_result. Na starcie Słowianie i Koptowie mają dokładnie
# swoje prowincje z listy, więc każda inna jest zdobyczą.
func _update_homeland_secured(religion: Religion, homeland_ids: Array[String], state: Node) -> bool:
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if not homeland_ids.has(province.id):
			religion.homeland_secured = true
	return religion.homeland_secured

# Null guard: custom mapy mogą nie zawierać którejś prowincji — wtedy warunek niespełniony.
func _owns_all(religion: Religion, province_ids: Array[String], state: Node) -> bool:
	for id: String in province_ids:
		var province: Province = state.province_graph.get_province(id)
		if province == null or province.owner != religion.id:
			return false
	return true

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
	# Plus ≥1 cudze święte miejsce
	for p: Province in state.province_graph.all_provinces():
		if p.is_holy_site and p.owner == religion.id and not religion.holy_sites.has(p.id):
			return true
	return false

func evaluate_unique_victory(religion: Religion, state: Node) -> String:
	# Spec §4.2: jeden unikalny warunek per religia (in-scope w Plan 12).
	match religion.id:
		"manichaeism":
			if religion.get_axis("C") >= MANICHAEISM_AXIS_C_REQUIRED \
					and religion.absorbed_idea_sources.size() >= MANICHAEISM_DISTINCT_SOURCES_REQUIRED:
				return "manichaeism_illumination"
		"judaism":
			if _judaism_return_satisfied(religion, state):
				return "judaism_return"
		"zoroastrianism":
			if _zoroastrianism_renaissance_satisfied(religion, state):
				return "zoroastrianism_renaissance"
		"eastern_christianity":
			if _east_christianity_pentarchy_satisfied(religion, state):
				return "east_christianity_pentarchy"
		"islam":
			if _islam_caliphate_satisfied(religion, state):
				return "islam_caliphate"
		"germanic_paganism":
			if _germanic_ragnarok_satisfied(religion, state):
				return "germanic_ragnarok"
		"western_christianity":
			if _western_reformation_satisfied(religion, state):
				return "western_reformation"
		"hinduism":
			if _hindu_dharma_satisfied(religion, state):
				return "hindu_dharma"
		"buddhism":
			if _buddhism_middle_way_satisfied(religion, state):
				return "buddhism_middle_way"
		"coptic_christianity":
			if _coptic_citadel_satisfied(religion, state):
				return "coptic_citadel"
		"arabian_paganism":
			if _arabian_submission_satisfied(religion, state):
				return "arabian_submission"
		"slavic_paganism":
			if _slavic_sacred_groves_satisfied(religion, state):
				return "slavic_sacred_groves"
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

func _zoroastrianism_renaissance_satisfied(religion: Religion, state: Node) -> bool:
	var vp: Dictionary = state.victory_progress.get(religion.id, {})
	return vp.get("zoroastrianism_renaissance_turns", 0) >= ZOROASTRIANISM_RENAISSANCE_TURNS_REQUIRED

func _holds_renaissance_lands(religion: Religion, state: Node) -> bool:
	# Null guard: custom mapy mogą nie zawierać persepolis.
	var persepolis: Province = state.province_graph.get_province(ZOROASTRIANISM_PERSEPOLIS_ID)
	if persepolis == null or persepolis.owner != religion.id:
		return false
	return state.province_graph.provinces_with_owner(religion.id).size() >= ZOROASTRIANISM_PROVINCES_REQUIRED

func _east_christianity_pentarchy_satisfied(religion: Religion, state: Node) -> bool:
	var vassal_count: int = 0
	for r: Religion in state.all_religions():
		if r.suzerain_id == religion.id:
			vassal_count += 1
	return vassal_count >= EAST_CHRISTIANITY_VASSALS_REQUIRED

func _islam_caliphate_satisfied(religion: Religion, state: Node) -> bool:
	# Null guard: custom mapy mogą nie zawierać mekki lub jerozolimy.
	var mekka: Province = state.province_graph.get_province(ISLAM_MEKKA_ID)
	if mekka == null or mekka.owner != religion.id:
		return false
	var jerusalem: Province = state.province_graph.get_province(ISLAM_JERUSALEM_ID)
	if jerusalem == null or jerusalem.owner != religion.id:
		return false
	return state.province_graph.provinces_with_owner(religion.id).size() >= ISLAM_PROVINCES_REQUIRED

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

func _western_reformation_satisfied(religion: Religion, state: Node) -> bool:
	# Spec 13 §5.1: kontrola Rzymu + ≥ WESTERN_VASSALS_REQUIRED wasali + prestiż ≥ WESTERN_PRESTIGE_REQUIRED.
	var rome: Province = state.province_graph.get_province(WESTERN_ROME_ID)
	if rome == null or rome.owner != religion.id:
		return false
	if religion.prestige < WESTERN_PRESTIGE_REQUIRED:
		return false
	var vassal_count: int = 0
	for r: Religion in state.all_religions():
		if r.suzerain_id == religion.id:
			vassal_count += 1
	return vassal_count >= WESTERN_VASSALS_REQUIRED

func _hindu_dharma_satisfied(religion: Religion, state: Node) -> bool:
	# Spec 13 §5.2: kontrola ≥ HINDU_PROVINCES_REQUIRED prowincji przez ≥ HINDU_DHARMA_TURNS_REQUIRED kolejnych tur.
	# Counter dharma_turns aktualizowany w update_counters (Plan 13 Task 3).
	var vp: Dictionary = state.victory_progress.get(religion.id, {})
	return vp.get("dharma_turns", 0) >= HINDU_DHARMA_TURNS_REQUIRED

func _buddhism_middle_way_satisfied(religion: Religion, state: Node) -> bool:
	# Spec 13 §5.3: oś D (Transcendencja) >= BUDDHISM_AXIS_D_REQUIRED + ≥ BUDDHISM_DISTINCT_SOURCES_REQUIRED źródeł.
	# Analog Manicheism (oś C), Buddhism focused na D.
	if religion.get_axis("D") < BUDDHISM_AXIS_D_REQUIRED:
		return false
	return religion.absorbed_idea_sources.size() >= BUDDHISM_DISTINCT_SOURCES_REQUIRED

func _coptic_citadel_satisfied(religion: Religion, state: Node) -> bool:
	# Counter coptic_citadel_turns aktualizowany w update_counters (Plan 14 Task 4).
	# Helper reads tylko counter — faktyczne 6 warunków waliduje update_counters,
	# co gwarantuje że "20 tur" nie da się "udać" w jednej turze.
	var vp: Dictionary = state.victory_progress.get(religion.id, {})
	return vp.get("coptic_citadel_turns", 0) >= COPTIC_CITADEL_TURNS_REQUIRED

func _arabian_submission_satisfied(religion: Religion, state: Node) -> bool:
	# Plan 16 §4.6: counter arabian_submission_turns aktualizowany w update_counters.
	# Pattern z _hindu_dharma_satisfied i _coptic_citadel_satisfied.
	var vp: Dictionary = state.victory_progress.get(religion.id, {})
	return vp.get("arabian_submission_turns", 0) >= ARABIAN_SUBMISSION_TURNS_REQUIRED

func _slavic_sacred_groves_satisfied(religion: Religion, state: Node) -> bool:
	# Plan 17 §5.6: counter slavic_sacred_groves_turns aktualizowany w update_counters.
	# Pattern z _arabian_submission_satisfied i _coptic_citadel_satisfied.
	var vp: Dictionary = state.victory_progress.get(religion.id, {})
	return vp.get("slavic_sacred_groves_turns", 0) >= SLAVIC_SACRED_GROVES_TURNS_REQUIRED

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
