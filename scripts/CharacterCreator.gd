extends Control

const PLAYER_SCENE: PackedScene = preload("res://scenes/Player.tscn")

const SKIN_PALETTE: Array[Color] = [
	Color(0.97, 0.84, 0.72),
	Color(0.92, 0.74, 0.58),
	Color(0.84, 0.63, 0.45),
	Color(0.68, 0.47, 0.32),
	Color(0.50, 0.33, 0.22),
	Color(0.35, 0.22, 0.15)
]

const HAIR_PALETTE: Array[Color] = [
	Color(0.10, 0.08, 0.07),
	Color(0.28, 0.18, 0.10),
	Color(0.62, 0.44, 0.20),
	Color(0.88, 0.74, 0.32),
	Color(0.68, 0.18, 0.10),
	Color(0.82, 0.84, 0.88),
	Color(0.14, 0.78, 0.92)
]

const BOOT_PALETTE: Array[Color] = [
	Color(0.10, 0.85, 0.95),
	Color(0.98, 0.80, 0.12),
	Color(0.94, 0.18, 0.20),
	Color(0.20, 0.92, 0.44),
	Color(0.70, 0.25, 0.95),
	Color(0.96, 0.97, 0.99),
	Color(0.12, 0.13, 0.16)
]

const ROLE_CODES: Array[String] = ["FWD", "MID", "DEF", "GK"]
const HEIGHT_VALUES: Array[float] = [0.92, 1.00, 1.09]

var _draft: Dictionary = {}
var _preview_team_id: String = "turkiye"
var _team_ids: Array[String] = []

var _turntable: Node3D = null
var _preview_player: SoccerPlayer = null
var _auto_rotate: bool = true
var _dragging: bool = false
var _last_drag_x: float = 0.0

var _ovr_lbl: Label = null
var _card_sub_lbl: Label = null
var _name_edit: LineEdit = null
var _num_spin: SpinBox = null
var _role_opt: OptionButton = null
var _height_opt: OptionButton = null
var _hair_opt: OptionButton = null
var _team_opt: OptionButton = null
var _remaining_lbl: Label = null
var _stat_bars: Dictionary = {}
var _stat_val_lbls: Dictionary = {}

func _ready() -> void:
	_draft = GameConfig.custom_player.duplicate(true)
	_preview_team_id = GameConfig.home_team_id
	_team_ids = GameConfig.get_team_ids()
	_build_ui()
	_sync_controls_from_draft()
	_refresh_preview()

