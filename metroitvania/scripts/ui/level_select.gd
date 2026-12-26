extends Control
@onready var mainmenu : Control = $"../MainMenu"
@onready var gunter : AnimationPlayer = $"../AnimationPlayer"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()


func _on_level_1_pressed() -> void:
	hide()
	gunter.play("play")
	await get_tree().create_timer(1.3).timeout
	get_tree().change_scene_to_file("res://scenes/levels/level.tscn")
	

func _on_level_2_pressed() -> void:
	hide()
	gunter.play("play")
	await get_tree().create_timer(1.3).timeout
	get_tree().change_scene_to_file("res://scenes/levels/test_level_1.tscn")


func _on_back_pressed() -> void:
	hide()
	gunter.play_backwards("slide lvlselect")
	await get_tree().create_timer(0.5).timeout
	mainmenu.show()
	
