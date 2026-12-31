class_name UIConstants
extends RefCounted

const TENSION_ALERT_THRESHOLD: float = 80.0
const TARGET_DEFEATED_TEXT: String = "Ta religia już przegrała."

const COLOR_WARS_ACTIVE: Color = Color(1.0, 0.4, 0.4)
const COLOR_WARS_IDLE: Color = Color(0.7, 0.7, 0.7)

# Paleta religii (spec 06, sekcja 3): kolory w panelach. Ziemie na mapie mają MAP_COLORS.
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

# Mapa: rozmiar węzła miasta razem z nazwą, w pikselach ekranu
const MAP_NODE_SIZE: Vector2 = Vector2(112, 48)

# Kolory ziem na pergaminie: jaśniejsze niż paleta paneli i wyraźnie różne od siebie.
const MAP_COLORS: Dictionary = {
	"islam": Color("2f7a55"),
	"western_christianity": Color("3a689c"),
	"eastern_christianity": Color("7a4a86"),
	"zoroastrianism": Color("b5522f"),
	"coptic_christianity": Color("4f7a78"),
	"arabian_paganism": Color("8f5e1f"),
	"slavic_paganism": Color("5c8038"),
}

# Schizma ma jaśniejszy kolor rodzica, żeby dało się ją od niego odróżnić.
static func map_color(religion_id: String) -> Color:
	var base := base_religion(religion_id)
	var color: Color = MAP_COLORS.get(base, religion_color(base))
	return color if base == religion_id else color.lightened(0.3)

# Id rodzica dla schizmy ("<rodzic>_<frakcja>_schizma"), inaczej to samo id.
static func base_religion(religion_id: String) -> String:
	if RELIGION_COLORS.has(religion_id):
		return religion_id
	for key: String in RELIGION_COLORS:
		if religion_id.begins_with(key + "_"):
			return key
	return religion_id

static func religion_color(religion_id: String) -> Color:
	# Schizma dziedziczy kolor rodzica.
	return RELIGION_COLORS.get(base_religion(religion_id), RELIGION_COLOR_DEFAULT)

# Nazwy na przyciski, na których pełna się nie mieści; religia ze schizmy ma tylko pełną.
const SHORT_NAMES: Dictionary = {
	"western_christianity": "Zachód",
	"eastern_christianity": "Bizancjum",
	"coptic_christianity": "Koptowie",
	"arabian_paganism": "Arabowie",
	"slavic_paganism": "Słowianie",
}

static func short_name(religion: Religion) -> String:
	return SHORT_NAMES.get(religion.id, religion.display_name)

# Cechy religii w grze (spec 23, etap 8a). Liczby pochodzą z TraitManager.
const TRAIT_INFO: Dictionary = {
	TraitManager.UMMA: {
		"name": "Umma",
		"description": "Gdy religia ma Mekkę, zyskuje co turę +%d prestiżu za każdą swoją prowincję." % TraitManager.UMMA_PRESTIGE_PER_PROVINCE,
	},
	TraitManager.CAESAROPAPISM: {
		"name": "Cezaropapizm",
		"description": "Napięcie frakcji tej religii rośnie co turę o %d%% wolniej." % (TraitManager.CAESAROPAPISM_TENSION_CUT * 100),
	},
	TraitManager.APOSTOLIC_SUCCESSION: {
		"name": "Sukcesja Apostolska",
		"description": "Każdy nowy wasal daje tej religii o %d prestiżu więcej niż innym." % TraitManager.APOSTOLIC_VASSAL_PRESTIGE,
	},
	TraitManager.SASSANIAN_RESURRECTION: {
		"name": "Zmartwychwstanie Saszańskie",
		"description": "Poniżej %d prowincji: %d razy silniejsza presja z sąsiedztwa (bez kaznodziejów). Z Persepolis: armia silniejsza o %d%%." % [
			TraitManager.SASSANIAN_PROVINCE_LIMIT, TraitManager.SASSANIAN_PRESSURE_FACTOR, TraitManager.PERSEPOLIS_ARMY_BONUS * 100],
	},
	TraitManager.DESERT_MEMORY: {
		"name": "Pamięć Pustynna",
		"description": "Obca presja w prowincjach tej religii rośnie o %d%% wolniej." % (TraitManager.DESERT_PRESSURE_CUT * 100),
	},
	TraitManager.TRIBAL_PLURALISM: {
		"name": "Pluralizm Plemienny",
		"description": "Kultura tej religii przyciąga sąsiadów o %d%% mocniej." % (CultureManager.PLURALISM_BONUS * 100),
	},
	TraitManager.BLOOD_AND_SOIL: {
		"name": "Ziemia i Krew",
		"description": "Kto atakuje prowincję tej religii, walczy z siłą mniejszą o %d%%." % (TraitManager.BLOOD_STRIKE_CUT * 100),
	},
}

