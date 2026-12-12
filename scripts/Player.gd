extends CharacterBody3D
class_name SoccerPlayer

signal passed_to_teammate(receiver: SoccerPlayer)
signal shot_taken(shooter: SoccerPlayer, power_ratio: float)
signal goalkeeper_saved(gk: SoccerPlayer)
signal skill_move_used(player: SoccerPlayer)
signal ball_stolen(tackler: SoccerPlayer, victim: SoccerPlayer)

const BASE_SPEED: float = 7.4
const SPRINT_SPEED: float = 10.6
const DRIBBLE_SPEED_MULT: float = 0.90
const GRAVITY: float = 24.0

var team_id: int = 0 # 0 = Home (-X'i korur, +X'e hucum), 1 = Away (+X'i korur, -X'e hucum)
var player_name: String = "Oyuncu"
var shirt_number: int = 10
var role: String = "MID" # GK, DEF, MID, FWD
var is_human_controlled: bool = false
var is_custom_avatar: bool = false
var is_local_viewer_player: bool = false
var controlled_peer_id: int = 0 # 0 = AI, 1 = Host, >1 = Remote client
var is_remote_proxy: bool = false
var preview_mode: bool = false
var preview_running: bool = false

var _remote_input: Dictionary = {}
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_has_target: bool = false
var _slide_dust_timer: float = 0.0
var _current_pass_target: SoccerPlayer = null
var _target_lock_ring: MeshInstance3D = null
var _pass_aim_beam: MeshInstance3D = null

var height_scale: float = 1.0
var hair_style: int = 0
var stat_pace: int = 6
var stat_shooting: int = 6
var stat_passing: int = 6
var stat_stamina: int = 6

var _pace_mult: float = 1.0
var _shoot_mult: float = 1.0
var _pass_mult: float = 1.0
var _stamina_drain_mult: float = 1.0
var _stamina_regen_mult: float = 1.0

var home_anchor: Vector3 = Vector3.ZERO
var pitch_half_length: float = 34.0
var pitch_half_width: float = 22.0
var goal_width: float = 7.6

var match_manager: Node = null
var ball_ref: SoccerBall = null
var camera_ref: Camera3D = null

var stamina: float = 100.0
var shot_charging: bool = false
var shot_charge: float = 0.0
var facing_dir: Vector3 = Vector3.RIGHT

var tackle_timer: float = 0.0
var tackle_cooldown: float = 0.0
var tackle_dir: Vector3 = Vector3.ZERO
var skill_timer: float = 0.0
var skill_cooldown: float = 0.0
var skill_dir: Vector3 = Vector3.ZERO
var dive_timer: float = 0.0
var dive_cooldown: float = 0.0
var dive_dir_z: float = 0.0
var stun_timer: float = 0.0
var kick_anim_timer: float = 0.0
var ai_decision_timer: float = 0.0
var ai_hold_timer: float = 0.0

var _run_phase: float = 0.0
var _visual_root: Node3D = null
var _left_leg: Node3D = null
var _right_leg: Node3D = null
var _left_arm: Node3D = null
var _right_arm: Node3D = null
var _selection_ring: MeshInstance3D = null
var _name_label: Label3D = null
var _charge_bar_bg: MeshInstance3D = null
var _charge_bar_fill: MeshInstance3D = null

var _jersey_color: Color = Color(0.84, 0.09, 0.12)
var _accent_color: Color = Color(0.98, 0.98, 0.98)
var _shorts_color: Color = Color(0.12, 0.12, 0.14)
var _skin_color: Color = Color(0.90, 0.72, 0.56)
var _hair_color: Color = Color(0.14, 0.10, 0.08)
var _boot_color: Color = Color(0.12, 0.12, 0.14)

func configure(params: Dictionary) -> void:
	team_id = int(params.get("team_id", 0))
	player_name = String(params.get("name", "Oyuncu"))
	shirt_number = int(params.get("number", 10))
	role = String(params.get("role", "MID"))
	is_custom_avatar = bool(params.get("is_custom", false))
	home_anchor = params.get("home_anchor", Vector3.ZERO)
	pitch_half_length = float(params.get("pitch_half_length", 34.0))
	pitch_half_width = float(params.get("pitch_half_width", 22.0))
	goal_width = float(params.get("goal_width", 7.6))
	_jersey_color = params.get("jersey", _jersey_color)
	_accent_color = params.get("accent", _accent_color)
	_shorts_color = params.get("shorts", _shorts_color)
	_skin_color = params.get("skin", _skin_color)
	_hair_color = params.get("hair", _hair_color)
	_boot_color = params.get("boot", _boot_color)
	height_scale = clampf(float(params.get("height_scale", 1.0)), 0.90, 1.12)
	hair_style = clampi(int(params.get("hair_style", 0)), 0, 4)
	stat_pace = clampi(int(params.get("stat_pace", 6)), 2, 10)
	stat_shooting = clampi(int(params.get("stat_shooting", 6)), 2, 10)
	stat_passing = clampi(int(params.get("stat_passing", 6)), 2, 10)
	stat_stamina = clampi(int(params.get("stat_stamina", 6)), 2, 10)
	_recompute_stat_multipliers()
	facing_dir = Vector3.RIGHT if team_id == 0 else Vector3.LEFT

func _recompute_stat_multipliers() -> void:
	_pace_mult = 1.0 + float(stat_pace - 6) * 0.032
	_shoot_mult = 1.0 + float(stat_shooting - 6) * 0.036
	_pass_mult = 1.0 + float(stat_passing - 6) * 0.032
	_stamina_drain_mult = clampf(1.0 - float(stat_stamina - 6) * 0.065, 0.65, 1.35)
	_stamina_regen_mult = clampf(1.0 + float(stat_stamina - 6) * 0.065, 0.70, 1.35)

func rebuild_visuals() -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.queue_free()
		_visual_root = null
	if _selection_ring != null and is_instance_valid(_selection_ring):
		_selection_ring.queue_free()
		_selection_ring = null
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.queue_free()
		_name_label = null
	if _charge_bar_bg != null and is_instance_valid(_charge_bar_bg):
		_charge_bar_bg.queue_free()
		_charge_bar_bg = null
		_charge_bar_fill = null
	if _target_lock_ring != null and is_instance_valid(_target_lock_ring):
		_target_lock_ring.queue_free()
		_target_lock_ring = null
	if _pass_aim_beam != null and is_instance_valid(_pass_aim_beam):
		_pass_aim_beam.queue_free()
		_pass_aim_beam = null
	_build_visuals()
	if preview_mode:
		if _selection_ring != null:
			_selection_ring.visible = false
		if _name_label != null:
			_name_label.visible = true
	else:
		set_human_controlled(is_human_controlled)

