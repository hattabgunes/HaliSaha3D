extends RigidBody3D
class_name SoccerBall

signal hit_goalpost(impact_speed: float)

const BALL_RADIUS: float = 0.24
const TRAIL_COUNT: int = 7

var owner_player: Node3D = null
var last_touch_player: Node3D = null
var last_touch_team: int = -1
var pickup_lock_timer: float = 0.0
var last_kicker: Node3D = null
var is_remote_proxy: bool = false
var _net_pos: Vector3 = Vector3.ZERO
var _net_vel: Vector3 = Vector3.ZERO
var _net_has_pos: bool = false

var _pending_reset: bool = false
var _reset_position: Vector3 = Vector3(0.0, 0.4, 0.0)
var _pending_kick: bool = false
var _kick_velocity: Vector3 = Vector3.ZERO
var _kick_spin: Vector3 = Vector3.ZERO
var _curve_spin_y: float = 0.0
var _post_sfx_cooldown: float = 0.0

var _ground_marker: MeshInstance3D = null
var _trail_nodes: Array[MeshInstance3D] = []
var _trail_positions: Array[Vector3] = []
var _trail_timer: float = 0.0

func _ready() -> void:
	add_to_group("ball")
	collision_layer = 4
	collision_mask = 1
	mass = 0.45
	gravity_scale = 1.65
	linear_damp = 0.38
	angular_damp = 0.55
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.62
	phys.friction = 0.52
	physics_material_override = phys

	_build_collision_and_visuals()
	_build_shot_trail()

func _build_collision_and_visuals() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	add_child(col)

	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.97, 0.97, 0.98)
	white_mat.roughness = 0.35

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.11, 0.13, 0.17)
	dark_mat.roughness = 0.45

	var ball_mesh := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = BALL_RADIUS
	smesh.height = BALL_RADIUS * 2.0
	smesh.radial_segments = 16
	smesh.rings = 10
	ball_mesh.mesh = smesh
	ball_mesh.material_override = white_mat
	visual.add_child(ball_mesh)

	# Donus hareketini gormek icin 6 siyah yama
	var patch_dirs: Array[Vector3] = [
		Vector3.RIGHT, Vector3.LEFT,
		Vector3.UP, Vector3.DOWN,
		Vector3.FORWARD, Vector3.BACK
	]
	for d: Vector3 in patch_dirs:
		var patch := MeshInstance3D.new()
		var pmesh := SphereMesh.new()
		pmesh.radius = BALL_RADIUS * 0.42
		pmesh.height = BALL_RADIUS * 0.84
		pmesh.radial_segments = 8
		pmesh.rings = 5
		patch.mesh = pmesh
		patch.position = d * (BALL_RADIUS * 0.66)
		patch.material_override = dark_mat
		visual.add_child(patch)

	# Havadayken topun yere dusecegi noktayi gosteren halka
	_ground_marker = MeshInstance3D.new()
	var gmesh := CylinderMesh.new()
	gmesh.top_radius = 0.34
	gmesh.bottom_radius = 0.34
	gmesh.height = 0.02
	_ground_marker.mesh = gmesh
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.05, 0.05, 0.05, 0.42)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_marker.material_override = gmat
	_ground_marker.top_level = true
	add_child(_ground_marker)

func _build_shot_trail() -> void:
	for i in range(TRAIL_COUNT):
		var frac: float = 1.0 - float(i) / float(TRAIL_COUNT)
		var dot := MeshInstance3D.new()
		var smesh := SphereMesh.new()
		smesh.radius = BALL_RADIUS * lerpf(0.28, 0.78, frac)
		smesh.height = smesh.radius * 2.0
		smesh.radial_segments = 8
		smesh.rings = 5
		dot.mesh = smesh

		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.82, 0.25, frac * 0.45)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot.material_override = mat
		dot.top_level = true
		dot.visible = false
		add_child(dot)
		_trail_nodes.append(dot)
		_trail_positions.append(Vector3.ZERO)

func _on_body_entered(body: Node) -> void:
	var spd: float = linear_velocity.length()
	if body.is_in_group("goal_frame") and spd > 6.5 and _post_sfx_cooldown <= 0.0:
		_post_sfx_cooldown = 0.45
		SoundManager.play("post_hit", 1.5, 0.05)
		hit_goalpost.emit(spd)
	elif spd > 9.5 and global_position.y > 0.35 and _post_sfx_cooldown <= 0.0:
		# Duvara sert carpma
		_post_sfx_cooldown = 0.20
		SoundManager.play("kick_soft", -4.0, 0.10)

func set_remote_proxy(enabled: bool) -> void:
	is_remote_proxy = enabled
	freeze = enabled

func apply_network_state(pos: Vector3, vel: Vector3) -> void:
	_net_pos = pos
	_net_vel = vel
	_net_has_pos = true

