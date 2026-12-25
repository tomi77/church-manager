class_name UIConstants
extends RefCounted

const TENSION_ALERT_THRESHOLD: float = 80.0

const COLOR_WARS_ACTIVE: Color = Color(1.0, 0.4, 0.4)
const COLOR_WARS_IDLE: Color = Color(0.7, 0.7, 0.7)

const COLOR_TAB_ACTIVE: Color = Color(1.0, 1.0, 1.0)
const COLOR_TAB_INACTIVE: Color = Color(0.88, 0.88, 0.88)

const COLOR_LIST_ITEM_SELECTED: Color = Color(1.1, 1.1, 1.1)
const COLOR_LIST_ITEM_DEFAULT: Color = Color(1.0, 1.0, 1.0)

const COLOR_PICKER_SELECTED: Color = Color(0.4, 1.0, 0.4)
const COLOR_PICKER_UNSELECTED: Color = Color(0.7, 0.7, 0.7)

# Paleta religii (per spec 06 sekcja 3 — kolor wielokąta na mapie)
const RELIGION_COLORS: Dictionary = {
	"islam": Color("285544"),
	"western_christianity": Color("305778"),
	"eastern_christianity": Color("683e65"),
	"judaism": Color("756025"),
	"zoroastrianism": Color("884b2d"),
	"coptic_christianity": Color("4c6056"),
	"manichaeism": Color("694d77"),
	"arabian_paganism": Color("80633b"),
	"hinduism": Color("843e38"),
	"buddhism": Color("30666a"),
	"germanic_paganism": Color("5b6536"),
	"slavic_paganism": Color("3b6140"),
}
const RELIGION_COLOR_DEFAULT: Color = Color(0.3, 0.3, 0.3)

# Mapa: rozmiary i kolory węzłów
const MAP_NODE_SIZE: Vector2 = Vector2(112, 44)
const MAP_NODE_OUTLINE_SELECTED: Color = Color(1.0, 1.0, 1.0)
const MAP_NODE_OUTLINE_DEFAULT: Color = Color("c3a576")
const MAP_NODE_OUTLINE_WIDTH_SELECTED: float = 3.0
const MAP_NODE_OUTLINE_WIDTH_DEFAULT: float = 1.0
const MAP_EDGE_WIDTH: float = 2.0
const MAP_EDGE_COLOR: Color = Color("8c7957")

static func religion_color(religion_id: String) -> Color:
	if RELIGION_COLORS.has(religion_id):
		return RELIGION_COLORS[religion_id]
	# Schizma ("<rodzic>_<frakcja>_schizma") dziedziczy kolor rodzica.
	for key: String in RELIGION_COLORS:
		if religion_id.begins_with(key + "_"):
			return RELIGION_COLORS[key]
	return RELIGION_COLOR_DEFAULT

# Kolory akcentu religii (per spec 06 sekcja 3 — outline radaru, obrysy, akcenty)
const RELIGION_ACCENT_COLORS: Dictionary = {
	"islam": Color("5aaa5a"),
	"western_christianity": Color("83b8e3"),
	"eastern_christianity": Color("d59ac7"),
	"judaism": Color("bbaa00"),
	"zoroastrianism": Color("cc7a1a"),
	"coptic_christianity": Color("4aaa6a"),
	"manichaeism": Color("cc55cc"),
	"arabian_paganism": Color("dd9922"),
	"hinduism": Color("ee5533"),
	"buddhism": Color("33bbcc"),
	"germanic_paganism": Color("88cc44"),
	"slavic_paganism": Color("55bb88"),
}
const RELIGION_ACCENT_COLOR_DEFAULT: Color = Color(0.7, 0.7, 0.7)

static func religion_accent_color(religion_id: String) -> Color:
	if RELIGION_ACCENT_COLORS.has(religion_id):
		return RELIGION_ACCENT_COLORS[religion_id]
	for key: String in RELIGION_ACCENT_COLORS:
		if religion_id.begins_with(key + "_"):
			return RELIGION_ACCENT_COLORS[key]
	return RELIGION_ACCENT_COLOR_DEFAULT

