extends Control
@onready var mainmenu : Control = $"../MainMenu"
@export var scene : Array[PackedScene] = []
@export var button : Array[Button] = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()


func _on_level_1_pressed() -> void:
	hide()
	get_tree().change_scene_to_file("res://scenes/levels/level.tscn")


func _on_level_2_pressed() -> void:
	hide()
	get_tree().change_scene_to_file("res://scenes/levels/test-level1.tscn")


func _on_back_pressed() -> void:
	hide()
	
	await get_tree().create_timer(1).timeout
	mainmenu.show()
	