func _physics_process(delta: float) -> void:
	if is_remote_proxy:
		if _net_has_pos:
			global_position = global_position.lerp(_net_pos, clampf(22.0 * delta, 0.0, 1.0))
			linear_velocity = _net_vel
		if _ground_marker != null:
			_ground_marker.global_position = Vector3(global_position.x, 0.03, global_position.z)
			var hf: float = clampf(1.0 - (global_position.y - BALL_RADIUS) * 0.12, 0.45, 1.15)
			_ground_marker.scale = Vector3(hf, 1.0, hf)
		_update_shot_trail(delta)
		return

	if pickup_lock_timer > 0.0:
		pickup_lock_timer = maxf(0.0, pickup_lock_timer - delta)
		if pickup_lock_timer <= 0.0:
			last_kicker = null

	if _post_sfx_cooldown > 0.0:
		_post_sfx_cooldown = maxf(0.0, _post_sfx_cooldown - delta)

	# Zemin golge halkasini guncelle
	if _ground_marker != null:
		_ground_marker.global_position = Vector3(global_position.x, 0.03, global_position.z)
		var height_factor: float = clampf(1.0 - (global_position.y - BALL_RADIUS) * 0.12, 0.45, 1.15)
		_ground_marker.scale = Vector3(height_factor, 1.0, height_factor)

	# Guclu sut izi guncelleme
	_update_shot_trail(delta)

	# Eger sahip oyuncu cok uzaklastiysa veya sahneden ciktiysa sahipligi birak
	if owner_player != null:
		if not is_instance_valid(owner_player):
			owner_player = null
		else:
			var flat_dist: float = Vector2(global_position.x - owner_player.global_position.x, global_position.z - owner_player.global_position.z).length()
			if flat_dist > 2.45 or global_position.y > 1.75:
				owner_player = null

	# Guvenlik: top bir sekilde saha altina duserse merkeze al
	if global_position.y < -3.0:
		reset_to(Vector3(0.0, 0.6, 0.0))

func _update_shot_trail(delta: float) -> void:
	var spd: float = linear_velocity.length()
	var show_trail: bool = owner_player == null and spd > 16.0
	_trail_timer += delta
	if _trail_timer >= 0.018:
		_trail_timer = 0.0
		for i in range(TRAIL_COUNT - 1, 0, -1):
			_trail_positions[i] = _trail_positions[i - 1]
		_trail_positions[0] = global_position

	for i in range(TRAIL_COUNT):
		var node: MeshInstance3D = _trail_nodes[i]
		node.visible = show_trail
		if show_trail:
			node.global_position = _trail_positions[i]

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_reset:
		_pending_reset = false
		owner_player = null
		_curve_spin_y = 0.0
		pickup_lock_timer = 0.15
		var xf: Transform3D = state.transform
		xf.origin = _reset_position
		state.transform = xf
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		for i in range(TRAIL_COUNT):
			_trail_positions[i] = _reset_position
		return

	if _pending_kick:
		_pending_kick = false
		owner_player = null
		state.linear_velocity = _kick_velocity
		state.angular_velocity = _kick_spin
		_curve_spin_y = _kick_spin.y
		return

	# Top bir oyuncunun ayagindaysa yumusak top surme (dribble) uygula
	if owner_player != null and is_instance_valid(owner_player) and pickup_lock_timer <= 0.0:
		_curve_spin_y = 0.0
		var facing: Vector3 = owner_player.get_facing_dir()
		var target_pos: Vector3 = owner_player.global_position + facing * 0.76
		target_pos.y = BALL_RADIUS + 0.02
		var diff: Vector3 = target_pos - state.transform.origin
		var owner_vel: Vector3 = owner_player.velocity
		var desired_vel: Vector3 = diff * 18.5 + Vector3(owner_vel.x, 0.0, owner_vel.z) * 0.62
		desired_vel.y = clampf(diff.y * 14.0, -4.0, 4.0)
		state.linear_velocity = desired_vel
		var roll_axis: Vector3 = Vector3.UP.cross(Vector3(desired_vel.x, 0.0, desired_vel.z))
		if roll_axis.length() > 0.05:
			state.angular_velocity = roll_axis.normalized() * (Vector2(desired_vel.x, desired_vel.z).length() / BALL_RADIUS)
	else:
		# Havada hafif Magnus falso etkisi
		if absf(_curve_spin_y) > 0.2 and state.transform.origin.y > BALL_RADIUS + 0.12:
			var hvel_air := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
			if hvel_air.length() > 6.0:
				var side_vec: Vector3 = Vector3.UP.cross(hvel_air.normalized())
				var curve_accel: Vector3 = side_vec * (_curve_spin_y * 0.42 * state.step)
				state.linear_velocity.x += curve_accel.x
				state.linear_velocity.z += curve_accel.z
			_curve_spin_y = move_toward(_curve_spin_y, 0.0, 3.2 * state.step)

		# Cimde ekstra yuvarlanma surtunmesi
		if state.transform.origin.y <= BALL_RADIUS + 0.09:
			_curve_spin_y = move_toward(_curve_spin_y, 0.0, 12.0 * state.step)
			var hvel := Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
			var hspeed: float = hvel.length()
			if hspeed > 0.08:
				var drag: float = minf(hspeed, 2.25 * state.step)
				var new_h: Vector3 = hvel.normalized() * (hspeed - drag)
				state.linear_velocity.x = new_h.x
				state.linear_velocity.z = new_h.z
			elif hspeed > 0.0:
				state.linear_velocity.x = 0.0
				state.linear_velocity.z = 0.0

func claim_by(player: Node3D) -> bool:
	if pickup_lock_timer > 0.0 and player == last_kicker:
		return false
	owner_player = player
	last_touch_player = player
	if player.has_method("get_team_id"):
		last_touch_team = player.get_team_id()
	return true

func release_owner(player: Node3D) -> void:
	if owner_player == player:
		owner_player = null

func kick(velocity_vec: Vector3, kicker: Node3D, spin_vec: Vector3 = Vector3.ZERO) -> void:
	owner_player = null
	last_kicker = kicker
	last_touch_player = kicker
	if kicker != null and kicker.has_method("get_team_id"):
		last_touch_team = kicker.get_team_id()
	pickup_lock_timer = 0.24
	_kick_velocity = velocity_vec
	_kick_spin = spin_vec
	_pending_kick = true

func reset_to(pos: Vector3) -> void:
	_reset_position = pos
	_pending_reset = true
	owner_player = null
	last_kicker = null
