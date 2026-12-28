class_name PreacherMission
extends Resource

# Kaznodzieje w jednej prowincji; nie mylić z MissionaryMission (wymiana idei między religiami).
@export var source_id: String = ""
@export var province_id: String = ""
@export var turns_remaining: int = 0
@export var is_desert_father: bool = false	# własna akcja Koptów; nie liczy się do limitu misji
