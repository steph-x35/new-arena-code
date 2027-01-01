extends Object
class_name News

## Mostrata una sola volta per installazione, anche se si cambia carriera.
## Le installazioni che l'avevano gia' vista conservano la loro scelta.

## Titolo grosso (colore caldo) e corpo, uno dopo l'altro.
const ITEMS := [
	["news.sound_update", "news.sound_update.b"],
	["news.training_gear", "news.training_gear.b"],
	["news.practice_new", "news.practice_new.b"],
	["news.warmup_new", "news.warmup_new.b"],
	["news.ball_new", "news.ball_new.b"],
	["news.rules_new", "news.rules_new.b"],
	["news.career_new", "news.career_new.b"],
	["news.gameplay", "news.gameplay.b"],
]

const TITLE_COL := Color(1.0, 0.80, 0.34)
const BODY_COL := Color(1, 1, 1, 0.92)


static func maybe_show(host_tree: SceneTree) -> void:
	# A new key makes the update visible once even for existing installations.
	if bool(Settings.get_v("news_first_person_update_seen", false)):
		return
	Settings.set_v("news_first_person_update_seen", true)
	Settings.set_v("news_install_seen", true)
	Game.profile["news_builder_seen"] = true
	Game.profile["changelog_seen"] = Game.VERSION
	SaveSystem.save_game()
	var layer := CanvasLayer.new()
	layer.layer = 100
	host_tree.root.add_child(layer)
	var p := GamePanel.new().build(Loc.t("news.title"), Vector2(880, 760))
	layer.add_child(p)
	p.add_text("%s  ·  v%s" % [Loc.t("news.range"), Game.VERSION], 16,
		Color(1, 1, 1, 0.5))
	p.add_text("")
	# Lead with the new view, without changing the once-per-install behaviour.
	p.add_text(Loc.t("news.first_person"), 28, TITLE_COL)
	p.add_text(Loc.t("news.first_person.b"), 20, BODY_COL)
	p.add_text("")
	for it in ITEMS:
		p.add_text(Loc.t(String(it[0])), 24, TITLE_COL)
		p.add_text(Loc.t(String(it[1])), 18, BODY_COL)
		p.add_text("")
	p.add_text(Loc.t("news.outro"), 17, Color(1, 1, 1, 0.55))
	p.tree_exiting.connect(func():
		if is_instance_valid(layer):
			layer.queue_free())
	p.add_button(Loc.t("news.ok"), func(): p.close(), true)
