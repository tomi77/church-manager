class_name ActionNames
extends RefCounted

# Nazwy czynności według religii, która działa (spec 23, etap 9c-1). Jedyne miejsce z tabelą i odmianą.
# Religia spoza tabeli dostaje nazwy chrześcijańskie, a religia ze schizmy — macierzystej.
# Klucze: *_loc po „po …”, *_gen w dopełniaczu, *_acc w bierniku; „joint” to sobór ekumeniczny, „exchange” wymiana posłów.
# Zdania z tymi nazwami pisz tak, żeby nie zależały od rodzaju i liczby (poza „scholars”, zawsze męskoosobowymi).

const CHRISTIAN: Dictionary = {
	"edict": "Edykt", "edict_loc": "edykcie",
	"council": "Sobór", "council_loc": "soborze",
	"joint": "Sobór ekumeniczny", "joint_short": "Sobór ekum.", "joint_gen": "soboru ekumenicznego",
	"joint_acc": "sobór", "joint_brief": "sobór",
	"vassal": "Sobór wasalski", "peace": "Sobór Pokojowy",
	"exchange": "Wymiana posłów", "exchange_trust": "wymiany", "exchange_send": "Wyślij posłów",
	"exchange_you_send": "Wysyłasz posłów", "exchange_arrive": "Przybywają do Ciebie posłowie",
	"exchange_running": "Wymiana posłów z tą religią już trwa.",
	"interdict": "Interdykt", "interdict_acc": "interdykt", "interdict_joined_gen": "potępienia",
	"interdict_cast": "Rzuć interdykt", "interdict_ask": "Rzucić interdykt", "interdict_you_cast": "Rzucasz interdykt",
	"interdict_cast_many": "rzucać interdykty",
	"scholars": "Uczeni", "scholars_acc": "uczonych",
	"schism": "Schizma", "schism_loc": "schizmie", "schism_phase": "Faza 3: pełna schizma",
	"schism_total": "Totalna Schizma",
}

# Słowianie; Religie Arabskie różnią się tylko radą i wieszczami.
const SLAVIC: Dictionary = {
	"edict": "Zmiana obyczaju", "edict_loc": "zmianie obyczaju",
	"council": "Wiec", "council_loc": "wiecu",
	"joint": "Wspólny wiec", "joint_short": "Wspólny wiec", "joint_gen": "wspólnego wiecu",
	"joint_acc": "wspólny wiec", "joint_brief": "wspólny wiec",
	"vassal": "Wiec wasalski", "peace": "Wiec pokojowy",
	"exchange": "Goście z darami", "exchange_trust": "darów", "exchange_send": "Wyślij gości z darami",
	"exchange_you_send": "Wysyłasz gości z darami", "exchange_arrive": "Przybywają do Ciebie goście z darami",
	"exchange_running": "Wymiana darów z tą religią już trwa.",
	"interdict": "Klątwa", "interdict_acc": "klątwę", "interdict_joined_gen": "klątwy",
	"interdict_cast": "Rzuć klątwę", "interdict_ask": "Rzucić klątwę", "interdict_you_cast": "Rzucasz klątwę",
	"interdict_cast_many": "rzucać klątwy",
	"scholars": "Żercy", "scholars_acc": "żerców",
	"schism": "Rozłam", "schism_loc": "rozłamie", "schism_phase": "Faza 3: pełny rozłam",
	"schism_total": "Totalny Rozłam",
}

