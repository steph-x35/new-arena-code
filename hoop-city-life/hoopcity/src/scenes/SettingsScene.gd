extends Node2D
## Options: sliders, toggles, a live readout. Landscape, scrollable.

@onready var root: Control = $UI/Root
var info: Label

func _ready() -> void:
	UIKit.header(root, "HOOP CITY LIFE", Loc.t("settings.title"))
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 56
	scroll.offset_top = 150
	scroll.offset_right = -56
	scroll.offset_bottom = -30
	root.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(1100, 0)
	scroll.add_child(v)

	_section(v, Loc.t("settings.display"))
	_row_toggle(v, Loc.t("settings.fps"), "target_fps", 60, 30)
	_row_toggle(v, "Prestazioni (dispositivi lenti)", "lowgfx", false, true)
	_row_toggle(v, Loc.t("settings.meter"), "show_shot_meter", true, false)
	_meter_style_row(v)
	_row_toggle(v, "Visuale campo predefinita: 3D / 2D" if Loc.lang == "it" else "Default court view: 3D / 2D", "court_default_3d", true, false)
	_row_toggle(v, Loc.t("settings.names"), "show_player_names", true, false)
	_row_toggle(v, Loc.t("settings.left"), "left_handed_ui", true, false)

	_lang_row(v)

	# HALLOWEEN: zucche e pipistrelli. Di serie decide il calendario del
	# telefono; questo interruttore scrive una scelta fissa (e la toglie).
	_section(v, "HALLOWEEN")
	var hbtn := Button.new()
	hbtn.custom_minimum_size = Vector2(620, 62)
	hbtn.add_theme_font_size_override("font_size", 22)
	var paint_h := func():
		hbtn.text = "%s    [%s]" % [Loc.t("spooky.title"),
			"ON" if Spooky.active() else "OFF"]
	paint_h.call()
	hbtn.pressed.connect(func():
		Settings.set_v("halloween", not Spooky.active())
		Spooky.refresh()          # la cache di Spooky e' per frame
		paint_h.call())
	v.add_child(hbtn)
	var hhint := Label.new()
	hhint.text = Loc.t("spooky.hint")
	hhint.add_theme_font_size_override("font_size", 16)
	hhint.modulate = Color(1, 1, 1, 0.5)
	hhint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hhint)

	# CAMPO: il colore del parquet indoor. Quattro scelte, un tasto che gira.
	_section(v, Loc.t("floor.title"))
	var flbl := Label.new()
	flbl.add_theme_font_size_override("font_size", 21)
	flbl.text = "%s:  %s" % [Loc.t("floor.title"),
		Loc.t(CourtStage.floor_name_key(CourtStage.floor_style()))]
	v.add_child(flbl)
	var fbtn := Button.new()
	fbtn.text = Loc.t("floor.change")
	fbtn.custom_minimum_size = Vector2(420, 64)
	fbtn.add_theme_font_size_override("font_size", 20)
	fbtn.pressed.connect(func():
		var n: int = (CourtStage.floor_style() + 1) % CourtStage.FLOOR_STYLES
		Settings.set_v("floor_style", n)
		flbl.text = "%s:  %s" % [Loc.t("floor.title"), Loc.t(CourtStage.floor_name_key(n))]
		Events.toast.emit(Loc.t(CourtStage.floor_name_key(n))))
	v.add_child(fbtn)
	var fhint := Label.new()
	fhint.text = Loc.t("floor.hint")
	fhint.add_theme_font_size_override("font_size", 16)
	fhint.modulate = Color(1, 1, 1, 0.5)
	fhint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(fhint)

	_section(v, Loc.t("settings.controls"))
	_row_slider(v, Loc.t("settings.stick"), "joystick_sensitivity", 0.4, 2.0, 0.1)
	_row_toggle(v, Loc.t("settings.vibration"), "vibration", true, false)

	_section(v, Loc.t("settings.audio"))
	_row_slider(v, Loc.t("settings.sfx"), "sfx", 0.0, 1.0, 0.05)
	_row_slider(v, Loc.t("settings.music"), "music", 0.0, 1.0, 0.05)
	_row_slider(v, Loc.t("settings.voice"), "voice", 0.0, 1.0, 0.05)
	_row_slider(v, Loc.t("settings.crowd"), "crowd", 0.0, 1.0, 0.05)

	_section(v, "DIFFICOLTA" if Loc.lang == "it" else "DIFFICULTY")
	var dlbl := Label.new()
	var names: Array = Game.DIFF_NAMES if Loc.lang == "it" else ["EASY", "NORMAL", "HARD", "NIGHTMARE"]
	dlbl.text = ("Livello avversari:  " if Loc.lang == "it" else "Opponent level:  ") + String(names[Game.difficulty()])
	dlbl.add_theme_font_size_override("font_size", 21)
	v.add_child(dlbl)
	var dbtn := Button.new()
	dbtn.text = "Cambia (vale dalla prossima partita)" if Loc.lang == "it" else "Change (applies next game)"
	dbtn.custom_minimum_size = Vector2(420, 64)
	dbtn.add_theme_font_size_override("font_size", 20)
	dbtn.pressed.connect(func():
		var nd: int = (Game.difficulty() + 1) % 4
		Settings.set_v("difficulty", nd)
		dlbl.text = ("Livello avversari:  " if Loc.lang == "it" else "Opponent level:  ") + String(names[nd])
		Events.toast.emit(("Difficolta: " if Loc.lang == "it" else "Difficulty: ") + String(names[nd])))
	v.add_child(dbtn)
	var hint := Label.new()
	hint.text = "FACILE · NORMALE · DURO · INCUBO — con DURO e INCUBO anche i salvataggi nuovi affrontano difensori tosti.\nGuadagni: FACILE 70% · NORMALE 85% · DURO 100% · INCUBO 125%. Piu dura, piu paga." if Loc.lang == "it" else "EASY · NORMAL · HARD · NIGHTMARE — harder levels mean tougher defenders.\nEarnings: EASY 70% · NORMAL 85% · HARD 100% · NIGHTMARE 125%."
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)

	_section(v, Loc.t("settings.save"))
	var del := Button.new()
	del.text = Loc.t("settings.del")
	del.custom_minimum_size = Vector2(420, 64)
	del.add_theme_font_size_override("font_size", 22)
	del.pressed.connect(func():
		SaveSystem.delete_save()
		Events.toast.emit(Loc.t("settings.deleted")))
	v.add_child(del)


	_section(v, "CREDITI AUDIO")
	var credits := Label.new()
	credits.text = "Indoor basketball game — Tomlija, Freesound (CC BY 3.0).\nModificato: mono, compressione e dissolvenze.\nhttps://freesound.org/people/Tomlija/sounds/99201/\nhttps://creativecommons.org/licenses/by/3.0/"
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits.add_theme_font_size_override("font_size", 16)
	v.add_child(credits)

	info = Label.new()
	info.add_theme_font_size_override("font_size", 18)
	info.modulate = Color(1, 1, 1, 0.7)
	v.add_child(info)

	var back := Button.new()
	back.text = Loc.t("common.back")
	back.custom_minimum_size = Vector2(240, 70)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func():
		SceneRouter.protect_menu_return = true
		SceneRouter.goto("res://src/scenes/MainMenu.tscn"))
	v.add_child(back)
	_refresh()