# Trait info — 12 wpisów, wiernie zsumaryzowane z 05-religion-profiles-design.md
const TRAIT_INFO: Dictionary = {
	"umma": {
		"name": "Umma",
		"description": "Próg CB Dżihadu obniżony o dodatkowe −5 (łącznie −15). Kontrola Mekki: każda prowincja Islamu globalnie +1 prestiż/turę.",
	},
	"caesaropapism": {
		"name": "Cezaropapizm",
		"description": "Cesarz może zwołać Sobór raz na epokę za darmo. Napięcie przegranej frakcji ×2.",
	},
	"apostolic_succession": {
		"name": "Sukcesja Apostolska",
		"description": "Klienci uznający Rzym jako patrona: −10% odporności na Synkretyzm. Rzym zyskuje +5 prestiżu za każde nowe Uznanie.",
	},
	"diaspora": {
		"name": "Diaspora",
		"description": "Prowincje utracone nadal generują +1 prestiż/turę. Synagogi w obcych prowincjach (10 złota): +0.5 presji/turę.",
	},
	"sassanian_resurrection": {
		"name": "Zmartwychwstanie Saszańskie",
		"description": "Przy <5 prowincjach: pasywna presja sąsiedzka ×2. Kontrola persepolis: +10% Modyfikator CB we wszystkich kampaniach.",
	},
	"desert_memory": {
		"name": "Pamięć Pustynna",
		"description": "Akcja [Ojciec Pustyni] (15 prestiżu): mnich do prowincji w odległości do 3 kroków grafu. Po 5 turach +20 presji jednorazowo.",
	},
	"radical_syncretism": {
		"name": "Synkretyzm Radykalny",
		"description": "Akcja [Zaakceptuj Ideę] bez kosztu prestiżu. Może absorbować doktryny od 2 religii naraz. +5 napięcia Wybranych.",
	},
	"tribal_pluralism": {
		"name": "Pluralizm Plemienny",
		"description": "Misjonarze bez limitu liczby. 40% szansy „schizmy plemiennej\" przy każdym zdobyciu nowej prowincji.",
	},
	"dharma_and_varna": {
		"name": "Dharma i Varna",
		"description": "Immunizacja na obowiązkowe CB doktrynalne. Prowincja kontrolowana 10+ tur: +2 żywność. Konwersja przez najeźdźcę: +20% kosztu presji.",
	},
	"middle_way": {
		"name": "Środkowa Droga",
		"description": "Immunizacja na obowiązkowe CB doktrynalne. Akcja [Dharma-Yatra] (25 prestiżu): pielgrzymi przez do 5 kroków grafu.",
	},
	"ragnarok": {
		"name": "Ragnarök",
		"description": "Po utracie >50% prowincji startowych: tryb [Zmierzch Bogów] — Modyfikator CB +20%, zmęczenie wojenne narasta 50% wolniej.",
	},
	"blood_and_soil": {
		"name": "Ziemia i Krew",
		"description": "Prowincje góry/pustynia/żyzne: +1 żywność extra. Atak na słowiańską prowincję: dodatkowe −10% siły najeźdźcy.",
	},
}

# Doctrine info — 8 wpisów, parytet z DoctrineManager.AXIS_THRESHOLDS (test_doctrine_info_parity.gd)
const DOCTRINE_INFO: Dictionary = {
	"dogma_canon": {
		"name": "Kanon Doktrynalny",
		"axis": "A", "op": "min", "threshold": 75.0,
		"description": "Ortodoksja chroni przed obcymi ideami.",
	},
	"mystical_revelation": {
		"name": "Objawienie Mistyczne",
		"axis": "A", "op": "max", "threshold": 25.0,
		"description": "Mistyczna interpretacja otwiera nowe doktryny.",
	},
	"papal_interdicts": {
		"name": "Papieskie Interdykty",
		"axis": "B", "op": "min", "threshold": 75.0,
		"description": "Hierarchia może rzucać Interdykt.",
	},
	"popular_council": {
		"name": "Sobór Ludowy",
		"axis": "B", "op": "max", "threshold": 25.0,
		"description": "Egalitarne sobory tańsze o połowę.",
	},
	"ecumenism": {
		"name": "Ekumenizm",
		"axis": "C", "op": "min", "threshold": 75.0,
		"description": "Łatwiejsza absorpcja doktryn obcych religii.",
	},
	"fusion_rite": {
		"name": "Obrzęd Fuzji",
		"axis": "C", "op": "min", "threshold": 75.0,
		"description": "Możliwa fuzja z religią synkretyczną.",
	},
	"inquisition": {
		"name": "Inkwizycja",
		"axis": "C", "op": "max", "threshold": 25.0,
		"description": "Schizmy odpierane brutalnie.",
	},
	"anathema": {
		"name": "Klątwa",
		"axis": "C", "op": "max", "threshold": 25.0,
		"description": "Można rzucić klątwę na heretyka.",
	},
}

