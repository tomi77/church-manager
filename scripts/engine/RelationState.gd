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
