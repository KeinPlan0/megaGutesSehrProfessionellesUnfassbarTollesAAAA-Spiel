extends Control
@onready var gunter : AnimationPlayer = $"../AnimationPlayer"
@onready var mainmenu : Control = $"../MainMenu"

func _ready() -> void:
	hide()

func _on_volume_pressed() -> void:
	pass # Replace with function body.


func _on_back_pressed() -> void:
	hide()
	gunter.play_backwards("menuSlide")
	await get_tree().create_timer(1).timeout
	mainmenu.show()
	