const ARABIAN: Dictionary = {
	"edict": "Zmiana obyczaju", "edict_loc": "zmianie obyczaju",
	"council": "Rada plemion", "council_loc": "radzie plemion",
	"joint": "Wspólna rada", "joint_short": "Wspólna rada", "joint_gen": "wspólnej rady",
	"joint_acc": "wspólną radę", "joint_brief": "wspólna rada",
	"vassal": "Rada wasalska", "peace": "Rada pokojowa",
	"exchange": "Goście z darami", "exchange_trust": "darów", "exchange_send": "Wyślij gości z darami",
	"exchange_you_send": "Wysyłasz gości z darami", "exchange_arrive": "Przybywają do Ciebie goście z darami",
	"exchange_running": "Wymiana darów z tą religią już trwa.",
	"interdict": "Klątwa", "interdict_acc": "klątwę", "interdict_joined_gen": "klątwy",
	"interdict_cast": "Rzuć klątwę", "interdict_ask": "Rzucić klątwę", "interdict_you_cast": "Rzucasz klątwę",
	"interdict_cast_many": "rzucać klątwy",
	"scholars": "Wieszczowie", "scholars_acc": "wieszczów",
	"schism": "Rozłam", "schism_loc": "rozłamie", "schism_phase": "Faza 3: pełny rozłam",
	"schism_total": "Totalny Rozłam",
}

# Wymiana posłów i uczeni jak u chrześcijan.
const ISLAMIC: Dictionary = {
	"edict": "Fatwa", "edict_loc": "fatwie",
	"council": "Szura", "council_loc": "szurze",
	"joint": "Wspólna narada", "joint_short": "Wspólna narada", "joint_gen": "wspólnej narady",
	"joint_acc": "wspólną naradę", "joint_brief": "wspólna narada",
	"vassal": "Szura wasalska", "peace": "Szura pokojowa",
	"interdict": "Potępienie", "interdict_acc": "potępienie", "interdict_joined_gen": "potępienia",
	"interdict_cast": "Ogłoś potępienie", "interdict_ask": "Ogłosić potępienie",
	"interdict_you_cast": "Ogłaszasz potępienie", "interdict_cast_many": "ogłaszać potępienia",
	"schism": "Rozłam", "schism_loc": "rozłamie", "schism_phase": "Faza 3: pełny rozłam",
	"schism_total": "Totalny Rozłam",
}

const ZOROASTRIAN: Dictionary = {
	"edict": "Orędzie magów", "edict_loc": "orędziu magów",
	"council": "Rada magów", "council_loc": "radzie magów",
	"joint": "Wspólna narada", "joint_short": "Wspólna narada", "joint_gen": "wspólnej narady",
	"joint_acc": "wspólną naradę", "joint_brief": "wspólna narada",
	"vassal": "Rada wasalska", "peace": "Rada pokojowa",
	"interdict": "Potępienie", "interdict_acc": "potępienie", "interdict_joined_gen": "potępienia",
	"interdict_cast": "Ogłoś potępienie", "interdict_ask": "Ogłosić potępienie",
	"interdict_you_cast": "Ogłaszasz potępienie", "interdict_cast_many": "ogłaszać potępienia",
	"scholars": "Magowie", "scholars_acc": "magów",
	"schism": "Rozłam", "schism_loc": "rozłamie", "schism_phase": "Faza 3: pełny rozłam",
	"schism_total": "Totalny Rozłam",
}

const BY_RELIGION: Dictionary = {
	"slavic_paganism": SLAVIC,
	"arabian_paganism": ARABIAN,
	"islam": ISLAMIC,
	"zoroastrianism": ZOROASTRIAN,
}

static func word(religion_id: String, key: String) -> String:
	var names: Dictionary = BY_RELIGION.get(UIConstants.base_religion(religion_id), CHRISTIAN)
	return names.get(key, CHRISTIAN[key])

static func lower(religion_id: String, key: String) -> String:
	return word(religion_id, key).to_lower()

# Dopisek do dymka: czemu odpowiada własna nazwa. "" = nazwa jest chrześcijańska.
static func hint(religion_id: String, key: String) -> String:
	if word(religion_id, key) == CHRISTIAN[key]:
		return ""
	var like: String = CHRISTIAN[key] if key == "peace" else CHRISTIAN[key].to_lower()
	return "%s jak %s." % ["Działają" if key == "scholars" else "Działa", like]

# Dymek przycisku: wyjaśnienie nazwy, a pod nim dotychczasowa treść.
static func tooltip(religion_id: String, key: String, text: String) -> String:
	var lines := [hint(religion_id, key), text].filter(func(line: String) -> bool: return line != "")
	return "\n".join(lines)