func trigger_preview_kick() -> void:
	kick_anim_timer = 0.34
	SoundManager.play("kick_hard", -2.0, 0.06)

func trigger_preview_skill() -> void:
	skill_timer = 0.42
	SoundManager.play("skill_whoosh", -2.0, 0.06)

func _ready() -> void:
	add_to_group("players")
	collision_layer = 2
	collision_mask = 1 | 2
	_recompute_stat_multipliers()
	if not preview_mode:
		_build_collision()
	_build_visuals()
	if preview_mode:
		facing_dir = Vector3.BACK
		if _selection_ring != null:
			_selection_ring.visible = false
		if _name_label != null:
			_name_label.visible = true
	else:
		set_human_controlled(is_human_controlled)

func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

func _make_mat(color: Color, roughness: float = 0.75, unshaded: bool = false, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	var width_scale: float = 1.0 + (height_scale - 1.0) * 0.35
	_visual_root.scale = Vector3(width_scale, height_scale, width_scale)
	add_child(_visual_root)

	var jersey_mat := _make_mat(_jersey_color, 0.65)
	var accent_mat := _make_mat(_accent_color, 0.6)
	var shorts_mat := _make_mat(_shorts_color, 0.7)
	var skin_mat := _make_mat(_skin_color, 0.75)
	var hair_mat := _make_mat(_hair_color, 0.85)
	var boot_mat := _make_mat(_boot_color, 0.4)
	var eye_mat := _make_mat(Color(0.08, 0.09, 0.12), 0.3)

	# Govde (Forma)
	var torso := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.46, 0.56, 0.28)
	torso.mesh = tbox
	torso.position = Vector3(0.0, 1.04, 0.0)
	torso.material_override = jersey_mat
	_visual_root.add_child(torso)

	# Forma seridi
	var stripe := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.48, 0.12, 0.29)
	stripe.mesh = sbox
	stripe.position = Vector3(0.0, 1.12, 0.0)
	stripe.material_override = accent_mat
	_visual_root.add_child(stripe)

	# Sirt forma numarasi (-Z yonune bakar)
	var back_num := Label3D.new()
	back_num.text = str(shirt_number)
	back_num.font_size = 64
	back_num.outline_size = 10
	back_num.pixel_size = 0.0046
	back_num.position = Vector3(0.0, 1.02, -0.155)
	back_num.rotation.y = PI
	back_num.modulate = _accent_color
	_visual_root.add_child(back_num)

	# Sort
	var shorts := MeshInstance3D.new()
	var shbox := BoxMesh.new()
	shbox.size = Vector3(0.44, 0.24, 0.26)
	shorts.mesh = shbox
	shorts.position = Vector3(0.0, 0.66, 0.0)
	shorts.material_override = shorts_mat
	_visual_root.add_child(shorts)

	# Kafa + Yuz + Sac Stili
	var head := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.32, 0.34, 0.32)
	head.mesh = hbox
	head.position = Vector3(0.0, 1.52, 0.0)
	head.material_override = skin_mat
	_visual_root.add_child(head)

	# Gozler ve kaslar (+Z on yuz)
	for ex: float in [-0.075, 0.075]:
		var eye := MeshInstance3D.new()
		var ebox := BoxMesh.new()
		ebox.size = Vector3(0.045, 0.045, 0.03)
		eye.mesh = ebox
		eye.position = Vector3(ex, 1.53, 0.16)
		eye.material_override = eye_mat
		_visual_root.add_child(eye)

		var brow := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.068, 0.02, 0.03)
		brow.mesh = bbox
		brow.position = Vector3(ex, 1.585, 0.162)
		brow.material_override = hair_mat
		_visual_root.add_child(brow)

	_build_hair(hair_mat)

	# Kollar
	_left_arm = _create_limb(Vector3(-0.31, 1.24, 0.0), Vector3(0.14, 0.48, 0.14), Vector3(0.0, -0.20, 0.0), jersey_mat, skin_mat, true)
	_right_arm = _create_limb(Vector3(0.31, 1.24, 0.0), Vector3(0.14, 0.48, 0.14), Vector3(0.0, -0.20, 0.0), jersey_mat, skin_mat, true)

	# Bacaklar + Krampon
	_left_leg = _create_limb(Vector3(-0.13, 0.56, 0.0), Vector3(0.16, 0.48, 0.16), Vector3(0.0, -0.24, 0.0), accent_mat, boot_mat, false)
	_right_leg = _create_limb(Vector3(0.13, 0.56, 0.0), Vector3(0.16, 0.48, 0.16), Vector3(0.0, -0.24, 0.0), accent_mat, boot_mat, false)

	# Ayak altinda aktif oyuncu halkasi
	_selection_ring = MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.62
	ring_mesh.bottom_radius = 0.62
	ring_mesh.height = 0.025
	_selection_ring.mesh = ring_mesh
	_selection_ring.position = Vector3(0.0, 0.03, 0.0)
	_selection_ring.material_override = _make_mat(Color(0.10, 0.92, 0.98), 0.2, true, 0.72)
	_selection_ring.visible = false
	add_child(_selection_ring)

	# Pas hedef kilidi halkasi (takim arkadasina pas nisanlandiginda parlar)
	_target_lock_ring = MeshInstance3D.new()
	var t_ring := CylinderMesh.new()
	t_ring.top_radius = 0.80
	t_ring.bottom_radius = 0.80
	t_ring.height = 0.03
	_target_lock_ring.mesh = t_ring
	_target_lock_ring.position = Vector3(0.0, 0.035, 0.0)
	_target_lock_ring.material_override = _make_mat(Color(0.24, 1.0, 0.48), 0.1, true, 0.68)
	_target_lock_ring.visible = false
	add_child(_target_lock_ring)

	# 3D pas yon cizgisi (sadece top lokal oyuncudayken hedefe uzanir)
	_pass_aim_beam = MeshInstance3D.new()
	var beam_box := BoxMesh.new()
	beam_box.size = Vector3(0.16, 0.025, 1.0)
	_pass_aim_beam.mesh = beam_box
	_pass_aim_beam.material_override = _make_mat(Color(0.28, 1.0, 0.56), 0.1, true, 0.55)
	_pass_aim_beam.top_level = true
	_pass_aim_beam.visible = false
	add_child(_pass_aim_beam)

	# Oyuncu uzerinde isim ve forma numarasi etiketi
	_name_label = Label3D.new()
	_name_label.text = "#%d %s" % [shirt_number, player_name]
	_name_label.font_size = 34
	_name_label.outline_size = 8
	_name_label.pixel_size = 0.0085
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0.0, 2.08 * height_scale, 0.0)
	_name_label.modulate = Color(1.0, 0.96, 0.55) if is_custom_avatar else Color(0.95, 0.97, 1.0)
	add_child(_name_label)

	# Sut gucu gostergesi (3D bar, sadece sut sarj ederken gorunur)
	_charge_bar_bg = MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(0.92, 0.10, 0.04)
	_charge_bar_bg.mesh = bg_box
	_charge_bar_bg.position = Vector3(0.0, 2.38 * height_scale, 0.0)
	_charge_bar_bg.material_override = _make_mat(Color(0.08, 0.08, 0.10), 1.0, true, 0.85)
	_charge_bar_bg.visible = false
	add_child(_charge_bar_bg)

	_charge_bar_fill = MeshInstance3D.new()
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(0.86, 0.07, 0.05)
	_charge_bar_fill.mesh = fill_box
	_charge_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_charge_bar_fill.material_override = _make_mat(Color(0.18, 0.95, 0.42), 1.0, true)
	_charge_bar_bg.add_child(_charge_bar_fill)

