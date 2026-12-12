extends Node3D
class_name PitchBuilder

signal goal_scored(scoring_team: int)

var pitch_length: float = 68.0
var pitch_width: float = 44.0
var goal_width: float = 7.6
var goal_height: float = 2.6
var goal_depth: float = 2.5
var walled_pitch: bool = true

func build_pitch(length: float, width: float, is_walled: bool) -> void:
	for child in get_children():
		child.queue_free()

	pitch_length = length
	pitch_width = width
	walled_pitch = is_walled

	if length >= 85.0:
		goal_width = 9.2
		goal_height = 2.9
		goal_depth = 2.8
	else:
		goal_width = 7.6
		goal_height = 2.6
		goal_depth = 2.5

	_build_environment()
	_build_ground_and_grass()
	_build_pitch_lines()
	_build_goals()
	_build_boundaries_and_stadium()
	_build_floodlights()

func _make_mat(color: Color, roughness: float = 0.85, metallic: float = 0.0, alpha: float = 1.0, emission_strength: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	return mat

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.24, 0.48)
	sky_mat.sky_horizon_color = Color(0.45, 0.68, 0.88)
	sky_mat.ground_bottom_color = Color(0.08, 0.14, 0.10)
	sky_mat.ground_horizon_color = Color(0.24, 0.36, 0.28)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "StadiumSun"
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(sun)

func _build_ground_and_grass() -> void:
	# Fiziksel zemin (StaticBody3D, Layer 1)
	var ground_body := StaticBody3D.new()
	ground_body.name = "PitchGround"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 0.65
	phys_mat.bounce = 0.42
	ground_body.physics_material_override = phys_mat

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(pitch_length + 34.0, 1.0, pitch_width + 34.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(col)
	add_child(ground_body)

	# Dis cevre koyu zemin
	var outer_mesh := MeshInstance3D.new()
	var outer_box := BoxMesh.new()
	outer_box.size = Vector3(pitch_length + 34.0, 0.2, pitch_width + 34.0)
	outer_mesh.mesh = outer_box
	outer_mesh.position = Vector3(0.0, -0.12, 0.0)
	outer_mesh.material_override = _make_mat(Color(0.11, 0.28, 0.14), 0.95)
	add_child(outer_mesh)

	# Iki tonlu cizgili cim seritleri
	var stripe_count: int = 12 if pitch_length < 80.0 else 16
	var stripe_len: float = pitch_length / float(stripe_count)
	var mat_light := _make_mat(Color(0.18, 0.56, 0.24), 0.9)
	var mat_dark := _make_mat(Color(0.14, 0.48, 0.20), 0.9)

	for i in range(stripe_count):
		var stripe := MeshInstance3D.new()
		var s_mesh := BoxMesh.new()
		s_mesh.size = Vector3(stripe_len, 0.04, pitch_width + 2.4)
		stripe.mesh = s_mesh
		var x_pos := -pitch_length * 0.5 + stripe_len * (float(i) + 0.5)
		stripe.position = Vector3(x_pos, -0.02, 0.0)
		stripe.material_override = mat_light if (i % 2 == 0) else mat_dark
		add_child(stripe)

func _add_line(pos: Vector3, size_xz: Vector2, mat: StandardMaterial3D) -> void:
	var line := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size_xz.x, 0.02, size_xz.y)
	line.mesh = mesh
	line.position = Vector3(pos.x, 0.012, pos.z)
	line.material_override = mat
	add_child(line)

func _add_circle_ring(center: Vector3, radius: float, thickness: float, segments: int, mat: StandardMaterial3D) -> void:
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var mid := (p0 + p1) * 0.5
		var seg_len := p0.distance_to(p1) + thickness * 0.35

		var seg := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(seg_len, 0.02, thickness)
		seg.mesh = mesh
		seg.position = Vector3(center.x + mid.x, 0.012, center.z + mid.z)
		seg.rotation.y = -atan2(p1.z - p0.z, p1.x - p0.x)
		seg.material_override = mat
		add_child(seg)

