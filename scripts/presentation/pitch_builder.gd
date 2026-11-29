extends Node3D
## Builds the V0.1 pitch placeholders: grass, markings, goals and the boundary
## that keeps the ball in play.
##
## Everything here is generated from PitchSpec instead of authored in the scene.
## That is a deliberate stage-1 trade-off: it keeps the repository free of binary
## assets, guarantees the visible lines match the coordinates the rules and the
## AI will use, and costs nothing when the real stadium arrives as a glTF scene
## in stage 8. PitchSpec remains the source of truth then too.
##
## Nothing in gameplay reads this node: it is presentation only.

@export var build_goals := true
@export var build_boundaries := true
@export var boundary_margin := 3.0
@export var boundary_height := 4.0

var _net_texture: ImageTexture


func _ready() -> void:
	_build_grass()
	_build_ground_body()
	_build_markings()
	if build_goals:
		_build_goal(1.0)
		_build_goal(-1.0)
	if build_boundaries:
		_build_boundaries()


# --- Grass and ground -------------------------------------------------------

func _build_grass() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(PitchSpec.LENGTH + 12.0, PitchSpec.WIDTH + 12.0)

	var shader := load("res://shaders/grass.gdshader") as Shader
	var material := ShaderMaterial.new()
	if shader != null:
		material.shader = shader
		material.set_shader_parameter("pitch_size", Vector2(PitchSpec.LENGTH, PitchSpec.WIDTH))
		material.set_shader_parameter("stripe_count", 16.0)

	var grass := MeshInstance3D.new()
	grass.name = "Grass"
	grass.mesh = plane
	grass.material_override = material
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass)


## A solid slab under the grass so the ball and the players have something to
## stand on. Without it a RigidBody3D ball falls forever.
func _build_ground_body() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	var material := PhysicsMaterial.new()
	material.friction = 0.6
	material.bounce = 0.3
	body.physics_material_override = material

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(PitchSpec.LENGTH + 12.0, 0.5, PitchSpec.WIDTH + 12.0)
	collision.shape = shape
	collision.position = Vector3(0.0, -0.25, 0.0)
	body.add_child(collision)
	add_child(body)


# --- Markings ---------------------------------------------------------------

func _build_markings() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hl := PitchSpec.HALF_LENGTH
	var hw := PitchSpec.HALF_WIDTH
	var width := PitchSpec.LINE_WIDTH

	# Touchlines and goal lines.
	_add_segment(surface, Vector2(-hl, -hw), Vector2(hl, -hw), width)
	_add_segment(surface, Vector2(-hl, hw), Vector2(hl, hw), width)
	_add_segment(surface, Vector2(-hl, -hw), Vector2(-hl, hw), width)
	_add_segment(surface, Vector2(hl, -hw), Vector2(hl, hw), width)

	# Halfway line, centre circle and centre spot.
	_add_segment(surface, Vector2(0.0, -hw), Vector2(0.0, hw), width)
	_add_arc(surface, Vector2.ZERO, PitchSpec.CENTER_CIRCLE_RADIUS, 0.0, TAU, width)
	_add_disc(surface, Vector2.ZERO, width * 1.2)

	for side in [1.0, -1.0]:
		var goal_line_x: float = side * hl

		# Penalty area.
		var box_x: float = side * (hl - PitchSpec.PENALTY_AREA_DEPTH)
		var half_box := PitchSpec.PENALTY_AREA_WIDTH * 0.5
		_add_segment(surface, Vector2(goal_line_x, -half_box), Vector2(box_x, -half_box), width)
		_add_segment(surface, Vector2(goal_line_x, half_box), Vector2(box_x, half_box), width)
		_add_segment(surface, Vector2(box_x, -half_box), Vector2(box_x, half_box), width)

		# Goal area.
		var area_x: float = side * (hl - PitchSpec.GOAL_AREA_DEPTH)
		var half_area := PitchSpec.GOAL_AREA_WIDTH * 0.5
		_add_segment(surface, Vector2(goal_line_x, -half_area), Vector2(area_x, -half_area), width)
		_add_segment(surface, Vector2(goal_line_x, half_area), Vector2(area_x, half_area), width)
		_add_segment(surface, Vector2(area_x, -half_area), Vector2(area_x, half_area), width)

		# Penalty spot and the arc that bulges out of the penalty area.
		var spot := Vector2(side * (hl - PitchSpec.PENALTY_SPOT), 0.0)
		_add_disc(surface, spot, width * 1.2)
		var edge_distance := PitchSpec.PENALTY_AREA_DEPTH - PitchSpec.PENALTY_SPOT
		var half_arc := acos(clampf(edge_distance / PitchSpec.CENTER_CIRCLE_RADIUS, -1.0, 1.0))
		var base_angle := PI if side > 0.0 else 0.0
		_add_arc(
			surface,
			spot,
			PitchSpec.CENTER_CIRCLE_RADIUS,
			base_angle - half_arc,
			base_angle + half_arc,
			width
		)

	# Corner arcs.
	for sx in [1.0, -1.0]:
		for sz in [1.0, -1.0]:
			var corner := Vector2(sx * hl, sz * hw)
			var inward := atan2(-sz, -sx)
			_add_arc(
				surface,
				corner,
				PitchSpec.CORNER_ARC_RADIUS,
				inward - PI * 0.25,
				inward + PI * 0.25,
				width,
				12
			)

	var markings := MeshInstance3D.new()
	markings.name = "Markings"
	markings.mesh = surface.commit()
	markings.material_override = _marking_material()
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(markings)


