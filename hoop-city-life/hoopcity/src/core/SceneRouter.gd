extends Node
## Centralized navigation + phone overlay. Autoloaded as `SceneRouter`.

var phone_instance: Node = null
# Transient hand-off from a teammate conversation; never written to a save.
var pregame_return_path := "res://src/scenes/ArenaLobby.tscn"
var friendly_1v1 := false
var friendly_look: Dictionary = {}
var friendly_name := ""
var protect_menu_return := false

const COURT_SCENES := ["MatchScene", "PregameWarmup", "DrillScene", "GymScene", "SoloCourt", "TeamCourt", "DuelScene", "CareerTutorial"]
var _audio_route_epoch := 0

func goto(path: String) -> void:
	SaveSystem.save_game()
	_audio_route_epoch += 1
	var epoch := _audio_route_epoch
	Sfx.stop_traffic()
	Sfx.stop_music()
	get_tree().change_scene_to_file(path)
	# The street and tutorial start their own urban ambience. Jazz is reserved
	# for life-sim interiors, not menus or courts with their own sound design.
	var is_court := false
	for c in COURT_SCENES:
		if c in path:
			is_court = true
	if not is_court and not ("CityScene" in path or "MainMenu" in path or "IntroScene" in path):
		_play_life_deferred(epoch)

func _play_life_deferred(epoch: int) -> void:
	await get_tree().process_frame
	if epoch == _audio_route_epoch:
		Sfx.play_life()

func open_phone() -> void:
	if phone_instance != null and is_instance_valid(phone_instance):
		return
	phone_instance = preload("res://src/ui/PhoneUI.tscn").instantiate()
	get_tree().root.add_child(phone_instance)

func close_phone() -> void:
	if phone_instance and is_instance_valid(phone_instance):
		phone_instance.queue_free()
	phone_instance = null