func _make_style(bg: Color, border: Color, radius: int = 12, pad: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.08, 0.13)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	margin.add_child(root_vbox)

	# Ust Baslik
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "3D KARAKTER OLUSTURUCU  •  PRO STUDIO"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.24, 0.95, 0.70))
	header.add_child(title)

	var rand_btn := Button.new()
	rand_btn.text = "Rastgele Tasarla"
	rand_btn.custom_minimum_size = Vector2(150, 36)
	rand_btn.pressed.connect(_on_randomize_pressed)
	header.add_child(rand_btn)

	# Ana Iki Sutunlu Alan
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root_vbox.add_child(split)

	# --- SOL PANEL: 3D CANLI ONIZLEME ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.88
	left_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.18, 0.96), Color(0.18, 0.80, 0.62, 0.6), 16, 14))
	split.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	# 3D SubViewport
	var vp_container := SubViewportContainer.new()
	vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_container.stretch = true
	vp_container.gui_input.connect(_on_viewport_gui_input)
	left_vbox.add_child(vp_container)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp_container.add_child(vp)

	_build_3d_studio(vp)

	var drag_hint := Label.new()
	drag_hint.text = "Karakteri 360° incelemek icin fareyle surukleyin (sirt numarasini gorun!)"
	drag_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_hint.add_theme_font_size_override("font_size", 12)
	drag_hint.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	left_vbox.add_child(drag_hint)

	# Onizleme Animasyon Butonlari
	var anim_row := HBoxContainer.new()
	anim_row.alignment = BoxContainer.ALIGNMENT_CENTER
	anim_row.add_theme_constant_override("separation", 8)
	left_vbox.add_child(anim_row)

	var btn_rot := Button.new()
	btn_rot.text = "Oto-Donus"
	btn_rot.toggle_mode = true
	btn_rot.button_pressed = true
	btn_rot.toggled.connect(func(on: bool): _auto_rotate = on)
	anim_row.add_child(btn_rot)

	var btn_run := Button.new()
	btn_run.text = "Kosu"
	btn_run.toggle_mode = true
	btn_run.toggled.connect(func(on: bool):
		if _preview_player != null:
			_preview_player.preview_running = on
	)
	anim_row.add_child(btn_run)

	var btn_kick := Button.new()
	btn_kick.text = "Sut Pozu"
	btn_kick.pressed.connect(func():
		if _preview_player != null:
			_preview_player.trigger_preview_kick()
	)
	anim_row.add_child(btn_kick)

	var btn_skill := Button.new()
	btn_skill.text = "Rulet Calim"
	btn_skill.pressed.connect(func():
		if _preview_player != null:
			_preview_player.trigger_preview_skill()
	)
	anim_row.add_child(btn_skill)

	# OVR Kart Ozeti
	var card_panel := PanelContainer.new()
	card_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.09, 0.15), Color(0.98, 0.84, 0.22, 0.65), 12, 10))
	left_vbox.add_child(card_panel)

	var card_hbox := HBoxContainer.new()
	card_hbox.add_theme_constant_override("separation", 14)
	card_panel.add_child(card_hbox)

	_ovr_lbl = Label.new()
	_ovr_lbl.text = "86 OVR"
	_ovr_lbl.add_theme_font_size_override("font_size", 28)
	_ovr_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	card_hbox.add_child(_ovr_lbl)

	_card_sub_lbl = Label.new()
	_card_sub_lbl.text = "#10 Kaptan  •  Forvet (FWD)"
	_card_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_sub_lbl.add_theme_font_size_override("font_size", 17)
	card_hbox.add_child(_card_sub_lbl)

	# --- SAG PANEL: OZELLESTIRME & YETENEKLER ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.12
	right_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.18, 0.96), Color(1, 1, 1, 0.14), 16, 16))
	split.add_child(right_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 11)
	scroll.add_child(form)

	_add_section_title(form, "1. KIMLIK & MEVKI")

	# Isim ve Forma No
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	form.add_child(r1)

	var nl := Label.new()
	nl.text = "Oyuncu Adi:"
	nl.custom_minimum_size = Vector2(115, 0)
	r1.add_child(nl)

	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.max_length = 16
	_name_edit.text_changed.connect(_on_name_changed)
	r1.add_child(_name_edit)

	var numl := Label.new()
	numl.text = "No:"
	r1.add_child(numl)

	_num_spin = SpinBox.new()
	_num_spin.min_value = 1
	_num_spin.max_value = 99
	_num_spin.value_changed.connect(_on_number_changed)
	r1.add_child(_num_spin)

	# Mevki ve Boy
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	form.add_child(r2)

	var rl := Label.new()
	rl.text = "Mevki:"
	rl.custom_minimum_size = Vector2(115, 0)
	r2.add_child(rl)

	_role_opt = OptionButton.new()
	_role_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rc: String in ROLE_CODES:
		_role_opt.add_item(GameConfig.get_role_display_name(rc))
	_role_opt.item_selected.connect(_on_role_selected)
	r2.add_child(_role_opt)

	var hl := Label.new()
	hl.text = "Boy:"
	r2.add_child(hl)

	_height_opt = OptionButton.new()
	_height_opt.add_item("Kisa & Cevik")
	_height_opt.add_item("Orta")
	_height_opt.add_item("Uzun & Guclu")
	_height_opt.item_selected.connect(_on_height_selected)
	r2.add_child(_height_opt)

	# Forma Onizleme Secimi
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 10)
	form.add_child(r3)

	var tl := Label.new()
	tl.text = "Forma Onizle:"
	tl.custom_minimum_size = Vector2(115, 0)
	r3.add_child(tl)

	_team_opt = OptionButton.new()
	_team_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tid: String in _team_ids:
		var t: Dictionary = GameConfig.get_team(tid)
		_team_opt.add_item(String(t["name"]))
	_team_opt.item_selected.connect(_on_preview_team_selected)
	r3.add_child(_team_opt)

	form.add_child(HSeparator.new())
	_add_section_title(form, "2. GORUNUM (3D)")

	# Sac Stili
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 10)
	form.add_child(hr)

	var hsl := Label.new()
	hsl.text = "Sac Stili:"
	hsl.custom_minimum_size = Vector2(115, 0)
	hr.add_child(hsl)

	_hair_opt = OptionButton.new()
	_hair_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for style_name: String in GameConfig.get_hair_style_names():
		_hair_opt.add_item(style_name)
	_hair_opt.item_selected.connect(_on_hair_style_selected)
	hr.add_child(_hair_opt)

	_add_color_palette_row(form, "Ten Rengi:", SKIN_PALETTE, "skin_color")
	_add_color_palette_row(form, "Sac Rengi:", HAIR_PALETTE, "hair_color")
	_add_color_palette_row(form, "Krampon:", BOOT_PALETTE, "boot_color")

	form.add_child(HSeparator.new())

	# Yetenek Puanlari Baslik + Kalan Puan
	var stat_head := HBoxContainer.new()
	form.add_child(stat_head)

	var st_title := Label.new()
	st_title.text = "3. YETENEK PUANLARI"
	st_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_title.add_theme_font_size_override("font_size", 15)
	st_title.add_theme_color_override("font_color", Color(0.32, 0.92, 0.76))
	stat_head.add_child(st_title)

	_remaining_lbl = Label.new()
	_remaining_lbl.text = "Kalan Puan: 0"
	_remaining_lbl.add_theme_font_size_override("font_size", 15)
	stat_head.add_child(_remaining_lbl)

	_add_stat_row(form, "Hiz & Depar", "stat_pace")
	_add_stat_row(form, "Sut Gucu", "stat_shooting")
	_add_stat_row(form, "Pas & Calim", "stat_passing")
	_add_stat_row(form, "Dayaniklilik", "stat_stamina")

	# --- ALT AKSYON BUTONLARI ---
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 14)
	root_vbox.add_child(bottom_row)

	var back_btn := Button.new()
	back_btn.text = "Kaydet ve Ana Menuye Don"
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.custom_minimum_size = Vector2(0, 48)
	back_btn.add_theme_font_size_override("font_size", 17)
	back_btn.pressed.connect(_on_save_and_back)
	bottom_row.add_child(back_btn)

	var play_btn := Button.new()
	play_btn.text = "Kaydet ve 7v7 Hali Saha Macina Basla"
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.custom_minimum_size = Vector2(0, 48)
	play_btn.add_theme_font_size_override("font_size", 17)
	play_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.62, 0.42), Color(0.28, 0.96, 0.68), 10, 8))
	play_btn.pressed.connect(_on_save_and_play)
	bottom_row.add_child(play_btn)

