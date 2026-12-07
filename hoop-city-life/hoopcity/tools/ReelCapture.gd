extends Node
## Capture authentic frames from the shipped scenes for a promotional reel.
func shot(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	image.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	image.save_jpg("/tmp/" + filename + ".jpg", 0.80)

func _ready() -> void:
	Game.profile = Game.default_profile()
	Loc.lang = "it"
	Game.profile["last_building"] = "park"
	var tutorial = load("res://src/scenes/CareerTutorial.tscn").instantiate()
	add_child(tutorial)
	await get_tree().create_timer(1.0).timeout
	tutorial._process(3.0)
	await get_tree().create_timer(0.8).timeout
	await shot("reel-coach")
	tutorial._next_cinematic()
	await get_tree().create_timer(0.5).timeout
	await shot("reel-city")
	tutorial.queue_free()
	await get_tree().process_frame
	var court = load("res://src/scenes/SoloCourt.tscn").instantiate()
	add_child(court)
	await get_tree().process_frame
	court._toggle_first_person()
	await get_tree().create_timer(1.0).timeout
	await shot("reel-3d")
	get_tree().quit()