# Własne akcje religii (spec 23, etap 8b). Liczby pochodzą z OwnActionManager; koszt i przerwę dopisuje OwnActionTexts.
const ACTION_INFO: Dictionary = {
	OwnActionManager.UMMA_CALL: {
		"name": "Wezwanie Ummy",
		"description": "Przez %d tur armia jest silniejsza o %d%% w ataku i w obronie." % [
			OwnActionManager.UMMA_TURNS, OwnActionManager.UMMA_ARMY_BONUS * 100],
	},
	OwnActionManager.IMPERIAL_COUNCIL: {
		"name": "Sobór cesarski",
		"description": "Przesuwa oś o %d bez kosztu. Napięcie rozgniewanych frakcji rośnie o %d, a pozostałych o %d." % [
			DoctrineManager.COUNCIL_MAX_DELTA, DoctrineManager.IMPERIAL_ANGERED_TENSION, DoctrineManager.FACTION_TENSION_FROM_SOBOR],
	},
	OwnActionManager.PAPAL_LEGATE: {
		"name": "Legat papieski",
		"description": "Podnosi zaufanie wybranej religii o %d." % OwnActionManager.LEGATE_TRUST,
	},
	OwnActionManager.SACRED_FIRE: {
		"name": "Święty Ogień",
		"description": "Usuwa obcą presję z własnej prowincji i przez %d tur nie dopuszcza nowej." % OwnActionManager.FIRE_TURNS,
	},
	OwnActionManager.DESERT_FATHER: {
		"name": "Ojciec Pustyni",
		"description": "Mnich naucza jak kaznodzieja, ale do %d kroków od ziem tej religii i poza limitem misji." % OwnActionManager.FATHER_RANGE,
	},
	OwnActionManager.MECCA_FAIR: {
		"name": "Targ w Mekce",
		"description": "Gdy religia ma Mekkę: współpraca gospodarcza z każdym sąsiadem, z którym nie ma wojny, rośnie o %d." % OwnActionManager.FAIR_ECONOMY,
	},
	OwnActionManager.KUPALA_FEAST: {
		"name": "Święto Kupały",
		"description": "Napięcie wszystkich frakcji spada o %d." % OwnActionManager.KUPALA_RELIEF,
	},
}

# Nazwa budowli ze świątyni według religii (spec 23, etap 9d-1), w formach potrzebnych w zdaniach.
# Religie spoza listy i religie ze schizmy mają „świątynię”.
const TEMPLE_DEFAULT: Dictionary = {"name": "świątynia", "accusative": "świątynię", "done": "ukończona", "lost": "utracona", "ruined": "zburzona"}
const CHURCH: Dictionary = {"name": "kościół", "accusative": "kościół", "done": "ukończony", "lost": "utracony",
	"ruined": "zburzony"}
const TEMPLE_NAMES: Dictionary = {
	"western_christianity": CHURCH,
	"eastern_christianity": CHURCH,
	"coptic_christianity": CHURCH,
	"islam": {"name": "meczet", "accusative": "meczet", "done": "ukończony", "lost": "utracony", "ruined": "zburzony"},
	"zoroastrianism": {"name": "świątynia ognia", "accusative": "świątynię ognia", "done": "ukończona", "lost": "utracona",
		"ruined": "zburzona"},
	"slavic_paganism": {"name": "święty gaj", "accusative": "święty gaj", "done": "ukończony", "lost": "utracony",
		"ruined": "zburzony"},
	"arabian_paganism": {"name": "sanktuarium", "accusative": "sanktuarium", "done": "ukończone", "lost": "utracone",
		"ruined": "zburzone"},
}

static func temple_names(religion_id: String) -> Dictionary:
	return TEMPLE_NAMES.get(religion_id, TEMPLE_DEFAULT)

