extends Control
@onready var gunter : AnimationPlayer = $"../AnimationPlayer"
@onready var optionen : Control = $"../Optionen"

func _ready() -> void:
	gunter.play("RESET")
	show()

func _on_play_pressed() -> void:
	hide()
	gunter.play("play")
	await get_tree().create_timer(1.3).timeout
	get_tree().change_scene_to_file("res://scenes/level.tscn")
	

func _on_options_pressed() -> void:
	hide()
	gunter.play("menuSlide")
	await get_tree().create_timer(1).timeout
	optionen.show()


func _on_quit_pressed() -> void:
	get_tree().quit()
