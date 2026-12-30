class_name PrayerTexts
extends RefCounted

# Teksty o modlitwie (spec 23, etap 9d-2). Liczby pochodzą z PrayerManager.

const GRACE_NAMES: Dictionary = {PrayerManager.STRENGTH: "siła w bitwie", PrayerManager.HARVEST: "urodzaj"}

# Dopełniacz do „Módl się do …”. Religia ze schizmy bierze imiona od macierzystej.
const MONOTHEIST_GODS: Dictionary = {"islam": "Allaha", "zoroastrianism": "Ahura Mazdy"}
const RESCUE_GODS: Dictionary = {"slavic_paganism": "Welesa", "arabian_paganism": "Manat"}
const GRACE_GODS: Dictionary = {
	"slavic_paganism": {PrayerManager.STRENGTH: "Peruna", PrayerManager.HARVEST: "Mokoszy"},
	"arabian_paganism": {PrayerManager.STRENGTH: "Hubala", PrayerManager.HARVEST: "Al-Lat"},
}

static func rescue_god(religion: Religion) -> String:
	var base := UIConstants.base_religion(religion.id)
	if PrayerManager.new().is_monotheist(religion):
		return MONOTHEIST_GODS.get(base, "Boga")
	return RESCUE_GODS.get(base, "bogów")

static func grace_god(religion: Religion, grace: String) -> String:
	if PrayerManager.new().is_monotheist(religion):
		return rescue_god(religion)
	return GRACE_GODS.get(UIConstants.base_religion(religion.id), {}).get(grace, "bogów")

static func percent(value: float) -> String:
	return UIConstants.exact_percent(value * 100.0)

# Z czego składa się szansa; parts z PrayerManager.chance_parts.
static func parts_text(parts: Dictionary, temple_word: String) -> String:
	var list: Array[String] = ["podstawa " + percent(parts["base"])]
	if parts["temple"] > 0.0:
		list.append("%s +%s" % [temple_word, percent(parts["temple"])])
	if parts["unheard"] > 0.0:
		list.append("niewysłuchane modlitwy +%s" % percent(parts["unheard"]))
	return ", ".join(list)

# Skutek łaski w pełnym zdaniu, bez nazwy.
static func grace_effect(religion: Religion, grace: String) -> String:
	var prayers := PrayerManager.new()
	var turns := UIConstants.turns_text(prayers.grace_duration(religion, grace))
	if grace == PrayerManager.STRENGTH:
		return "przez %s armia silniejsza o %s." % [turns, percent(prayers.strength_bonus(religion))]
	return "przez %s podwójny przyrost wiernych." % turns

static func restored(amount: int) -> String:
	return " Wróciło wiernych: %d." % amount if amount > 0 else ""

# Wynik pokazywany od razu po kliknięciu; result z pray_rescue albo pray_grace.
static func result_text(religion: Religion, result: Dictionary) -> String:
	if not result["heard"]:
		return "Modlitwa niewysłuchana. Szansa następnej wzrosła do %s." % percent(result["chance"])
	var what := "kataklizm ustał." + restored(result["restored"])
	var grace: String = result["grace"]
	if grace != "":
		what = "%s przez %s." % [GRACE_NAMES[grace], UIConstants.turns_text(PrayerManager.new().grace_duration(religion, grace))]
	return "Modlitwa wysłuchana: %s Prestiż +%d." % [what, result["prestige"]]

# Powód pod przyciskiem; po końcu gry te same teksty co przy innych akcjach.
static func block_text(state: Node, religion: Religion, reason: String) -> String:
	if reason == "":
		return ""
	if reason == "game_over":
		return ProvinceActions.DEFEATED_TEXT if religion.defeated_at_turn != -1 else ProvinceActions.GAME_OVER_TEXT
	return PrayerManager.new().block_text(state, religion, reason)
