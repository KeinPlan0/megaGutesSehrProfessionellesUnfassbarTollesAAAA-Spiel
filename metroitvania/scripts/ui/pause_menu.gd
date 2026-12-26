extends Control

func _ready():
	hide()
	$AnimationPlayer.play("RESET")
	
	
func resume():
	hide()
	get_tree().paused = false
	$AnimationPlayer.play_backwards("blur")
	
func pause():
	show()
	get_tree().paused = true
	$AnimationPlayer.play("blur")
	
func testEsc():
	if Input.is_action_just_pressed("esc") and !get_tree().paused:
		pause()
		print("esc")
	elif Input.is_action_just_pressed("esc") and get_tree().paused:
		resume()
	

func _on_resume_pressed() -> void:
	resume()


func _on_restart_pressed() -> void:
	resume()
	get_tree().reload_current_scene()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_back_to_menu_pressed() -> void:
	
	$AnimationPlayer.play("blackout")
	await get_tree().create_timer(1).timeout
	resume()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu_scene.tscn")


func _process(delta):
	testEsc()
