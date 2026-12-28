class_name OwnActionTexts
extends RefCounted

# Teksty o własnej akcji religii (spec 23, etap 8b). Nazwy i opisy są w UIConstants.ACTION_INFO.

const BLOCK_TEXTS: Dictionary = {
	"prestige": "Za mało prestiżu.",
	"target_defeated": UIConstants.TARGET_DEFEATED_TEXT,
	"at_war": "Toczycie ze sobą wojnę.",
	"full": "Zaufanie jest już najwyższe.",
	"no_mecca": "Mekka nie należy do Ciebie.",
	"no_partners": "Nie masz sąsiada, z którym trwa pokój, a współpraca może jeszcze wzrosnąć.",
	"calm": "Żadna frakcja nie czuje napięcia.",
	"own": "To Twoja prowincja.",
	"alliance": "Łączy Was sojusz: nie możesz nawracać ziem sojusznika.",
	"last_province": "To ostatnia prowincja tej religii: nie da się jej nawrócić.",
	"in_transit": "Twoi kaznodzieje już tu nauczają.",
}

# Nazwa akcji; "" = religia bez akcji (ze schizmy).
static func action_name(religion: Religion) -> String:
	return UIConstants.ACTION_INFO.get(religion.action_id, {}).get("name", "")

# Jedna linia na kartę wyboru religii; bez ceny, bo karta musi zmieścić się w najmniejszym oknie.
static func line(religion: Religion) -> String:
	var name := action_name(religion)
	return "" if name == "" else "Akcja: %s. %s" % [name, UIConstants.ACTION_INFO[religion.action_id]["description"]]

static func price(religion: Religion) -> String:
	var cost := OwnActionManager.new().cost(religion)
	return "%s, co %s." % ["Bez kosztu" if cost == 0 else "Koszt %d prestiżu" % cost,
		UIConstants.turns_text(OwnActionManager.COOLDOWNS[religion.action_id])]

# Czy gracz może teraz użyć akcji; powodów, które zależą od celu, tu nie ma.
static func status(state: Node, religion: Religion) -> String:
	var actions := OwnActionManager.new()
	var lines: Array[String] = []
	if religion.army_bonus_until > state.current_turn:
		lines.append("Armia jest silniejsza jeszcze przez %s." % UIConstants.turns_text(religion.army_bonus_until - state.current_turn))
	for province: Province in state.province_graph.provinces_with_owner(religion.id):
		if province.is_protected(state.current_turn):
			lines.append(protection(province, state))
	var reason := actions.ready_block_reason(state, religion)
	if reason == "" and religion.action_id in [OwnActionManager.MECCA_FAIR, OwnActionManager.KUPALA_FEAST]:
		reason = actions.block_reason(state, religion)
	if reason == "" and religion.action_id == OwnActionManager.IMPERIAL_COUNCIL \
			and religion.last_doctrine_action_turn == state.current_turn:
		lines.append("Od następnej tury: w tej doktryna była już zmieniana.")
	else:
		lines.append(_ready_text(state, religion) if reason == "" else block_text(state, religion, reason))
	return "\n".join(lines)

static func block_text(state: Node, religion: Religion, reason: String) -> String:
	match reason:
		"":
			return ""
		"game_over":
			return ProvinceActions.DEFEATED_TEXT if religion.defeated_at_turn != -1 else ProvinceActions.GAME_OVER_TEXT
		"cooldown":
			return "Następne użycie za %s." % UIConstants.turns_text(OwnActionManager.new().cooldown_left(state, religion))
		"too_far":
			return "Za daleko: mnich dotrze najwyżej %d kroki od Twoich ziem." % OwnActionManager.FATHER_RANGE
	return BLOCK_TEXTS.get(reason, "Niedostępne.")

# Stan ochrony prowincji; "" = brak.
static func protection(province: Province, state: Node) -> String:
	if not province.is_protected(state.current_turn):
		return ""
	return "Święty Ogień chroni prowincję %s jeszcze przez %s." % [
		province.display_name, UIConstants.turns_text(province.protected_until - state.current_turn)]

# Dopisek do prognozy kaznodziejów w chronionej prowincji; "" = brak ochrony.
static func protection_delay(province: Province, state: Node) -> String:
	if not province.is_protected(state.current_turn):
		return ""
	return " Bez skutku jeszcze przez %s: prowincję chroni Święty Ogień." % UIConstants.turns_text(
		mini(province.protected_until - state.current_turn, PreacherManager.MISSION_TURNS))

static func _ready_text(state: Node, religion: Religion) -> String:
	match religion.action_id:
		OwnActionManager.UMMA_CALL:
			var fights: bool = state.active_wars.any(func(war: War) -> bool:
				return war.has_side(religion.id) or war.is_supported_by(religion.id))
			return "Gotowa." if fights else "Gotowa. Nie prowadzisz teraz wojny, więc premia może się zmarnować."
		OwnActionManager.IMPERIAL_COUNCIL:
			return "Gotowa. Wybierz oś i kierunek wyżej, w części „Tradycja i doktryna”."
		OwnActionManager.PAPAL_LEGATE:
			return "Gotowa. Wybierz religię w zakładce Świat."
		OwnActionManager.SACRED_FIRE:
			return "Gotowa. Wybierz swoją prowincję na mapie."
		OwnActionManager.DESERT_FATHER:
			return "Gotowa. Wybierz obcą prowincję na mapie."
		OwnActionManager.MECCA_FAIR:
			return "Gotowa. Skorzystają: %s." % DiplomacyTexts.names(state, OwnActionManager.new().fair_partners(state, religion))
		OwnActionManager.KUPALA_FEAST:
			return "Gotowa. Napięcie: %s." % ", ".join(religion.factions.map(func(f: Faction) -> String:
				return "%s %d→%d" % [f.display_name, roundi(f.tension), roundi(maxf(0.0, f.tension - OwnActionManager.KUPALA_RELIEF))]))
	return "Gotowa."