func _marking_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.95, 0.94)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	return material


## Straight painted line, drawn as a thin quad on the ground.
func _add_segment(surface: SurfaceTool, from: Vector2, to: Vector2, width: float) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.0001:
		return
	var direction := delta / length
	var half := width * 0.5
	# Extend the ends by half a line width so consecutive segments join cleanly.
	var start := from - direction * half
	var finish := to + direction * half
	var offset := Vector2(-direction.y, direction.x) * half
	_add_quad(surface, start - offset, start + offset, finish + offset, finish - offset)


func _add_quad(surface: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_add_vertex(surface, a)
	_add_vertex(surface, b)
	_add_vertex(surface, c)
	_add_vertex(surface, a)
	_add_vertex(surface, c)
	_add_vertex(surface, d)


func _add_vertex(surface: SurfaceTool, point: Vector2) -> void:
	surface.set_normal(Vector3.UP)
	surface.add_vertex(Vector3(point.x, PitchSpec.MARKING_HEIGHT, point.y))


func _add_arc(
	surface: SurfaceTool,
	center: Vector2,
	radius: float,
	from_angle: float,
	to_angle: float,
	width: float,
	segments := 48
) -> void:
	var steps := maxi(segments, 2)
	var previous := center + Vector2(cos(from_angle), sin(from_angle)) * radius
	for i in range(1, steps + 1):
		var angle := from_angle + (to_angle - from_angle) * float(i) / float(steps)
		var point := center + Vector2(cos(angle), sin(angle)) * radius
		_add_segment(surface, previous, point, width)
		previous = point


func _add_disc(surface: SurfaceTool, center: Vector2, radius: float, segments := 16) -> void:
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		var b := TAU * float(i + 1) / float(segments)
		_add_vertex(surface, center)
		_add_vertex(surface, center + Vector2(cos(a), sin(a)) * radius)
		_add_vertex(surface, center + Vector2(cos(b), sin(b)) * radius)


# --- Goals ------------------------------------------------------------------

func _build_goal(side: float) -> void:
	var goal := Node3D.new()
	goal.name = "Goal_%s" % ("away" if side > 0.0 else "home")
	goal.position = PitchSpec.goal_center(side)
	add_child(goal)

	var metal := _metal_material()
	var half_goal := PitchSpec.HALF_GOAL_WIDTH

	# Visual frame: two posts and a crossbar.
	for z in [-half_goal, half_goal]:
		_add_cylinder(goal, Vector3(0.0, PitchSpec.GOAL_HEIGHT * 0.5, z), PitchSpec.POST_RADIUS, PitchSpec.GOAL_HEIGHT, 0.0, metal)
	_add_cylinder(goal, Vector3(0.0, PitchSpec.GOAL_HEIGHT, 0.0), PitchSpec.POST_RADIUS, PitchSpec.GOAL_WIDTH, PI * 0.5, metal)

	# Collision for posts and crossbar, so a shot can hit the woodwork.
	var body := StaticBody3D.new()
	body.name = "Frame"
	goal.add_child(body)
	for z in [-half_goal, half_goal]:
		var post := CollisionShape3D.new()
		var post_shape := CylinderShape3D.new()
		post_shape.radius = PitchSpec.POST_RADIUS
		post_shape.height = PitchSpec.GOAL_HEIGHT
		post.shape = post_shape
		post.position = Vector3(0.0, PitchSpec.GOAL_HEIGHT * 0.5, z)
		body.add_child(post)

	var bar := CollisionShape3D.new()
	var bar_shape := CylinderShape3D.new()
	bar_shape.radius = PitchSpec.POST_RADIUS
	bar_shape.height = PitchSpec.GOAL_WIDTH
	bar.shape = bar_shape
	bar.position = Vector3(0.0, PitchSpec.GOAL_HEIGHT, 0.0)
	bar.rotation.x = PI * 0.5
	body.add_child(bar)

	_build_net(goal, side)


func _build_net(goal: Node3D, side: float) -> void:
	var material := _net_material()
	var half_goal := PitchSpec.HALF_GOAL_WIDTH
	var outward := side * PitchSpec.GOAL_DEPTH

	# Back panel.
	var back := BoxMesh.new()
	back.size = Vector3(0.03, PitchSpec.GOAL_HEIGHT, PitchSpec.GOAL_WIDTH)
	_add_panel(goal, back, material, Vector3(outward, PitchSpec.GOAL_HEIGHT * 0.5, 0.0))

	# Side panels.
	for z in [-half_goal, half_goal]:
		var side_mesh := BoxMesh.new()
		side_mesh.size = Vector3(PitchSpec.GOAL_DEPTH, PitchSpec.GOAL_HEIGHT, 0.03)
		_add_panel(goal, side_mesh, material, Vector3(outward * 0.5, PitchSpec.GOAL_HEIGHT * 0.5, z))


func _add_panel(parent: Node3D, mesh: Mesh, material: Material, position: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _add_cylinder(
	parent: Node3D,
	position: Vector3,
	radius: float,
	height: float,
	rotation_x: float,
	material: Material
) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation.x = rotation_x
	parent.add_child(instance)


func _metal_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.96, 0.97)
	material.roughness = 0.3
	material.metallic = 0.2
	return material


func _net_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _get_net_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_scale = Vector3(20.0, 8.0, 1.0)
	return material


## Procedural net: a transparent grid, so no binary asset is needed yet.
func _get_net_texture() -> ImageTexture:
	if _net_texture != null:
		return _net_texture
	var size := 32
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var on_line := x % 4 == 0 or y % 4 == 0
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.85) if on_line else Color(1.0, 1.0, 1.0, 0.0))
	_net_texture = ImageTexture.create_from_image(image)
	return _net_texture


# --- Boundaries -------------------------------------------------------------

## Invisible walls around the pitch. V0.1 has no throw-ins yet, so keeping the
## ball in play is better than losing it. The rules module replaces this with
## proper out-of-play handling in stage 7.
func _build_boundaries() -> void:
	var hl := PitchSpec.HALF_LENGTH + boundary_margin
	var hw := PitchSpec.HALF_WIDTH + boundary_margin
	var centre_y := boundary_height * 0.5
	_add_wall(Vector3(0.0, centre_y, -hw), Vector3(hl * 2.0 + 1.0, boundary_height, 1.0))
	_add_wall(Vector3(0.0, centre_y, hw), Vector3(hl * 2.0 + 1.0, boundary_height, 1.0))
	_add_wall(Vector3(-hl, centre_y, 0.0), Vector3(1.0, boundary_height, hw * 2.0))
	_add_wall(Vector3(hl, centre_y, 0.0), Vector3(1.0, boundary_height, hw * 2.0))


func _add_wall(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = center
	body.add_child(collision)
	add_child(body)