func _build_pitch_lines() -> void:
	var white := _make_mat(Color(0.96, 0.97, 0.96), 0.75)
	var lw := 0.20
	var hl := pitch_length * 0.5
	var hw := pitch_width * 0.5

	# Dis sinir cizgileri
	_add_line(Vector3(0.0, 0.0, -hw), Vector2(pitch_length + lw, lw), white)
	_add_line(Vector3(0.0, 0.0, hw), Vector2(pitch_length + lw, lw), white)
	_add_line(Vector3(-hl, 0.0, 0.0), Vector2(lw, pitch_width + lw), white)
	_add_line(Vector3(hl, 0.0, 0.0), Vector2(lw, pitch_width + lw), white)

	# Orta saha cizgisi, dairesi ve santra noktasi
	_add_line(Vector3(0.0, 0.0, 0.0), Vector2(lw, pitch_width), white)
	var center_radius := clampf(pitch_width * 0.16, 5.5, 9.2)
	_add_circle_ring(Vector3.ZERO, center_radius, lw, 32, white)
	_add_line(Vector3.ZERO, Vector2(0.55, 0.55), white)

	# Ceza sahalari ve kale sahalari
	var pen_depth := clampf(pitch_length * 0.16, 9.5, 16.0)
	var pen_width := clampf(pitch_width * 0.52, 18.0, 32.0)
	var box_depth := pen_depth * 0.40
	var box_width := pen_width * 0.48

	for side: float in [-1.0, 1.0]:
		var gx: float = side * hl
		var pen_inner_x: float = gx - side * pen_depth
		var pen_mid_x: float = (gx + pen_inner_x) * 0.5

		# Ceza sahasi
		_add_line(Vector3(pen_inner_x, 0.0, 0.0), Vector2(lw, pen_width), white)
		_add_line(Vector3(pen_mid_x, 0.0, -pen_width * 0.5), Vector2(pen_depth, lw), white)
		_add_line(Vector3(pen_mid_x, 0.0, pen_width * 0.5), Vector2(pen_depth, lw), white)

		# Kale sahasi
		var box_inner_x: float = gx - side * box_depth
		var box_mid_x: float = (gx + box_inner_x) * 0.5
		_add_line(Vector3(box_inner_x, 0.0, 0.0), Vector2(lw, box_width), white)
		_add_line(Vector3(box_mid_x, 0.0, -box_width * 0.5), Vector2(box_depth, lw), white)
		_add_line(Vector3(box_mid_x, 0.0, box_width * 0.5), Vector2(box_depth, lw), white)

		# Penalti noktasi
		_add_line(Vector3(gx - side * (pen_depth * 0.70), 0.0, 0.0), Vector2(0.45, 0.45), white)

func _build_goals() -> void:
	# Sol kale (-X): Ev sahibi korur, Deplasman (Team 1) gol atar
	_create_single_goal(-1.0, 1)
	# Sag kale (+X): Deplasman korur, Ev sahibi (Team 0) gol atar
	_create_single_goal(1.0, 0)