func _build_hair(hair_mat: StandardMaterial3D) -> void:
	match hair_style:
		0:
			# Klasik Kisa
			var top := MeshInstance3D.new()
			var tbox := BoxMesh.new()
			tbox.size = Vector3(0.35, 0.13, 0.35)
			top.mesh = tbox
			top.position = Vector3(0.0, 1.68, -0.01)
			top.material_override = hair_mat
			_visual_root.add_child(top)

			var back := MeshInstance3D.new()
			var bbox := BoxMesh.new()
			bbox.size = Vector3(0.34, 0.18, 0.08)
			back.mesh = bbox
			back.position = Vector3(0.0, 1.56, -0.15)
			back.material_override = hair_mat
			_visual_root.add_child(back)
		1:
			# Kivircik / Afro
			var afro := MeshInstance3D.new()
			var smesh := SphereMesh.new()
			smesh.radius = 0.25
			smesh.height = 0.38
			smesh.radial_segments = 10
			smesh.rings = 6
			afro.mesh = smesh
			afro.position = Vector3(0.0, 1.72, -0.02)
			afro.material_override = hair_mat
			_visual_root.add_child(afro)
		2:
			# Mohawk
			var fin := MeshInstance3D.new()
			var fbox := BoxMesh.new()
			fbox.size = Vector3(0.10, 0.20, 0.36)
			fin.mesh = fbox
			fin.position = Vector3(0.0, 1.74, -0.01)
			fin.material_override = hair_mat
			_visual_root.add_child(fin)
		3:
			# Uzun / Bagli (At Kuyrugu)
			var cap := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.35, 0.14, 0.35)
			cap.mesh = cbox
			cap.position = Vector3(0.0, 1.68, -0.01)
			cap.material_override = hair_mat
			_visual_root.add_child(cap)

			var back_flow := MeshInstance3D.new()
			var bfbox := BoxMesh.new()
			bfbox.size = Vector3(0.34, 0.28, 0.10)
			back_flow.mesh = bfbox
			back_flow.position = Vector3(0.0, 1.52, -0.16)
			back_flow.material_override = hair_mat
			_visual_root.add_child(back_flow)

			var tail := MeshInstance3D.new()
			var tail_box := BoxMesh.new()
			tail_box.size = Vector3(0.12, 0.24, 0.12)
			tail.mesh = tail_box
			tail.position = Vector3(0.0, 1.48, -0.24)
			tail.rotation.x = 0.38
			tail.material_override = hair_mat
			_visual_root.add_child(tail)
		4:
			# Kel
			pass