# Faction phase colors — keys 0..3 muszą pokrywać wartości SchismManager.get_phase()
# Test parytetu: tests/ui/test_faction_phase_parity.gd
const FACTION_PHASE_COLORS: Dictionary = {
	0: Color(0.3, 0.7, 0.3),	# zielony — spokój (<40)
	1: Color(0.85, 0.7, 0.15),	# żółty — ruch heretycki (40..64)
	2: Color(0.95, 0.55, 0.1),	# pomarańczowy — odpływ wiernych (65..84)
	3: Color(0.85, 0.2, 0.2),	# czerwony — pełna schizma (>=85)
}

# Etykiety faz — kapitalizacja: wielka pierwsza litera, fraza po dwukropku z małej.
const FACTION_PHASE_LABELS: Dictionary = {
	0: "Spokój",
	1: "Faza 1: ruch heretycki",
	2: "Faza 2: odpływ wiernych",
	3: "Faza 3: pełna schizma",
}

# Bieguny osi (spec 01 §1): direction=+1 = wartość 100, direction=-1 = wartość 0.
# Spójne z Religion.shift_axis (mnoży delta * direction) i SchismManager.respond_dialoguj.
const AXIS_POLE_NAMES: Dictionary = {
	"A": {1: "Dogmatyzm",     -1: "Mistycyzm"},
	"B": {1: "Hierarchia",    -1: "Równouprawnienie"},
	"C": {1: "Synkretyzm",    -1: "Ekskluzywizm"},
	"D": {1: "Transcendencja", -1: "Doczesność"},
}

# Nazwy casus belli; parytet z WarManager.CB_BONUS (tests/ui/test_casus_belli_labels.gd).
const CASUS_BELLI_LABELS: Dictionary = {
	"krucjata": "Krucjata",
	"dzihad": "Dżihad",
	"wojna_sprawiedliwa": "Wojna sprawiedliwa",
	"nawrocenie_mieczem": "Nawrócenie mieczem",
	"stlumienie_herezji": "Stłumienie herezji",
	"rewanz": "Rewanż",
	"border_dispute": "Spór graniczny",
}

static func casus_belli_label(cb: String) -> String:
	return CASUS_BELLI_LABELS.get(cb, cb)

static func province_names(province_ids: Array, state: Node) -> String:
	var names: Array[String] = []
	for id: String in province_ids:
		names.append(state.province_graph.get_province(id).display_name)
	return ", ".join(names)

# Biernik: „za 1 turę”, „za 3 tury”, „za 12 tur”.
static func turns_text(n: int) -> String:
	if n == 1:
		return "1 turę"
	var teen: bool = n % 100 >= 12 and n % 100 <= 14
	return "%d %s" % [n, "tury" if n % 10 >= 2 and n % 10 <= 4 and not teen else "tur"]

# „Transcendencja o 6.0”: biegun, w którego stronę idzie oś, i wielkość zmiany.
static func axis_shift_text(axis: String, delta: float) -> String:
	return "%s o %.1f" % [AXIS_POLE_NAMES[axis][1 if delta > 0.0 else -1], absf(delta)]

# Skutek zmiany osi dla frakcji; preview z DoctrineManager.preview_shift.
static func angered_text(preview: Array[Dictionary]) -> String:
	var names: Array[String] = []
	for entry: Dictionary in preview:
		if entry["angered"]:
			names.append("%s (napięcie %+.1f/turę)" % [entry["faction"].display_name, entry["per_turn"]])
	return "Żadna frakcja się nie zdenerwuje." if names.is_empty() else "Zdenerwuje: %s." % ", ".join(names)

# Wspólne tokeny oprawy i geometrii interfejsu.
const COLOR_INK: Color = Color("171d1b")
const COLOR_PARCHMENT: Color = Color("cbbb97")
const COLOR_ORNAMENT: Color = Color("887653")
const COLOR_GOLD: Color = Color("d5b875")
const COLOR_MUTED: Color = Color("b9ae98")
const COLOR_DANGER: Color = Color("ff9a79")
const COLOR_RADAR_GRID: Color = Color("534b3d")
const COLOR_RADAR_AXIS: Color = Color("887653")
const COLOR_MODAL_DIM: Color = Color(0.03, 0.04, 0.03, 0.8)
const MAP_CANVAS_SIZE: Vector2 = Vector2(1160, 590)
const CARD_SIZE: Vector2 = Vector2(240, 150)
const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")

static func tension_style(phase: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = THEME.get_stylebox("fill", "ProgressBar").duplicate()
	style.bg_color = FACTION_PHASE_COLORS.get(phase, COLOR_MUTED)
	return style