func _create_single_goal(side: float, scoring_team: int) -> void:
	var goal_root := Node3D.new()
	goal_root.name = "Goal_Left" if side < 0.0 else "Goal_Right"
	var goal_x := side * (pitch_length * 0.5)
	goal_root.position = Vector3(goal_x, 0.0, 0.0)
	add_child(goal_root)

	var post_mat := _make_mat(Color(0.97, 0.97, 0.99), 0.35, 0.2)
	var net_mat := _make_mat(Color(0.95, 0.98, 1.0), 0.9, 0.0, 0.28)
	var post_r := 0.10
	var hw := goal_width * 0.5

	# Direkler ve fileler icin fizik govdesi
	var body := StaticBody3D.new()
	body.add_to_group("goal_frame")
	body.collision_layer = 1
	body.collision_mask = 0
	var post_phys := PhysicsMaterial.new()
	post_phys.bounce = 0.65
	post_phys.friction = 0.3
	body.physics_material_override = post_phys
	goal_root.add_child(body)

	# Sol ve sag on direk
	for z_sign: float in [-1.0, 1.0]:
		var post_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = post_r
		cyl.bottom_radius = post_r
		cyl.height = goal_height
		post_mesh.mesh = cyl
		post_mesh.position = Vector3(0.0, goal_height * 0.5, z_sign * hw)
		post_mesh.material_override = post_mat
		goal_root.add_child(post_mesh)

		var pcol := CollisionShape3D.new()
		var pshape := CylinderShape3D.new()
		pshape.radius = post_r
		pshape.height = goal_height
		pcol.shape = pshape
		pcol.position = Vector3(0.0, goal_height * 0.5, z_sign * hw)
		body.add_child(pcol)

	# Ust direk (crossbar)
	var bar_mesh := MeshInstance3D.new()
	var bar_cyl := CylinderMesh.new()
	bar_cyl.top_radius = post_r
	bar_cyl.bottom_radius = post_r
	bar_cyl.height = goal_width + post_r * 2.0
	bar_mesh.mesh = bar_cyl
	bar_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bar_mesh.position = Vector3(0.0, goal_height, 0.0)
	bar_mesh.material_override = post_mat
	goal_root.add_child(bar_mesh)

	var bar_col := CollisionShape3D.new()
	var bar_shape := BoxShape3D.new()
	bar_shape.size = Vector3(post_r * 2.0, post_r * 2.0, goal_width)
	bar_col.shape = bar_shape
	bar_col.position = Vector3(0.0, goal_height, 0.0)
	body.add_child(bar_col)

	# Arka file panelleri (topu yakalar)
	var back_x := side * goal_depth
	var mid_x := side * (goal_depth * 0.5)

	_add_net_wall(goal_root, body, Vector3(back_x, goal_height * 0.5, 0.0), Vector3(0.12, goal_height, goal_width), net_mat)
	_add_net_wall(goal_root, body, Vector3(mid_x, goal_height * 0.5, -hw), Vector3(goal_depth, goal_height, 0.12), net_mat)
	_add_net_wall(goal_root, body, Vector3(mid_x, goal_height * 0.5, hw), Vector3(goal_depth, goal_height, 0.12), net_mat)
	_add_net_wall(goal_root, body, Vector3(mid_x, goal_height, 0.0), Vector3(goal_depth, 0.12, goal_width), net_mat)

	# Gol algilama alani (Area3D, sadece Layer 3 Ball dinler)
	var trigger := Area3D.new()
	trigger.name = "GoalTrigger"
	trigger.collision_layer = 8
	trigger.collision_mask = 4
	trigger.monitoring = true
	var tcol := CollisionShape3D.new()
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(goal_depth - 0.5, goal_height - 0.15, goal_width - 0.35)
	tcol.shape = tbox
	tcol.position = Vector3(side * (goal_depth * 0.5 + 0.22), goal_height * 0.5, 0.0)
	trigger.add_child(tcol)
	trigger.body_entered.connect(_on_goal_trigger_entered.bind(scoring_team))
	goal_root.add_child(trigger)

