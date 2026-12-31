class_name RelationState
extends Resource

@export var religion_a_id: String = ""
@export var religion_b_id: String = ""
@export var theological_trust: float = 0.0		 # 0-100
@export var economic_cooperation: float = 0.0	 # 0-100
@export var military_tension: float = 0.0		 # 0-100
@export var alliance_active: bool = false		 # Sojusz Obronny
@export var vassal_council_cooldown_until: int = 0	  # anty-spam Soboru Wasalnego (per para)
@export var war_ended_turn: int = -1			# tura końca ostatniej wojny tej pary; -1 = nie było
@export var council_turn: int = -1			# tura ostatniego soboru ekumenicznego tej pary, kto by nie zwoływał; -1 = nie było
@export var vassalage_ended_turn: int = -1	# tura końca ostatniego patronatu w tej parze, kto by nie był patronem; -1 = nie było
@export var alliance_ended_turn: int = -1	# tura zerwania ostatniego sojuszu tej pary, kto by nie zrywał; -1 = nie było
# Ostatnia jednorazowa zmiana zaufania (spec 23, etap 9c-1); dryf i wspólna wojna się tu nie liczą.
@export var last_trust_change: float = 0.0
@export var last_trust_reason: String = ""		# "interdict" | "council" | "missionaries" | "legate" | "aid"
@export var last_trust_actor_id: String = ""
@export var last_trust_turn: int = -1			# -1 = nie było
# Ostatnia wymiana posłów tej pary (spec 23, etap 9c-2): jak ją przyjęto i kto wysyłał.
@export var envoy_outcome: String = ""			# "" = nie było | "trusted" | "wary" | "refused"
@export var envoy_sender_id: String = ""
@export var envoy_turn: int = -1
# Tura ostatniej odmowy według wysyłającego: odpowiedź drugiej strony nie kasuje mu przerwy.
@export var envoy_refused_turns: Dictionary = {}	# id religii → tura

# Zwraca faktyczną zmianę po obcięciu do 0–100; zmiana o 0 niczego nie zapisuje.
func change_trust(delta: float, reason: String, actor_id: String, turn: int) -> float:
	var before := theological_trust
	theological_trust = clampf(theological_trust + delta, 0.0, 100.0)
	var change := theological_trust - before
	if change != 0.0:
		last_trust_change = change
		last_trust_reason = reason
		last_trust_actor_id = actor_id
		last_trust_turn = turn
	return change