func _create_limb(pivot_pos: Vector3, size: Vector3, offset: Vector3, upper_mat: StandardMaterial3D, lower_mat: StandardMaterial3D, is_arm: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_visual_root.add_child(pivot)

	var upper := MeshInstance3D.new()
	var ubox := BoxMesh.new()
	ubox.size = Vector3(size.x, size.y * 0.52, size.z)
	upper.mesh = ubox
	upper.position = offset + Vector3(0.0, size.y * 0.24, 0.0)
	upper.material_override = upper_mat
	pivot.add_child(upper)

	var lower := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	if is_arm:
		lbox.size = Vector3(size.x * 0.88, size.y * 0.48, size.z * 0.88)
		lower.position = offset - Vector3(0.0, size.y * 0.24, 0.0)
	else:
		lbox.size = Vector3(size.x * 1.05, 0.14, size.z * 1.55)
		lower.position = offset - Vector3(0.0, size.y * 0.42, -0.04)
	lower.mesh = lbox
	lower.material_override = lower_mat
	pivot.add_child(lower)

	return pivot

func get_team_id() -> int:
	return team_id

func get_facing_dir() -> Vector3:
	return facing_dir

func has_ball() -> bool:
	return ball_ref != null and ball_ref.owner_player == self

func set_human_controlled(active: bool, peer_id: int = 1, is_local_view: bool = true) -> void:
	is_human_controlled = active
	controlled_peer_id = peer_id if active else 0
	is_local_viewer_player = active and is_local_view
	if not active:
		shot_charging = false
		shot_charge = 0.0
		_remote_input.clear()
		if _pass_aim_beam != null:
			_pass_aim_beam.visible = false
	if _selection_ring != null:
		_selection_ring.visible = active
		if active:
			var ring_col: Color = Color(0.12, 0.95, 0.98) if is_local_viewer_player else Color(0.98, 0.76, 0.18)
			_selection_ring.material_override = _make_mat(ring_col, 0.2, true, 0.78)
	if _name_label != null:
		_name_label.visible = active or is_custom_avatar or role == "GK"

func set_pass_target_highlight(active: bool) -> void:
	if _target_lock_ring != null:
		_target_lock_ring.visible = active and not is_local_viewer_player

func get_current_pass_target() -> SoccerPlayer:
	return _current_pass_target

func set_remote_input(data: Dictionary) -> void:
	# Tek seferlik tus basimlarini kaybetmemek icin OR ile birlestir
	_remote_input["mx"] = float(data.get("mx", 0.0))
	_remote_input["mz"] = float(data.get("mz", 0.0))
	_remote_input["sprint"] = bool(data.get("sprint", false))
	_remote_input["shoot_held"] = bool(data.get("shoot_held", false))
	if bool(data.get("pass_just", false)):
		_remote_input["pass_just"] = true
	if bool(data.get("lob_just", false)):
		_remote_input["lob_just"] = true
	if bool(data.get("tackle_just", false)):
		_remote_input["tackle_just"] = true
	if bool(data.get("skill_just", false)):
		_remote_input["skill_just"] = true

func export_network_state() -> Dictionary:
	return {
		"p": global_position,
		"v": velocity,
		"f": facing_dir,
		"st": stamina,
		"sc": shot_charge,
		"sch": shot_charging,
		"tt": tackle_timer,
		"skt": skill_timer,
		"dt": dive_timer,
		"dz": dive_dir_z,
		"kt": kick_anim_timer,
		"pid": controlled_peer_id
	}

func apply_network_state(data: Dictionary) -> void:
	_net_target_pos = data.get("p", global_position)
	_net_has_target = true
	velocity = data.get("v", Vector3.ZERO)
	var fvec: Vector3 = data.get("f", facing_dir)
	if fvec.length() > 0.01:
		facing_dir = fvec.normalized()
	stamina = float(data.get("st", stamina))
	shot_charge = float(data.get("sc", 0.0))
	shot_charging = bool(data.get("sch", false))
	var prev_tackle: float = tackle_timer
	tackle_timer = float(data.get("tt", 0.0))
	if tackle_timer > 0.18 and prev_tackle <= 0.01:
		SoundManager.play("tackle_slide", -3.0, 0.08)
	skill_timer = float(data.get("skt", 0.0))
	dive_timer = float(data.get("dt", 0.0))
	dive_dir_z = float(data.get("dz", 0.0))
	kick_anim_timer = float(data.get("kt", 0.0))

func reset_to_anchor() -> void:
	global_position = home_anchor
	velocity = Vector3.ZERO
	stamina = 100.0
	shot_charging = false
	shot_charge = 0.0
	tackle_timer = 0.0
	skill_timer = 0.0
	dive_timer = 0.0
	stun_timer = 0.0
	facing_dir = Vector3.RIGHT if team_id == 0 else Vector3.LEFT
	if _visual_root != null:
		_visual_root.rotation.y = atan2(facing_dir.x, facing_dir.z)

func _physics_process(delta: float) -> void:
	if preview_mode:
		if kick_anim_timer > 0.0:
			kick_anim_timer = maxf(0.0, kick_anim_timer - delta)
		if skill_timer > 0.0:
			skill_timer = maxf(0.0, skill_timer - delta)
		velocity = Vector3(0.0, 0.0, 7.2) if preview_running else Vector3.ZERO
		_animate_character(delta)
		return

	if is_remote_proxy:
		if _net_has_target:
			global_position = global_position.lerp(_net_target_pos, clampf(18.0 * delta, 0.0, 1.0))
		if tackle_timer > 0.0:
			_slide_dust_timer -= delta
			if _slide_dust_timer <= 0.0:
				_slide_dust_timer = 0.06
				_spawn_slide_dust()
		_update_charge_bar()
		_update_pass_target_visuals()
		_animate_character(delta)
		return

	if match_manager == null or ball_ref == null:
		return

	if tackle_cooldown > 0.0:
		tackle_cooldown = maxf(0.0, tackle_cooldown - delta)
	if skill_cooldown > 0.0:
		skill_cooldown = maxf(0.0, skill_cooldown - delta)
	if dive_cooldown > 0.0:
		dive_cooldown = maxf(0.0, dive_cooldown - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if kick_anim_timer > 0.0:
		kick_anim_timer = maxf(0.0, kick_anim_timer - delta)

	if match_manager.is_play_frozen():
		velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
		_apply_gravity_and_move(delta)
		_animate_character(delta)
		return

	if dive_timer > 0.0:
		dive_timer = maxf(0.0, dive_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = dive_dir_z * 11.8
	elif skill_timer > 0.0:
		skill_timer = maxf(0.0, skill_timer - delta)
		velocity.x = skill_dir.x * 12.6
		velocity.z = skill_dir.z * 12.6
		facing_dir = skill_dir
	elif tackle_timer > 0.0:
		tackle_timer = maxf(0.0, tackle_timer - delta)
		velocity.x = tackle_dir.x * 14.0
		velocity.z = tackle_dir.z * 14.0
		_slide_dust_timer -= delta
		if _slide_dust_timer <= 0.0:
			_slide_dust_timer = 0.055
			_spawn_slide_dust()
		_try_tackle_steal()
	elif stun_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	elif is_human_controlled:
		if controlled_peer_id > 1:
			_process_remote_human_control(delta)
		else:
			_process_human_control(delta)
	else:
		_process_ai_control(delta)

	_apply_gravity_and_move(delta)
	_handle_ball_pickup()
	_update_charge_bar()
	_update_pass_target_visuals()
	_animate_character(delta)

func _apply_gravity_and_move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	# Saha disina tasmayi yumusak sinirla
	var pad := 1.2
	global_position.x = clampf(global_position.x, -pitch_half_length - pad, pitch_half_length + pad)
	global_position.z = clampf(global_position.z, -pitch_half_width - pad, pitch_half_width + pad)

func _get_camera_relative_input() -> Vector3:
	var ix := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var iz := Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	if absf(ix) < 0.05 and absf(iz) < 0.05:
		return Vector3.ZERO

	if camera_ref != null and is_instance_valid(camera_ref):
		var cam_basis := camera_ref.global_transform.basis
		var forward := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z)
		if forward.length() < 0.01:
			forward = Vector3(0.0, 0.0, 1.0)
		forward = forward.normalized()
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var move_dir := right * ix + forward * iz
		if move_dir.length() > 0.01:
			return move_dir.normalized()

	return Vector3(ix, 0.0, iz).normalized()

func _process_human_control(delta: float) -> void:
	var move_dir := _get_camera_relative_input()
	_apply_human_inputs(
		delta,
		move_dir,
		Input.is_action_pressed("sprint"),
		Input.is_action_pressed("shoot"),
		Input.is_action_just_pressed("pass_ball"),
		Input.is_action_just_pressed("lob_pass"),
		Input.is_action_just_pressed("tackle") or Input.is_action_just_pressed("shoot"),
		Input.is_action_just_pressed("skill_move")
	)

func _process_remote_human_control(delta: float) -> void:
	var mx: float = float(_remote_input.get("mx", 0.0))
	var mz: float = float(_remote_input.get("mz", 0.0))
	var move_dir := Vector3(mx, 0.0, mz)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()
	var p_just: bool = bool(_remote_input.get("pass_just", false))
	var l_just: bool = bool(_remote_input.get("lob_just", false))
	var t_just: bool = bool(_remote_input.get("tackle_just", false))
	var s_just: bool = bool(_remote_input.get("skill_just", false))
	_remote_input["pass_just"] = false
	_remote_input["lob_just"] = false
	_remote_input["tackle_just"] = false
	_remote_input["skill_just"] = false

	_apply_human_inputs(
		delta,
		move_dir,
		bool(_remote_input.get("sprint", false)),
		bool(_remote_input.get("shoot_held", false)),
		p_just,
		l_just,
		t_just,
		s_just
	)

func _apply_human_inputs(delta: float, move_dir: Vector3, sprint_held: bool, shoot_held: bool, pass_just: bool, lob_just: bool, tackle_just: bool, skill_just: bool) -> void:
	var wants_sprint: bool = sprint_held and move_dir.length() > 0.1 and stamina > 4.0

	var speed: float = (SPRINT_SPEED if wants_sprint else BASE_SPEED) * _pace_mult
	if has_ball():
		speed *= DRIBBLE_SPEED_MULT

	if wants_sprint:
		stamina = maxf(0.0, stamina - 26.0 * _stamina_drain_mult * delta)
	else:
		stamina = minf(100.0, stamina + 18.0 * _stamina_regen_mult * delta)

	if move_dir.length() > 0.05:
		velocity.x = move_toward(velocity.x, move_dir.x * speed, 34.0 * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * speed, 34.0 * delta)
		facing_dir = facing_dir.lerp(move_dir, clampf(14.0 * delta, 0.0, 1.0)).normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)

	# Top bizdeyse: Calim, Sut, Pas, Havadan Pas
	if has_ball():
		if skill_just and skill_cooldown <= 0.0 and stamina >= 15.0:
			var base_dir: Vector3 = move_dir if move_dir.length() > 0.1 else facing_dir
			var side_burst: Vector3 = Vector3(-base_dir.z, 0.0, base_dir.x) * (0.28 if randf() < 0.5 else -0.28)
			skill_dir = (base_dir + side_burst).normalized()
			skill_timer = 0.36
			skill_cooldown = clampf(1.15 / _pass_mult, 0.80, 1.40)
			stamina = maxf(0.0, stamina - 16.0 * _stamina_drain_mult)
			shot_charging = false
			shot_charge = 0.0
			SoundManager.play("skill_whoosh", 0.0, 0.08)
			skill_move_used.emit(self)
			return
		if pass_just:
			_execute_pass(move_dir, false)
			shot_charging = false
			shot_charge = 0.0
			return
		if lob_just:
			_execute_pass(move_dir, true)
			shot_charging = false
			shot_charge = 0.0
			return

		if shoot_held:
			shot_charging = true
			shot_charge = minf(1.0, shot_charge + delta * 1.35)
		elif shot_charging:
			_execute_shot(move_dir, shot_charge)
			shot_charging = false
			shot_charge = 0.0
	else:
		shot_charging = false
		shot_charge = 0.0
		# Top bizde degilse:
		# 1) Takim arkadasimizda top varsa ve pas tusuna basarsak -> "Pas Iste!" (AI arkadas pas atar)
		if ball_ref.owner_player is SoccerPlayer and ball_ref.owner_player.get_team_id() == team_id:
			var holder: SoccerPlayer = ball_ref.owner_player as SoccerPlayer
			if not holder.is_human_controlled:
				if pass_just:
					holder.ai_pass_to_specific(self, false)
				elif lob_just:
					holder.ai_pass_to_specific(self, true)
		# 2) Top rakipte veya bostaysa: Kaleciysen ucma (Dive), saha oyuncusuysan kayarak top kapma (Slide Tackle)
		if tackle_just:
			if role == "GK" and dive_cooldown <= 0.0:
				var z_pick: float = signf(move_dir.z) if absf(move_dir.z) > 0.1 else signf(ball_ref.global_position.z - global_position.z)
				if absf(z_pick) < 0.1:
					z_pick = 1.0
				dive_dir_z = z_pick
				dive_timer = 0.42
				dive_cooldown = 1.05
				SoundManager.play("skill_whoosh", -2.0, 0.08)
			elif tackle_cooldown <= 0.0:
				_start_slide_tackle(move_dir)

func _start_slide_tackle(aim_dir: Vector3) -> void:
	var lunge_dir: Vector3 = aim_dir if aim_dir.length() > 0.1 else (ball_ref.global_position - global_position)
	lunge_dir.y = 0.0
	if lunge_dir.length() > 0.05:
		tackle_dir = lunge_dir.normalized()
		facing_dir = tackle_dir
		tackle_timer = 0.32
		tackle_cooldown = 1.05
		_slide_dust_timer = 0.0
		SoundManager.play("tackle_slide", -1.0, 0.08)

func _execute_shot(aim_input: Vector3, power_ratio: float) -> void:
	var enemy_goal := Vector3(pitch_half_length if team_id == 0 else -pitch_half_length, 0.0, 0.0)
	var to_goal := enemy_goal - global_position
	to_goal.y = 0.0
	var goal_dir := to_goal.normalized() if to_goal.length() > 0.1 else facing_dir

	var dir := aim_input if aim_input.length() > 0.1 else facing_dir
	# Kaleye bakiyorsak kucuk bir hedef yardimi ekle (arcade keyfi icin)
	if dir.dot(goal_dir) > 0.35:
		dir = dir.lerp(goal_dir, 0.32).normalized()

	var power := lerpf(16.5, 31.5, power_ratio) * _shoot_mult
	var lift := lerpf(2.2, 8.8, power_ratio)
	var kick_vel := Vector3(dir.x * power, lift, dir.z * power)
	var spin := Vector3(0.0, (randf() - 0.5) * 11.0, 0.0)

	ball_ref.kick(kick_vel, self, spin)
	SoundManager.play("kick_hard" if power_ratio > 0.45 else "kick_soft", 0.5 if power_ratio > 0.7 else -1.0, 0.07)
	facing_dir = dir
	kick_anim_timer = 0.26
	shot_taken.emit(self, power_ratio)

func _execute_pass(aim_input: Vector3, is_lob: bool) -> void:
	var dir := aim_input if aim_input.length() > 0.1 else facing_dir
	var target: SoccerPlayer = _find_best_pass_target(dir)

	var kick_vel: Vector3
	if target != null:
		var lead_pos := target.global_position + Vector3(target.velocity.x, 0.0, target.velocity.z) * 0.32
		var to_target := lead_pos - global_position
		to_target.y = 0.0
		var dist := maxf(to_target.length(), 1.0)
		var pass_dir := to_target.normalized()
		facing_dir = pass_dir
		if is_lob:
			var speed := clampf(dist * 0.72 + 7.5, 13.0, 24.5) * _pass_mult
			kick_vel = Vector3(pass_dir.x * speed, clampf(dist * 0.24 + 5.5, 7.5, 11.2), pass_dir.z * speed)
		else:
			var speed := clampf(dist * 0.92 + 8.5, 13.5, 25.0) * _pass_mult
			kick_vel = Vector3(pass_dir.x * speed, 0.75, pass_dir.z * speed)
		ball_ref.kick(kick_vel, self)
		SoundManager.play("kick_soft", -1.5, 0.08)
		kick_anim_timer = 0.22
		passed_to_teammate.emit(target)
	else:
		# Takim arkadasi bulunamazsa bakilan yone gonder
		var speed := 18.0 if not is_lob else 16.5
		var lift := 1.0 if not is_lob else 8.8
		ball_ref.kick(Vector3(dir.x * speed, lift, dir.z * speed), self)
		SoundManager.play("kick_soft", -1.5, 0.08)
		facing_dir = dir
		kick_anim_timer = 0.22

func _find_best_pass_target(aim_dir: Vector3) -> SoccerPlayer:
	if match_manager == null:
		return null
	var teammates: Array = match_manager.get_team_players(team_id)
	var best_mate: SoccerPlayer = null
	var best_score: float = -999.0
	var fallback_mate: SoccerPlayer = null
	var fallback_dist: float = 9999.0

	for item in teammates:
		var mate := item as SoccerPlayer
		if mate == null or mate == self or not is_instance_valid(mate):
			continue
		var delta_vec: Vector3 = mate.global_position - global_position
		delta_vec.y = 0.0
		var dist: float = delta_vec.length()
		if dist < 2.2 or dist > 50.0:
			continue
		if mate.role != "GK" and dist < fallback_dist:
			fallback_dist = dist
			fallback_mate = mate
		var dir_to_mate: Vector3 = delta_vec / dist
		var align: float = dir_to_mate.dot(aim_dir)
		if align < 0.14:
			continue
		var score: float = align * 2.6 - (dist / 45.0)
		if mate.role != "GK":
			score += 0.40
		if score > best_score:
			best_score = score
			best_mate = mate

	return best_mate if best_mate != null else fallback_mate

func ai_pass_to_specific(target: SoccerPlayer, is_lob: bool) -> void:
	if not has_ball() or target == null or not is_instance_valid(target):
		return
	var lead_pos := target.global_position + Vector3(target.velocity.x, 0.0, target.velocity.z) * 0.28
	var to_target := lead_pos - global_position
	to_target.y = 0.0
	var dist := maxf(to_target.length(), 1.0)
	var pass_dir := to_target.normalized()
	facing_dir = pass_dir
	var kick_vel: Vector3
	if is_lob:
		var speed := clampf(dist * 0.72 + 7.5, 13.0, 23.0)
		kick_vel = Vector3(pass_dir.x * speed, clampf(dist * 0.22 + 5.5, 7.5, 10.5), pass_dir.z * speed)
	else:
		var speed := clampf(dist * 0.90 + 8.5, 13.5, 24.0)
		kick_vel = Vector3(pass_dir.x * speed, 0.7, pass_dir.z * speed)
	ball_ref.kick(kick_vel, self)
	SoundManager.play("kick_soft", -2.5, 0.08)
	kick_anim_timer = 0.22

func _handle_ball_pickup() -> void:
	if ball_ref == null or stun_timer > 0.0:
		return
	var to_ball := ball_ref.global_position - global_position
	var flat_dist := Vector2(to_ball.x, to_ball.z).length()
	var grab_radius := 1.25 if role == "GK" else 0.95
	var max_height := 2.05 if role == "GK" else 1.25
	if role == "GK" and dive_timer > 0.0:
		grab_radius = 1.72
		max_height = 2.40

	if flat_dist <= grab_radius and ball_ref.global_position.y <= max_height:
		if ball_ref.owner_player == null:
			# Hizli gelen sutu kaleci bloklayabilir veya oyuncu kontrol edebilir
			var ball_speed := ball_ref.linear_velocity.length()
			if role == "GK" and ball_speed > 12.5:
				# Kurtaris! Topu yana veya ileri yumrukla/cel
				var clear_dir := Vector3(1.0 if team_id == 0 else -1.0, 0.38, clampf(to_ball.z * 1.4, -0.85, 0.85)).normalized()
				ball_ref.kick(clear_dir * 14.5, self)
				SoundManager.play("save_block", 1.5, 0.06)
				kick_anim_timer = 0.28
				goalkeeper_saved.emit(self)
			else:
				ball_ref.claim_by(self)
				if not is_human_controlled:
					ai_hold_timer = 0.0
		elif ball_ref.owner_player != self and ball_ref.owner_player.get_team_id() != team_id:
			# Calim sirasinda pasif top kapmaya karsi koruma
			var holder_skill: bool = (ball_ref.owner_player is SoccerPlayer) and ((ball_ref.owner_player as SoccerPlayer).skill_timer > 0.0)
			if not holder_skill and flat_dist < 0.72 and tackle_cooldown <= 0.0 and not is_human_controlled:
				var prev_owner := ball_ref.owner_player
				if ball_ref.claim_by(self):
					if prev_owner is SoccerPlayer:
						(prev_owner as SoccerPlayer).stun_timer = 0.45
					tackle_cooldown = 1.4

func _try_tackle_steal() -> void:
	if ball_ref == null:
		return
	var flat_dist: float = Vector2(ball_ref.global_position.x - global_position.x, ball_ref.global_position.z - global_position.z).length()
	if flat_dist <= 1.68 and ball_ref.global_position.y <= 1.45:
		var prev_owner := ball_ref.owner_player
		if prev_owner is SoccerPlayer and prev_owner != self and prev_owner.get_team_id() != team_id:
			var victim: SoccerPlayer = prev_owner as SoccerPlayer
			victim.stun_timer = 0.72
			ball_ref.release_owner(victim)
			if ball_ref.claim_by(self):
				SoundManager.play("kick_soft", 0.5, 0.08)
				ball_stolen.emit(self, victim)
		elif prev_owner == null:
			ball_ref.claim_by(self)

func _spawn_slide_dust() -> void:
	if get_parent() == null:
		return
	var puff := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	var sz: float = randf_range(0.14, 0.24)
	pbox.size = Vector3(sz, sz, sz)
	puff.mesh = pbox
	var is_grass: bool = randf() < 0.5
	var col: Color = Color(0.24, 0.62, 0.26, 0.75) if is_grass else Color(0.76, 0.70, 0.54, 0.65)
	puff.material_override = _make_mat(col, 0.9, true, col.a)
	get_parent().add_child(puff)
	puff.global_position = global_position + Vector3(randf_range(-0.28, 0.28), 0.12, randf_range(-0.28, 0.28))
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "position", puff.position + Vector3(randf_range(-0.35, 0.35), randf_range(0.32, 0.65), randf_range(-0.35, 0.35)), 0.34)
	tw.tween_property(puff, "scale", Vector3(0.05, 0.05, 0.05), 0.34)
	tw.chain().tween_callback(puff.queue_free)

