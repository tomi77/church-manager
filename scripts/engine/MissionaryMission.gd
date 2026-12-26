class_name MissionaryMission
extends Resource

@export var initiator_id: String = ""			# religia, która zaczęła wymianę; obie misje pary mają tę samą
@export var source_id: String = ""				# religia wysyłająca misjonarza
@export var target_id: String = ""				# religia przyjmująca misjonarza
@export var turns_remaining: int = 0			# tury do powrotu (start: 3)