func _add_section_title(parent: Control, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.32, 0.92, 0.76))
	parent.add_child(lbl)

func _add_color_palette_row(parent: Control, label_text: String, palette: Array[Color], key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(115, 0)
	row.add_child(lbl)

	for col: Color in palette:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(36, 30)
		var st := StyleBoxFlat.new()
		st.bg_color = col
		st.border_color = Color(0.95, 0.97, 1.0, 0.65)
		st.set_border_width_all(2)
		st.set_corner_radius_all(6)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st)
		btn.add_theme_stylebox_override("pressed", st)
		btn.pressed.connect(_on_color_picked.bind(key, col))
		row.add_child(btn)

func _add_stat_row(parent: Control, label_text: String, stat_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(115, 0)
	row.add_child(lbl)

	var minus_btn := Button.new()
	minus_btn.text = "-"
	minus_btn.custom_minimum_size = Vector2(34, 30)
	minus_btn.pressed.connect(_on_stat_delta.bind(stat_key, -1))
	row.add_child(minus_btn)

	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = float(GameConfig.STAT_MAX)
	bar.value = 6.0
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 18)
	row.add_child(bar)
	_stat_bars[stat_key] = bar

	var val_lbl := Label.new()
	val_lbl.text = "6/10"
	val_lbl.custom_minimum_size = Vector2(44, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val_lbl)
	_stat_val_lbls[stat_key] = val_lbl

	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(34, 30)
	plus_btn.pressed.connect(_on_stat_delta.bind(stat_key, 1))
	row.add_child(plus_btn)