func _process_ai_control(delta: float) -> void:
	if role == "GK":
		_process_gk_ai(delta)
		return

	var attack_dir := 1.0 if team_id == 0 else -1.0
	var enemy_goal := Vector3(attack_dir * pitch_half_length, 0.0, 0.0)

	# 1) Top bu AI oyuncusundaysa
	if has_ball():
		ai_hold_timer += delta
		ai_decision_timer -= delta
		var to_goal := enemy_goal - global_position
		to_goal.y = 0.0
		var dist_to_goal := to_goal.length()
		var goal_dir := to_goal.normalized() if dist_to_goal > 0.1 else Vector3(attack_dir, 0.0, 0.0)

		# Kaleye yakinsa sut cek
		if dist_to_goal < 21.0 and ai_hold_timer > 0.35:
			var aim_z := randf_range(-goal_width * 0.36, goal_width * 0.36)
			var target_pt := Vector3(enemy_goal.x, 0.0, aim_z)
			var shot_dir := (target_pt - global_position)
			shot_dir.y = 0.0
			_execute_shot(shot_dir.normalized(), randf_range(0.55, 0.90))
			return

		# Baski altindaysa veya biraz top surduyse pas ver
		if ai_decision_timer <= 0.0:
			ai_decision_timer = randf_range(0.45, 0.85)
			var under_pressure := _is_opponent_nearby(3.8)
			if under_pressure or ai_hold_timer > 1.7:
				var mate := _find_ai_forward_pass_target(attack_dir)
				if mate != null:
					ai_pass_to_specific(mate, dist_to_goal > 28.0 and randf() < 0.25)
					return

		# Kaleye dogru top sur
		_steer_toward(global_position + goal_dir * 6.0, BASE_SPEED * 0.86, delta)
		return

	# 2) Top baska oyuncudaysa veya bostaysa
	var should_press: bool = match_manager.should_ai_press_ball(self)
	if should_press:
		var chase_target := ball_ref.global_position
		chase_target.y = 0.0
		var dist_ball: float = Vector2(chase_target.x - global_position.x, chase_target.z - global_position.z).length()
		if ball_ref.owner_player != null and ball_ref.owner_player.get_team_id() != team_id and dist_ball > 1.3 and dist_ball < 2.7 and tackle_cooldown <= 0.0 and randf() < 0.025:
			var to_b: Vector3 = (chase_target - global_position)
			to_b.y = 0.0
			_start_slide_tackle(to_b.normalized())
			tackle_cooldown = 2.6
			return
		_steer_toward(chase_target, SPRINT_SPEED * 0.88, delta)
		return

	# 3) Formasyon hareketi (topun pozisyonuna gore dinamik kayma)
	var ball_ratio_x := clampf(ball_ref.global_position.x / pitch_half_length, -1.0, 1.0)
	var ball_ratio_z := clampf(ball_ref.global_position.z / pitch_half_width, -1.0, 1.0)

	var shift_x := ball_ratio_x * (pitch_half_length * 0.38)
	var shift_z := ball_ratio_z * (pitch_half_width * 0.28)

	# Eger top bizim takimdaysa ileri destek kosusu yap
	if ball_ref.owner_player != null and ball_ref.owner_player.get_team_id() == team_id:
		shift_x += attack_dir * 6.5

	var target_pos := Vector3(
		clampf(home_anchor.x + shift_x, -pitch_half_length + 3.0, pitch_half_length - 3.0),
		0.0,
		clampf(home_anchor.z + shift_z, -pitch_half_width + 2.2, pitch_half_width - 2.2)
	)
	var dist := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()
	if dist > 1.2:
		var move_spd := BASE_SPEED * (0.95 if dist > 8.0 else 0.72)
		_steer_toward(target_pos, move_spd, delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		# Topa dogru yuzunu don
		var look_ball := ball_ref.global_position - global_position
		look_ball.y = 0.0
		if look_ball.length() > 0.2:
			facing_dir = facing_dir.lerp(look_ball.normalized(), clampf(8.0 * delta, 0.0, 1.0)).normalized()

func _process_gk_ai(delta: float) -> void:
	var own_goal_x := -pitch_half_length + 1.8 if team_id == 0 else pitch_half_length - 1.8
	var out_dir := 1.0 if team_id == 0 else -1.0

	if has_ball():
		ai_hold_timer += delta
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		facing_dir = Vector3(out_dir, 0.0, 0.0)
		if ai_hold_timer > 0.65:
			var mate := _find_ai_forward_pass_target(out_dir)
			if mate != null:
				ai_pass_to_specific(mate, true)
			else:
				ball_ref.kick(Vector3(out_dir * 20.0, 7.5, randf_range(-4.0, 4.0)), self)
			ai_hold_timer = 0.0
		return

	# Gelen sert suta ucma (Dive) tahmini
	var bvel: Vector3 = ball_ref.linear_velocity
	var moving_toward_goal: bool = (bvel.x < -7.5 and team_id == 0) or (bvel.x > 7.5 and team_id == 1)
	if moving_toward_goal and ball_ref.owner_player == null and dive_cooldown <= 0.0:
		var dx: float = absf(own_goal_x - ball_ref.global_position.x)
		if dx < 22.0 and absf(bvel.x) > 1.0:
			var time_to_line: float = dx / absf(bvel.x)
			if time_to_line > 0.05 and time_to_line < 0.80:
				var pred_z: float = clampf(ball_ref.global_position.z + bvel.z * time_to_line, -goal_width * 0.54, goal_width * 0.54)
				var z_diff: float = pred_z - global_position.z
				if absf(z_diff) > 1.1:
					dive_dir_z = signf(z_diff)
					dive_timer = 0.42
					dive_cooldown = 1.25
					SoundManager.play("skill_whoosh", -3.0, 0.1)
					return

	# Top kale sahasindaysa ve yakinsa cikip al
	var ball_dist_to_goal := Vector2(ball_ref.global_position.x - own_goal_x, ball_ref.global_position.z).length()
	if ball_dist_to_goal < 7.2 and ball_ref.owner_player == null:
		_steer_toward(Vector3(ball_ref.global_position.x, 0.0, ball_ref.global_position.z), SPRINT_SPEED * 0.88, delta)
		return

	# Kalede aci kapat
	var desired_z := clampf(ball_ref.global_position.z * 0.48, -goal_width * 0.46, goal_width * 0.46)
	var step_out := clampf((18.0 - ball_dist_to_goal) * 0.14, 0.0, 2.5)
	var target := Vector3(own_goal_x + out_dir * step_out, 0.0, desired_z)
	_steer_toward(target, BASE_SPEED * 1.10, delta)

	var to_ball := ball_ref.global_position - global_position
	to_ball.y = 0.0
	if to_ball.length() > 0.2:
		facing_dir = facing_dir.lerp(to_ball.normalized(), clampf(12.0 * delta, 0.0, 1.0)).normalized()

func _steer_toward(target: Vector3, max_speed: float, delta: float) -> void:
	var diff := target - global_position
	diff.y = 0.0
	var dist := diff.length()
	if dist < 0.25:
		velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
		return
	var dir := diff / dist
	var spd := max_speed if dist > 1.5 else max_speed * (dist / 1.5)
	velocity.x = move_toward(velocity.x, dir.x * spd, 28.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 28.0 * delta)
	facing_dir = facing_dir.lerp(dir, clampf(11.0 * delta, 0.0, 1.0)).normalized()

func _is_opponent_nearby(radius: float) -> bool:
	var enemies: Array = match_manager.get_team_players(1 - team_id)
	for item in enemies:
		var e := item as SoccerPlayer
		if e != null and is_instance_valid(e) and global_position.distance_to(e.global_position) < radius:
			return true
	return false

func _find_ai_forward_pass_target(attack_dir: float) -> SoccerPlayer:
	var mates: Array = match_manager.get_team_players(team_id)
	var best: SoccerPlayer = null
	var best_score: float = -999.0
	for item in mates:
		var m := item as SoccerPlayer
		if m == null or m == self or not is_instance_valid(m) or m.role == "GK":
			continue
		var d: float = global_position.distance_to(m.global_position)
		if d < 5.0 or d > 36.0:
			continue
		var forward_gain: float = (m.global_position.x - global_position.x) * attack_dir
		var score: float = forward_gain * 0.45 - d * 0.12
		if m.is_human_controlled:
			score += 3.5 # AI, insan oyuncuyu paslarda biraz daha cok tercih etsin
		if score > best_score:
			best_score = score
			best = m
	return best

func _update_charge_bar() -> void:
	if _charge_bar_bg == null or _charge_bar_fill == null:
		return
	_charge_bar_bg.visible = is_local_viewer_player and shot_charging
	if _charge_bar_bg.visible:
		if camera_ref != null and is_instance_valid(camera_ref):
			_charge_bar_bg.look_at(camera_ref.global_position, Vector3.UP)
		var ratio := clampf(shot_charge, 0.05, 1.0)
		_charge_bar_fill.scale.x = ratio
		_charge_bar_fill.position.x = -0.43 * (1.0 - ratio)
		var bar_col := Color(0.18, 0.95, 0.42).lerp(Color(0.98, 0.22, 0.14), ratio)
		var mat := _charge_bar_fill.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = bar_col

func _update_pass_target_visuals() -> void:
	if _pass_aim_beam == null:
		return
	var local_has_ball: bool = is_local_viewer_player and ball_ref != null and (ball_ref.owner_player == self or (is_remote_proxy and Vector2(ball_ref.global_position.x - global_position.x, ball_ref.global_position.z - global_position.z).length() < 1.25))
	if not local_has_ball:
		_current_pass_target = null
		_pass_aim_beam.visible = false
		return

	var input_dir: Vector3 = _get_camera_relative_input()
	var aim_dir: Vector3 = input_dir if input_dir.length() > 0.1 else facing_dir
	_current_pass_target = _find_best_pass_target(aim_dir)
	if _current_pass_target != null and is_instance_valid(_current_pass_target):
		var start_pt := Vector3(global_position.x, 0.055, global_position.z)
		var end_pt := Vector3(_current_pass_target.global_position.x, 0.055, _current_pass_target.global_position.z)
		var seg: Vector3 = end_pt - start_pt
		var seg_len: float = seg.length()
		if seg_len > 1.2:
			_pass_aim_beam.visible = true
			_pass_aim_beam.global_position = (start_pt + end_pt) * 0.5
			_pass_aim_beam.scale = Vector3(1.0, 1.0, maxf(0.1, seg_len - 1.2))
			_pass_aim_beam.look_at(end_pt, Vector3.UP)
		else:
			_pass_aim_beam.visible = false
	else:
		_pass_aim_beam.visible = false

func _animate_character(delta: float) -> void:
	if _visual_root == null:
		return
	var target_yaw := atan2(facing_dir.x, facing_dir.z)
	if skill_timer > 0.0:
		# 360 derece Rulet calim donusu
		var spin_progress: float = 1.0 - (skill_timer / 0.36)
		_visual_root.rotation.y = target_yaw + spin_progress * TAU
	else:
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(14.0 * delta, 0.0, 1.0))

	# Kayarak top kapma: yere alcak yatma + bacak uzatma pozu
	var target_pitch: float = -1.12 if tackle_timer > 0.0 else 0.0
	var target_y: float = -0.38 if tackle_timer > 0.0 else 0.0
	_visual_root.rotation.x = lerpf(_visual_root.rotation.x, target_pitch, clampf(18.0 * delta, 0.0, 1.0))
	_visual_root.position.y = lerpf(_visual_root.position.y, target_y, clampf(18.0 * delta, 0.0, 1.0))

	var target_roll: float = 0.0
	if dive_timer > 0.0:
		var side_sign: float = -dive_dir_z if team_id == 0 else dive_dir_z
		target_roll = side_sign * 1.22
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, target_roll, clampf(18.0 * delta, 0.0, 1.0))

	var hspeed := Vector2(velocity.x, velocity.z).length()
	if tackle_timer > 0.0:
		# Kayma pozu: sag bacak ileri duz uzanir, sol bacak geriye katlanir
		_right_leg.rotation.x = -1.25
		_left_leg.rotation.x = 0.72
		_left_arm.rotation.x = 0.65
		_right_arm.rotation.x = -0.45
	elif dive_timer > 0.0:
		# Kaleci ucus pozu: kollar yukari uzanir
		_left_arm.rotation.x = -2.4
		_right_arm.rotation.x = -2.4
		_left_leg.rotation.x = 0.25
		_right_leg.rotation.x = -0.25
	elif hspeed > 0.4:
		_run_phase += hspeed * delta * 2.1
		var swing := sin(_run_phase) * clampf(hspeed / SPRINT_SPEED, 0.25, 1.0) * 0.85
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.75
		_right_arm.rotation.x = swing * 0.75
	else:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, 12.0 * delta)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, 12.0 * delta)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, 12.0 * delta)
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, 12.0 * delta)

	# Sut bacak savurma animasyonu
	if kick_anim_timer > 0.0:
		_right_leg.rotation.x = -1.15
