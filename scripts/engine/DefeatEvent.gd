class_name DefeatEvent
extends Resource

@export var religion_id: String = ""
@export var opponent_id: String = ""
@export var cb: String = ""
@export var lost_provinces: Array[String] = []	 # przejęte przez zwycięzcę przy klęsce
@export var options: Array = []	 # Array[Dictionary]: {label: String, axis: String, delta: float}