# Święto pogan (spec 23, etap 9e): nazwa i czasownik w jej liczbie. Schizma bierze je od macierzystej.
const FEAST_NAMES: Dictionary = {
	"slavic_paganism": {"name": "Dożynki", "lasts": "potrwają"},
	"arabian_paganism": {"name": "Święto plemion", "lasts": "potrwa"},
}
const FEAST_DEFAULT: Dictionary = {"name": "Święto", "lasts": "potrwa"}

static func feast_name(religion_id: String) -> String:
	return FEAST_NAMES.get(base_religion(religion_id), FEAST_DEFAULT)["name"]

static func feast_verb(religion_id: String) -> String:
	return FEAST_NAMES.get(base_religion(religion_id), FEAST_DEFAULT)["lasts"]

# Kataklizmy (spec 23, etap 9d-2); w grze nigdy „klęska”, bo to przegrana wojna.
const DISASTER_NAMES: Dictionary = {
	DisasterManager.EARTHQUAKE: "trzęsienie ziemi",
	DisasterManager.FAMINE: "głód",
	DisasterManager.PLAGUE: "zaraza",
}

# Wielka tylko pierwsza litera: capitalize() silnika podniosłoby każdy wyraz.
static func capitalized(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)

# Faction phase colors — keys 0..3 muszą pokrywać wartości SchismManager.get_phase()
# Test parytetu: tests/ui/test_faction_phase_parity.gd
const FACTION_PHASE_COLORS: Dictionary = {
	0: Color("3f7d3a"),	# zielony — spokój (<40)
	1: Color("a67a00"),	# żółty — ruch heretycki (40..64)
	2: Color("b8500c"),	# pomarańczowy — odpływ wiernych (65..84)
	3: Color("a8281c"),	# czerwony — pełna schizma (>=85)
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
# Nazwa osi w dopełniaczu: „więcej Hierarchii”.
const AXIS_NAMES_GENITIVE: Dictionary = {"A": "Dogmatyzmu", "B": "Hierarchii", "C": "Synkretyzmu", "D": "Transcendencji"}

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

# Liczba całkowita bez „.0”. Obcinamy zamiast zaokrąglać: 49.96 przy progu 50 to „49.9”, nie „50”.
# Poprawka 1e-9 łapie błąd zapisu (34.9 * 10 = 348.999…).
static func format_number(value: float) -> String:
	var tenths := floori(value * 10.0 + 1e-9)
	return str(roundi(tenths / 10.0)) if tenths % 10 == 0 else "%.1f" % (tenths / 10.0)

# Dokładny procent do dwóch miejsc: „3%”, „1,5%”, „0,75%” (format_number ucina do jednego miejsca).
static func exact_percent(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".").replace(".", ",") + "%"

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
const COLOR_INK: Color = Color("211811")
const COLOR_PARCHMENT: Color = Color("cbbb97")
const COLOR_ORNAMENT: Color = Color("887653")
const COLOR_GOLD: Color = Color("d5b875")
const COLOR_MUTED: Color = Color("b9ae98")
const COLOR_DANGER: Color = Color("ff9a79")
const COLOR_AXIS_LINE: Color = Color("8a6737")
const COLOR_AXIS_CHANGE: Color = Color("9c2f16")
const COLOR_CALMER: Color = Color("2f6430")
const COLOR_WINDOW: Color = Color("ecdcb6")
const COLOR_MODAL_DIM: Color = Color(0.06, 0.04, 0.02, 0.78)
const THEME: Theme = preload("res://assets/ui/manuscript_theme.tres")

# Szerokość napisu w jednym wierszu, bez marginesów kontrolki (Label albo Button).
static func text_width(control: Control) -> float:
	return ceilf(control.get_theme_font("font").get_string_size(
		control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x) + 1.0

static func tension_style(phase: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = THEME.get_stylebox("fill", "ProgressBar").duplicate()
	style.bg_color = FACTION_PHASE_COLORS.get(phase, COLOR_MUTED)
	return style

# Niższa wersja przycisku z motywu, dla ciasnych okien. Wołać, gdy przycisk jest już w drzewie.
static func compact_button(button: Button) -> void:
	for style_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBox = button.get_theme_stylebox(style_name).duplicate()
		style.content_margin_top = 1.0
		style.content_margin_bottom = 1.0
		button.add_theme_stylebox_override(style_name, style)

# Numer wpisuje dopiero publikacja, z tagu; gra uruchomiona ze źródeł go nie ma.
const VERSION_SETTING := "application/config/version"

static func version_text(version: String) -> String:
	return "Wersja robocza" if version == "" else "Wersja %s" % version