func _meter_style_row(v: VBoxContainer) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(620, 62)
	button.add_theme_font_size_override("font_size", 21)
	var styles := ["vertical", "arc", "horizontal"]
	var update := func():
		var labels := ["Verticale", "Arco classico", "Orizzontale"] if Loc.lang == "it" else ["Vertical", "Classic arc", "Horizontal"]
		var n: int = maxi(styles.find(String(Settings.get_v("shot_meter_style", "vertical"))), 0)
		button.text = ("Barra tiro: " if Loc.lang == "it" else "Shot meter: ") + labels[n]
	button.pressed.connect(func():
		var n: int = maxi(styles.find(String(Settings.get_v("shot_meter_style", "vertical"))), 0)
		Settings.set_v("shot_meter_style", styles[(n + 1) % styles.size()])
		update.call())
	update.call()
	v.add_child(button)

func _lang_row(v: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	var l := Label.new()
	l.text = Loc.t("settings.lang")
	l.custom_minimum_size = Vector2(280, 0)
	l.add_theme_font_size_override("font_size", 22)
	row.add_child(l)
	for code in ["en", "it"]:
		var b := Button.new()
		b.text = "EN" if code == "en" else "IT"
		b.custom_minimum_size = Vector2(96, 62)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func():
			Loc.set_lang(code)
			# repaint every toggle/label on this screen in the new language
			get_tree().reload_current_scene())
		row.add_child(b)

func _section(v: VBoxContainer, title: String) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 22)
	l.modulate = Color(1.0, 0.82, 0.28)
	v.add_child(l)

func _row_toggle(v: VBoxContainer, label: String, key: String, on_val, off_val) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(620, 62)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func():
		var cur = Settings.get_v(key, on_val)
		Settings.set_v(key, off_val if cur == on_val else on_val)
		_refresh())
	b.set_meta("key", key)
	b.set_meta("label", label)
	b.set_meta("on", on_val)
	v.add_child(b)
	_paint_toggle(b)

func _paint_toggle(b: Button) -> void:
	var key: String = String(b.get_meta("key"))
	var label: String = String(b.get_meta("label"))
	var on_val = b.get_meta("on")
	var cur = Settings.get_v(key, on_val)
	var is_on: bool = cur == on_val
	if typeof(on_val) == TYPE_BOOL:
		is_on = bool(cur)
	b.text = "%s    [%s]" % [label, "ON" if is_on else "OFF"]

func _row_slider(v: VBoxContainer, label: String, key: String, mn: float, mx: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(280, 0)
	l.add_theme_font_size_override("font_size", 22)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.custom_minimum_size = Vector2(420, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value = float(Settings.get_v(key, mn))
	var val := Label.new()
	val.custom_minimum_size = Vector2(80, 0)
	val.add_theme_font_size_override("font_size", 22)
	val.text = "%.2f" % s.value
	s.value_changed.connect(func(x):
		Settings.set_v(key, x)
		Sfx.apply_settings()
		if key == "sfx":
			Sfx.play("ui_tap", -6.0)
		val.text = "%.2f" % x
		_refresh())
	row.add_child(s)
	row.add_child(val)
	v.add_child(row)

func _refresh() -> void:
	for c in get_tree().get_nodes_in_group(""):
		pass
	if root:
		for n in root.find_children("*", "Button", true, false):
			if n.has_meta("key"):
				_paint_toggle(n)
	if info:
		info.text = "FPS %d   ·   stick %.1f   ·   SFX %.0f%%   ·   music %.0f%%" % [
			int(Settings.get_v("target_fps", 60)),
			float(Settings.get_v("joystick_sensitivity", 1.0)),
			float(Settings.get_v("sfx", 1.0)) * 100.0,
			float(Settings.get_v("music", 0.7)) * 100.0]