func _build_3d_studio(vp: SubViewport) -> void:
	var stage := Node3D.new()
	vp.add_child(stage)

	# Stadyum studiyosu ortami
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.11, 0.19)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.84, 0.96)
	env.ambient_light_energy = 0.78
	var wenv := WorldEnvironment.new()
	wenv.environment = env
	stage.add_child(wenv)

	var key_light := DirectionalLight3D.new()
	key_light.light_energy = 1.45
	key_light.light_color = Color(1.0, 0.97, 0.92)
	key_light.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	stage.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_energy = 0.75
	rim_light.light_color = Color(0.28, 0.85, 1.0)
	rim_light.rotation_degrees = Vector3(-20.0, -145.0, 0.0)
	stage.add_child(rim_light)

	# Podyum (Cim daire + neon halka)
	var ped := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 1.15
	pcyl.bottom_radius = 1.25
	pcyl.height = 0.18
	ped.mesh = pcyl
	ped.position = Vector3(0.0, -0.09, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.48, 0.24)
	pmat.roughness = 0.8
	ped.material_override = pmat
	stage.add_child(ped)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 1.22
	rcyl.bottom_radius = 1.22
	rcyl.height = 0.04
	rim.mesh = rcyl
	rim.position = Vector3(0.0, -0.01, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.18, 0.92, 0.72)
	rmat.emission_enabled = true
	rmat.emission = Color(0.18, 0.92, 0.72)
	rmat.emission_energy_multiplier = 1.4
	rim.material_override = rmat
	stage.add_child(rim)

	# Donen podyum ve 3D oyuncu
	_turntable = Node3D.new()
	stage.add_child(_turntable)

	_preview_player = PLAYER_SCENE.instantiate() as SoccerPlayer
	_preview_player.preview_mode = true
	_turntable.add_child(_preview_player)

	# Kamera
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.current = true
	stage.add_child(cam)
	cam.position = Vector3(0.0, 1.34, 3.65)
	cam.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)

func _process(delta: float) -> void:
	if _turntable != null and _auto_rotate and not _dragging:
		_turntable.rotation.y += delta * 0.55

func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and _dragging and _turntable != null:
		var mm := event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_turntable.rotation.y += dx * 0.014

func _sync_controls_from_draft() -> void:
	_name_edit.text = String(_draft.get("name", "Kaptan"))
	_num_spin.value = int(_draft.get("number", 10))

	var r_idx: int = ROLE_CODES.find(String(_draft.get("role", "FWD")))
	_role_opt.select(maxi(0, r_idx))

	var h_val: float = float(_draft.get("height_scale", 1.0))
	if h_val < 0.96:
		_height_opt.select(0)
	elif h_val > 1.04:
		_height_opt.select(2)
	else:
		_height_opt.select(1)

	_hair_opt.select(clampi(int(_draft.get("hair_style", 0)), 0, 4))

	var t_idx: int = _team_ids.find(_preview_team_id)
	_team_opt.select(maxi(0, t_idx))

	_refresh_stat_ui()

func _get_used_points() -> int:
	return (
		int(_draft.get("stat_pace", 6)) +
		int(_draft.get("stat_shooting", 6)) +
		int(_draft.get("stat_passing", 6)) +
		int(_draft.get("stat_stamina", 6))
	)

func _refresh_stat_ui() -> void:
	var rem: int = GameConfig.STAT_BUDGET - _get_used_points()
	_remaining_lbl.text = "Kalan Puan: %d" % rem
	_remaining_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.65) if rem > 0 else Color(0.98, 0.84, 0.25))

	for stat_key: String in ["stat_pace", "stat_shooting", "stat_passing", "stat_stamina"]:
		var v: int = int(_draft.get(stat_key, 6))
		var bar := _stat_bars[stat_key] as ProgressBar
		var lbl := _stat_val_lbls[stat_key] as Label
		if bar != null:
			bar.value = float(v)
		if lbl != null:
			lbl.text = "%d/10" % v

	var ovr: int = clampi(62 + _get_used_points(), 68, 92)
	_ovr_lbl.text = "%d OVR" % ovr
	var rname: String = GameConfig.get_role_display_name(String(_draft.get("role", "FWD")))
	_card_sub_lbl.text = "#%d %s  •  %s" % [int(_draft.get("number", 10)), String(_draft.get("name", "Kaptan")), rname]

