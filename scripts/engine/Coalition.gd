class_name Coalition
extends Resource

@export var target_id: String = ""				 # przeciw komu; nigdy nie jest członkiem
@export var convener_id: String = ""			 # kto zwołał i zapłacił; może już nie być członkiem
@export var members: Array[String] = []			 # id religii uczestniczących
@export var turns_active: int = 0				 # liczba tur od powstania
@export var turns_without_reason: int = 0		 # tury z rzędu, w których cel nie dał powodu (CoalitionManager)
