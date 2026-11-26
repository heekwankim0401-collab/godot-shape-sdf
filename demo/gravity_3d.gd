extends Node3D
## Shape SDF demo (3D). Not part of the add-on.
##
## Balls fall towards the closest surface of three "planets": a tilted capsule, a box and
## a torus (which has no physics shape, so it uses ShapeSDF3D.torus_query()). Each ball is
## colored like the planet it is pulled to, and a line joins it to its closest surface
## point. Press R to drop the balls again.
##
## Used to make the README images: with the environment variable SDF_CAPTURE set to a
## .png path the scene saves a screenshot after SDF_CAPTURE_FRAME frames (default 30) and
## quits. Run it with --fixed-fps 60 so the picture is the same every time.

const BALL_COUNT := 40
const STRENGTH := 6.0
const TORUS_MAJOR := 1.4
const TORUS_MINOR := 0.5
const COLORS := [Color(0.95, 0.55, 0.25), Color(0.35, 0.7, 0.95), Color(0.6, 0.85, 0.35)]

var _capsule_planet: StaticBody3D
var _box_planet: StaticBody3D
var _torus_planet: StaticBody3D
var _balls: Array[RigidBody3D] = []
var _ball_materials: Array[StandardMaterial3D] = []
var _lines: ImmediateMesh
var _rng := RandomNumberGenerator.new()
var _capture := ""
var _capture_frame := 30
var _frame := 0


func _ready() -> void:
	_capture = OS.get_environment("SDF_CAPTURE")
	if OS.has_environment("SDF_CAPTURE_FRAME"):
		_capture_frame = OS.get_environment("SDF_CAPTURE_FRAME").to_int()
	_build_world()
	for color in COLORS:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.4
		_ball_materials.append(material)
	_drop_balls()


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.06, 0.07, 0.1)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.5, 0.6)
	environment.ambient_light_energy = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis.from_euler(Vector3(-0.9, 0.6, 0.0)), Vector3.ZERO)
	sun.shadow_enabled = true
	add_child(sun)

	var camera := Camera3D.new()
	camera.fov = 45.0
	camera.position = Vector3(0.0, 5.2, 11.5)
	add_child(camera)
	camera.look_at(Vector3(0.0, -0.2, 0.3))

	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 1.1
	capsule_shape.height = 4.6
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = capsule_shape.radius
	capsule_mesh.height = capsule_shape.height
	_capsule_planet = _planet(capsule_shape, capsule_mesh, COLORS[0],
			Transform3D(Basis(Vector3.BACK, 0.6) * Basis(Vector3.RIGHT, 0.3), Vector3(-4.2, 0.0, 0.0)))

	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(2.6, 1.6, 2.0)
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_shape.size
	_box_planet = _planet(box_shape, box_mesh, COLORS[1],
			Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, -0.25), Vector3(4.0, 0.2, -0.6)))

	# A torus has no physics shape: collide with its mesh, pull with torus_query().
	var torus_mesh := TorusMesh.new()
	torus_mesh.inner_radius = TORUS_MAJOR - TORUS_MINOR
	torus_mesh.outer_radius = TORUS_MAJOR + TORUS_MINOR
	torus_mesh.rings = 48
	torus_mesh.ring_segments = 24
	var torus_shape := ConcavePolygonShape3D.new()
	torus_shape.set_faces(torus_mesh.get_faces())
	_torus_planet = _planet(torus_shape, torus_mesh, COLORS[2],
			Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.2, -0.6, 2.6)))

	var lines_instance := MeshInstance3D.new()
	_lines = ImmediateMesh.new()
	lines_instance.mesh = _lines
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.vertex_color_use_as_albedo = true
	lines_instance.material_override = line_material
	lines_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines_instance)

	var title := Label.new()
	title.text = "Shape SDF: every ball falls towards its closest surface\nShapeSDF3D.query_object() / torus_query()  ->  distance, point, normal"
	title.position = Vector2(28, 22)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("outline_size", 6)
	var layer := CanvasLayer.new()
	layer.add_child(title)
	add_child(layer)


func _planet(shape: Shape3D, mesh: Mesh, color: Color, xform: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.transform = xform
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.35)
	material.roughness = 0.8
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	add_child(body)
	return body


func _drop_balls() -> void:
	for ball in _balls:
		ball.queue_free()
	_balls.clear()
	_rng.seed = 5218
	var ball_shape := SphereShape3D.new()
	ball_shape.radius = 0.16
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = ball_shape.radius
	ball_mesh.height = ball_shape.radius * 2.0
	for i in BALL_COUNT:
		var ball := RigidBody3D.new()
		ball.gravity_scale = 0.0
		ball.linear_damp = 0.6
		var collision := CollisionShape3D.new()
		collision.shape = ball_shape
		ball.add_child(collision)
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = ball_mesh
		ball.add_child(mesh_instance)
		ball.position = Vector3(_rng.randf_range(-7.5, 7.5), _rng.randf_range(-2.5, 4.0), _rng.randf_range(-3.5, 4.5))
		add_child(ball)
		_balls.append(ball)


## The closest surface point over the three planets, with "planet" = 0, 1 or 2.
func _nearest(p: Vector3) -> Dictionary:
	var hits := [
		ShapeSDF3D.query_object(_capsule_planet, p),
		ShapeSDF3D.query_object(_box_planet, p),
		ShapeSDF3D.torus_query(_torus_planet.global_transform, TORUS_MAJOR, TORUS_MINOR, p),
	]
	var best := {}
	for i in hits.size():
		var hit: Dictionary = hits[i]
		if not hit.is_empty() and (best.is_empty() or float(hit["distance"]) < float(best["distance"])):
			best = hit
			best["planet"] = i
	return best


func _physics_process(_delta: float) -> void:
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for ball in _balls:
		var hit := _nearest(ball.global_position)
		if hit.is_empty():
			continue
		var planet: int = hit["planet"]
		var normal: Vector3 = hit["normal"]
		ball.apply_central_force(-normal * STRENGTH * ball.mass)
		(ball.get_child(1) as MeshInstance3D).material_override = _ball_materials[planet]
		_lines.surface_set_color(COLORS[planet].lightened(0.3))
		_lines.surface_add_vertex(ball.global_position)
		_lines.surface_add_vertex(hit["point"])
	_lines.surface_end()

	_frame += 1
	if not _capture.is_empty() and _frame == _capture_frame:
		# Wait for this frame to be drawn before reading the screen.
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png(_capture)
		# Also a lossy .webp (the Asset Store takes 600 KB at most).
		image.save_webp(_capture.get_basename() + ".webp", true, 0.9)
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_R:
		_drop_balls()