func _refresh_preview() -> void:
	if _preview_player == null:
		return
	var team: Dictionary = GameConfig.get_team(_preview_team_id)
	var role_code: String = String(_draft.get("role", "FWD"))
	var jersey_col: Color = team["gk_jersey"] if role_code == "GK" else team["jersey"]

	_preview_player.configure({
		"team_id": 0,
		"name": String(_draft.get("name", "Kaptan")),
		"number": int(_draft.get("number", 10)),
		"role": role_code,
		"is_custom": true,
		"jersey": jersey_col,
		"accent": team["accent"],
		"shorts": team["shorts"],
		"skin": _draft.get("skin_color", SKIN_PALETTE[1]),
		"hair": _draft.get("hair_color", HAIR_PALETTE[0]),
		"boot": _draft.get("boot_color", BOOT_PALETTE[0]),
		"height_scale": float(_draft.get("height_scale", 1.0)),
		"hair_style": int(_draft.get("hair_style", 0)),
		"stat_pace": int(_draft.get("stat_pace", 6)),
		"stat_shooting": int(_draft.get("stat_shooting", 6)),
		"stat_passing": int(_draft.get("stat_passing", 6)),
		"stat_stamina": int(_draft.get("stat_stamina", 6))
	})
	_preview_player.facing_dir = Vector3.BACK
	_preview_player.rebuild_visuals()
	_refresh_stat_ui()

func _on_name_changed(new_text: String) -> void:
	var clean: String = new_text.strip_edges()
	_draft["name"] = clean if clean.length() > 0 else "Kaptan"
	_refresh_preview()

func _on_number_changed(val: float) -> void:
	_draft["number"] = int(val)
	_refresh_preview()

func _on_role_selected(idx: int) -> void:
	_draft["role"] = ROLE_CODES[clampi(idx, 0, ROLE_CODES.size() - 1)]
	_refresh_preview()

func _on_height_selected(idx: int) -> void:
	_draft["height_scale"] = HEIGHT_VALUES[clampi(idx, 0, HEIGHT_VALUES.size() - 1)]
	_refresh_preview()

func _on_hair_style_selected(idx: int) -> void:
	_draft["hair_style"] = clampi(idx, 0, 4)
	_refresh_preview()

func _on_preview_team_selected(idx: int) -> void:
	_preview_team_id = _team_ids[clampi(idx, 0, _team_ids.size() - 1)]
	_refresh_preview()

func _on_color_picked(key: String, col: Color) -> void:
	_draft[key] = col
	_refresh_preview()

func _on_stat_delta(stat_key: String, delta: int) -> void:
	var cur: int = int(_draft.get(stat_key, 6))
	var next_val: int = cur + delta
	if next_val < GameConfig.STAT_MIN or next_val > GameConfig.STAT_MAX:
		return
	var rem: int = GameConfig.STAT_BUDGET - _get_used_points()
	if delta > 0 and rem < delta:
		return
	_draft[stat_key] = next_val
	_refresh_stat_ui()

func _on_randomize_pressed() -> void:
	_draft["hair_style"] = randi() % 5
	_draft["skin_color"] = SKIN_PALETTE[randi() % SKIN_PALETTE.size()]
	_draft["hair_color"] = HAIR_PALETTE[randi() % HAIR_PALETTE.size()]
	_draft["boot_color"] = BOOT_PALETTE[randi() % BOOT_PALETTE.size()]
	_draft["height_scale"] = HEIGHT_VALUES[randi() % HEIGHT_VALUES.size()]
	_sync_controls_from_draft()
	_refresh_preview()
	SoundManager.play("kick_soft", -4.0, 0.12)

func _commit_draft() -> void:
	GameConfig.custom_player = _draft.duplicate(true)
	GameConfig.home_team_id = _preview_team_id
	GameConfig.save_custom_player()

func _on_save_and_back() -> void:
	_commit_draft()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_save_and_play() -> void:
	_commit_draft()
	GameConfig.match_mode = GameConfig.MatchMode.HALI_SAHA_7V7
	GameConfig.player_lock = true
	GameConfig.default_camera = GameConfig.CameraMode.PRO_THIRD_PERSON
	get_tree().change_scene_to_file("res://scenes/Match.tscn")