func _add_net_wall(parent_node: Node3D, body: StaticBody3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = mat
	parent_node.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	body.add_child(col)

func _on_goal_trigger_entered(body: Node3D, scoring_team: int) -> void:
	if body.is_in_group("ball"):
		goal_scored.emit(scoring_team)

func _build_boundaries_and_stadium() -> void:
	var margin := 0.25 if walled_pitch else 3.2
	var wall_h := 4.5 if walled_pitch else 2.2
	var hl := pitch_length * 0.5 + margin
	var hw := pitch_width * 0.5 + margin

	var wall_body := StaticBody3D.new()
	wall_body.name = "PitchWalls"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	var wphys := PhysicsMaterial.new()
	wphys.bounce = 0.55 if walled_pitch else 0.35
	wphys.friction = 0.25
	wall_body.physics_material_override = wphys
	add_child(wall_body)

	var board_mat := _make_mat(Color(0.09, 0.15, 0.26), 0.5, 0.1)
	var accent_mat := _make_mat(Color(0.10, 0.74, 0.55), 0.4, 0.1)
	var fence_mat := _make_mat(Color(0.82, 0.92, 0.98), 0.4, 0.0, 0.14)

	# Ust ve alt yan duvarlar (Z = -hw ve Z = +hw)
	for z_sign: float in [-1.0, 1.0]:
		var z_pos: float = z_sign * hw
		_add_wall_segment(wall_body, Vector3(0.0, wall_h * 0.5, z_pos), Vector3(hl * 2.0, wall_h, 0.35), board_mat, 1.1)
		_add_visual_box(Vector3(0.0, 1.15, z_pos), Vector3(hl * 2.0, 0.12, 0.38), accent_mat)
		if walled_pitch:
			_add_visual_box(Vector3(0.0, 2.8, z_pos), Vector3(hl * 2.0, 3.2, 0.08), fence_mat)

	# Kale arkasi duvarlari (kale boslugunu acik birak!)
	var side_seg_len := (hw * 2.0 - goal_width) * 0.5
	var side_seg_z := goal_width * 0.5 + side_seg_len * 0.5
	for x_sign: float in [-1.0, 1.0]:
		var x_pos: float = x_sign * hl
		for z_sign: float in [-1.0, 1.0]:
			_add_wall_segment(wall_body, Vector3(x_pos, wall_h * 0.5, z_sign * side_seg_z), Vector3(0.35, wall_h, side_seg_len), board_mat, 1.1)
			_add_visual_box(Vector3(x_pos, 1.15, z_sign * side_seg_z), Vector3(0.38, 0.12, side_seg_len), accent_mat)
			if walled_pitch:
				_add_visual_box(Vector3(x_pos, 2.8, z_sign * side_seg_z), Vector3(0.08, 3.2, side_seg_len), fence_mat)

		# Kale ustu gorunmez yuksek duvar (top saha disina ucmasin)
		if walled_pitch:
			var top_col := CollisionShape3D.new()
			var top_box := BoxShape3D.new()
			top_box.size = Vector3(0.35, 3.5, goal_width)
			top_col.shape = top_box
			top_col.position = Vector3(x_pos, goal_height + 1.85, 0.0)
			wall_body.add_child(top_col)
			_add_visual_box(Vector3(x_pos, goal_height + 1.5, 0.0), Vector3(0.08, 2.8, goal_width), fence_mat)
		else:
			# 11v11'de kale arkasinda ek guvenlik duvari
			var behind_col := CollisionShape3D.new()
			var behind_box := BoxShape3D.new()
			behind_box.size = Vector3(0.35, 5.0, goal_width + 2.0)
			behind_col.shape = behind_box
			behind_col.position = Vector3(x_sign * (hl + goal_depth + 1.2), 2.5, 0.0)
			wall_body.add_child(behind_col)

	# Stilize kucuk tribun basamaklari (her iki yan kenar disinda)
	var stand_mat := _make_mat(Color(0.20, 0.23, 0.29), 0.85)
	var seat_mat_a := _make_mat(Color(0.16, 0.42, 0.78), 0.7)
	var seat_mat_b := _make_mat(Color(0.80, 0.18, 0.22), 0.7)
	for z_sign: float in [-1.0, 1.0]:
		var base_z: float = z_sign * (hw + 3.6)
		for tier in range(3):
			var tier_z: float = base_z + z_sign * float(tier) * 1.5
			var tier_y: float = 0.55 + float(tier) * 0.9
			_add_visual_box(Vector3(0.0, tier_y, tier_z), Vector3(pitch_length * 0.86, 0.8, 1.4), stand_mat)
			_add_visual_box(Vector3(0.0, tier_y + 0.48, tier_z - z_sign * 0.1), Vector3(pitch_length * 0.84, 0.16, 0.9), seat_mat_a if z_sign < 0.0 else seat_mat_b)

func _add_wall_segment(body: StaticBody3D, col_pos: Vector3, col_size: Vector3, mat: StandardMaterial3D, visual_h: float) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	col.position = col_pos
	body.add_child(col)

	var vis_size := Vector3(col_size.x, visual_h, col_size.z)
	_add_visual_box(Vector3(col_pos.x, visual_h * 0.5, col_pos.z), vis_size, mat)

func _add_visual_box(pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	mesh_inst.material_override = mat
	add_child(mesh_inst)

func _build_floodlights() -> void:
	var pole_mat := _make_mat(Color(0.28, 0.32, 0.38), 0.5, 0.4)
	var lamp_mat := _make_mat(Color(1.0, 0.98, 0.88), 0.2, 0.0, 1.0, 2.8)
	var hl := pitch_length * 0.5 + 3.2
	var hw := pitch_width * 0.5 + 3.2

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var base_pos := Vector3(sx * hl, 0.0, sz * hw)
			var pole := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.22
			cyl.bottom_radius = 0.34
			cyl.height = 16.0
			pole.mesh = cyl
			pole.position = Vector3(base_pos.x, 8.0, base_pos.z)
			pole.material_override = pole_mat
			add_child(pole)

			var head := MeshInstance3D.new()
			var hbox := BoxMesh.new()
			hbox.size = Vector3(2.8, 1.0, 0.6)
			head.mesh = hbox
			head.material_override = lamp_mat
			add_child(head)
			head.position = Vector3(base_pos.x, 16.2, base_pos.z)
			head.look_at(Vector3.ZERO, Vector3.UP)
