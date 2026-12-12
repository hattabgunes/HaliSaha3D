extends Camera3D
class_name MatchCamera

var camera_mode: GameConfig.CameraMode = GameConfig.CameraMode.PRO_THIRD_PERSON
var ball_target: Node3D = null
var player_target: Node3D = null
var viewer_team_id: int = 0
var pitch_half_length: float = 34.0
var pitch_half_width: float = 22.0

var _smooth_look_at: Vector3 = Vector3.ZERO
var _initialized: bool = false
var _shake_trauma: float = 0.0

func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)

func setup(ball: Node3D, player: Node3D, half_len: float, half_wid: float, mode: GameConfig.CameraMode, team_id: int = 0) -> void:
	ball_target = ball
	player_target = player
	viewer_team_id = team_id
	pitch_half_length = half_len
	pitch_half_width = half_wid
	camera_mode = mode
	fov = 52.0 if mode == GameConfig.CameraMode.PRO_THIRD_PERSON else 46.0
	_initialized = false

func set_active_player(player: Node3D) -> void:
	player_target = player

func toggle_mode() -> GameConfig.CameraMode:
	if camera_mode == GameConfig.CameraMode.PRO_THIRD_PERSON:
		camera_mode = GameConfig.CameraMode.BROADCAST
		fov = 46.0
	else:
		camera_mode = GameConfig.CameraMode.PRO_THIRD_PERSON
		fov = 52.0
	return camera_mode

func get_mode_label() -> String:
	if camera_mode == GameConfig.CameraMode.PRO_THIRD_PERSON:
		return "Pro (3. Sahis)"
	return "Broadcast (TV)"

func _process(delta: float) -> void:
	if ball_target == null or not is_instance_valid(ball_target):
		return

	var ball_pos := ball_target.global_position
	var player_pos := player_target.global_position if (player_target != null and is_instance_valid(player_target)) else ball_pos

	var desired_pos: Vector3
	var desired_look: Vector3

	if camera_mode == GameConfig.CameraMode.PRO_THIRD_PERSON:
		# Pro Clubs / Hali Saha kamerasi: Oyuncunun arkasindan kendi hucum yonune bakar
		var atk_sign: float = 1.0 if viewer_team_id == 0 else -1.0
		var focus := player_pos.lerp(ball_pos, 0.36)
		desired_pos = Vector3(
			clampf(player_pos.x - atk_sign * 11.8, -pitch_half_length - 12.0, pitch_half_length + 12.0),
			7.8,
			clampf(player_pos.z * 0.72 + ball_pos.z * 0.16, -pitch_half_width - 5.0, pitch_half_width + 5.0)
		)
		desired_look = Vector3(
			focus.x + atk_sign * 5.2,
			1.15,
			focus.z
		)
	else:
		# FIFA / Broadcast TV kamerasi
		var focus := ball_pos.lerp(player_pos, 0.25)
		var zoom_scale := clampf(pitch_half_length / 34.0, 0.9, 1.35)
		desired_pos = Vector3(
			clampf(focus.x * 0.85, -pitch_half_length * 0.75, pitch_half_length * 0.75),
			20.5 * zoom_scale,
			clampf(focus.z * 0.45 + 24.0 * zoom_scale, 18.0, 44.0)
		)
		desired_look = Vector3(
			clampf(focus.x * 0.92, -pitch_half_length * 0.85, pitch_half_length * 0.85),
			0.4,
			clampf(focus.z * 0.65, -pitch_half_width * 0.75, pitch_half_width * 0.75)
		)

	if not _initialized:
		global_position = desired_pos
		_smooth_look_at = desired_look
		_initialized = true
	else:
		var follow_speed := 6.5 if camera_mode == GameConfig.CameraMode.PRO_THIRD_PERSON else 5.2
		global_position = global_position.lerp(desired_pos, clampf(follow_speed * delta, 0.0, 1.0))
		_smooth_look_at = _smooth_look_at.lerp(desired_look, clampf(8.5 * delta, 0.0, 1.0))

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var shake_mag: float = _shake_trauma * _shake_trauma * 0.55
		global_position += Vector3(
			randf_range(-shake_mag, shake_mag),
			randf_range(-shake_mag * 0.6, shake_mag * 0.6),
			randf_range(-shake_mag, shake_mag)
		)

	look_at(_smooth_look_at, Vector3.UP)
