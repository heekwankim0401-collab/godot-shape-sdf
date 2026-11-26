extends Node
## Automated tests for the Shape SDF add-on. Not part of the add-on.
##
## Run headless (test/run_tests.ps1 does this on a copy of the project):
##   godot --headless --path <project> --import
##   godot --headless --fixed-fps 60 --path <project> res://test/tests.tscn
## Prints the results, writes them to the file named by the SDF_OUT environment variable
## (if set) and quits with exit code 0 when every check passed, 1 otherwise.
##
## Checks:
## - analytic: hand-computed distance, closest point and normal for each shape, at the
##   identity transform and again moved, rotated and uniformly scaled.
## - properties: random points; |p - point| == |distance|, distance(point) == 0, unit
##   normal along p - point, normal == finite-difference gradient outside the shape,
##   distance() == query().distance.
## - non-uniform scale: the documented weaker contract (sign right, point on the surface).
## - engine: Godot's own physics (intersect_point / intersect_shape) agrees with the sign
##   just inside and outside the surface and with the distance of outside points.
## - degenerate points, unsupported shapes, node and object helpers.
## - gravity: the README example settles a ball on a capsule planet.
## - speed: microseconds per call (printed, not checked).

const TOL := 1e-4
const MAX_FAIL_LINES := 12
const WATCHDOG_SECONDS := 600.0

var _rng := RandomNumberGenerator.new()
var _lines := PackedStringArray()
var _checks := 0
var _failures := 0
var _section := ""
var _section_checks := 0
var _section_failures := 0
var _done := false


func _ready() -> void:
	_rng.seed = 5218
	# If a script error stops the tests, still quit (frames keep running headless).
	get_tree().create_timer(WATCHDOG_SECONDS).timeout.connect(_on_watchdog)
	_run.call_deferred()


func _run() -> void:
	_log("Godot %s, 3D physics engine setting: %s" % [
			Engine.get_version_info()["string"],
			ProjectSettings.get_setting("physics/3d/physics_engine")])
	_analytic_3d()
	_analytic_2d()
	_properties_3d()
	_properties_2d()
	_nonuniform_3d()
	_nonuniform_2d()
	_degenerate_and_unsupported()
	await _objects_3d()
	await _objects_2d()
	await _engine_3d()
	await _engine_2d()
	await _gravity_example()
	_benchmark()
	_finish()


# --- Analytic values -----------------------------------------------------------------

func _analytic_3d() -> void:
	_begin("analytic 3D")
	var sphere := _sphere(1.5)
	_expect_shape_3d("sphere", sphere, Vector3(3, 0, 4), 3.5, Vector3(0.9, 0, 1.2), Vector3(0.6, 0, 0.8))
	_expect_shape_3d("sphere", sphere, Vector3(0.3, -0.4, 0), -1.0, Vector3(0.9, -1.2, 0), Vector3(0.6, -0.8, 0))
	_expect_shape_3d("sphere", sphere, Vector3(0, 1.5, 0), 0.0, Vector3(0, 1.5, 0), Vector3.UP)
	_expect_shape_3d("sphere", sphere, Vector3.ZERO, -1.5, Vector3(0, 1.5, 0), Vector3.UP, true)

	var box := _box(Vector3(2, 4, 6))
	_expect_shape_3d("box", box, Vector3(3, 0, 0), 2.0, Vector3(1, 0, 0), Vector3.RIGHT)
	_expect_shape_3d("box", box, Vector3(0, 5, 0), 3.0, Vector3(0, 2, 0), Vector3.UP)
	_expect_shape_3d("box", box, Vector3(0, 0, -4), 1.0, Vector3(0, 0, -3), Vector3(0, 0, -1))
	_expect_shape_3d("box", box, Vector3(2, 3, 4), sqrt(3.0), Vector3(1, 2, 3), Vector3.ONE.normalized())
	_expect_shape_3d("box", box, Vector3(-2, 3, 0), sqrt(2.0), Vector3(-1, 2, 0), Vector3(-1, 1, 0).normalized())
	_expect_shape_3d("box", box, Vector3(0.5, 0, 0), -0.5, Vector3(1, 0, 0), Vector3.RIGHT)
	_expect_shape_3d("box", box, Vector3(0, 1.8, 0), -0.2, Vector3(0, 2, 0), Vector3.UP)
	_expect_shape_3d("box", box, Vector3(0.9, -1.95, 2.5), -0.05, Vector3(0.9, -2, 2.5), Vector3.DOWN)
	_expect_shape_3d("box", box, Vector3.ZERO, -1.0, Vector3(1, 0, 0), Vector3.RIGHT)
	_expect_shape_3d("box", box, Vector3(1, 0.5, 0), 0.0, Vector3(1, 0.5, 0), Vector3.RIGHT)

	# Full height 3 (caps included), so the axis segment is y in [-1, 1].
	var capsule := _capsule_3d(0.5, 3.0)
	_expect_shape_3d("capsule", capsule, Vector3(2, 0, 0), 1.5, Vector3(0.5, 0, 0), Vector3.RIGHT)
	_expect_shape_3d("capsule", capsule, Vector3(0, 2.5, 0), 1.0, Vector3(0, 1.5, 0), Vector3.UP)
	_expect_shape_3d("capsule", capsule, Vector3(0, -3, 0), 1.5, Vector3(0, -1.5, 0), Vector3.DOWN)
	_expect_shape_3d("capsule", capsule, Vector3(0, 0, 0.2), -0.3, Vector3(0, 0, 0.5), Vector3(0, 0, 1))
	_expect_shape_3d("capsule", capsule, Vector3(0.3, 1.4, 0), 0.0, Vector3(0.3, 1.4, 0), Vector3(0.6, 0.8, 0))
	var cap_n := Vector3(1, 1, 0).normalized()
	_expect_shape_3d("capsule", capsule, Vector3(3, 4, 0), 3.0 * sqrt(2.0) - 0.5, Vector3(0, 1, 0) + cap_n * 0.5, cap_n)
	_expect_shape_3d("capsule", capsule, Vector3(0, 0.3, 0), -0.5, Vector3(0.5, 0.3, 0), Vector3.RIGHT, true)

	var cylinder := _cylinder(1.0, 4.0)
	_expect_shape_3d("cylinder", cylinder, Vector3(3, 0, 0), 2.0, Vector3(1, 0, 0), Vector3.RIGHT)
	_expect_shape_3d("cylinder", cylinder, Vector3(0, 5, 0), 3.0, Vector3(0, 2, 0), Vector3.UP)
	_expect_shape_3d("cylinder", cylinder, Vector3(0.5, -3, 0), 1.0, Vector3(0.5, -2, 0), Vector3.DOWN)
	_expect_shape_3d("cylinder", cylinder, Vector3(4, 6, 0), 5.0, Vector3(1, 2, 0), Vector3(0.6, 0.8, 0))
	_expect_shape_3d("cylinder", cylinder, Vector3(0, 0, 0.25), -0.75, Vector3(0, 0, 1), Vector3(0, 0, 1))
	_expect_shape_3d("cylinder", cylinder, Vector3(0.2, 1.9, 0), -0.1, Vector3(0.2, 2, 0), Vector3.UP)
	_expect_shape_3d("cylinder", cylinder, Vector3(0, 0.5, 0), -1.0, Vector3(1, 0.5, 0), Vector3.RIGHT, true)
	_expect_shape_3d("cylinder", cylinder, Vector3(0, 1.5, 0), -0.5, Vector3(0, 2, 0), Vector3.UP)

	var floor_plane := _world_boundary_3d(Plane(Vector3.UP, 1.0))
	_expect_shape_3d("plane", floor_plane, Vector3(5, 3, -2), 2.0, Vector3(5, 1, -2), Vector3.UP)
	_expect_shape_3d("plane", floor_plane, Vector3(0, -1, 0), -2.0, Vector3(0, 1, 0), Vector3.UP)
	# Same plane with a normal that is not unit length.
	var long_plane := _world_boundary_3d(Plane(Vector3(0, 2, 0), 2.0))
	_expect_shape_3d("plane (non-unit normal)", long_plane, Vector3(5, 3, -2), 2.0, Vector3(5, 1, -2), Vector3.UP)

	var torus_n := Vector3(-2, 3, 0).normalized()
	_expect_torus("torus", 2.0, 0.5, Vector3(4, 0, 0), 1.5, Vector3(2.5, 0, 0), Vector3.RIGHT)
	_expect_torus("torus", 2.0, 0.5, Vector3(0, 0, -3), 0.5, Vector3(0, 0, -2.5), Vector3(0, 0, -1))
	_expect_torus("torus", 2.0, 0.5, Vector3(2, 0.2, 0), -0.3, Vector3(2, 0.5, 0), Vector3.UP)
	_expect_torus("torus", 2.0, 0.5, Vector3.ZERO, 1.5, Vector3(1.5, 0, 0), Vector3.LEFT, true)
	_expect_torus("torus", 2.0, 0.5, Vector3(2, 0, 0), -0.5, Vector3(2, 0.5, 0), Vector3.UP, true)
	_expect_torus("torus", 2.0, 0.5, Vector3(0, 3, 0), sqrt(13.0) - 0.5, Vector3(2, 0, 0) + torus_n * 0.5, torus_n, true)
	_end()


func _analytic_2d() -> void:
	_begin("analytic 2D")
	var circle := _circle(2.0)
	_expect_shape_2d("circle", circle, Vector2(3, 4), 3.0, Vector2(1.2, 1.6), Vector2(0.6, 0.8))
	_expect_shape_2d("circle", circle, Vector2(0, 1), -1.0, Vector2(0, 2), Vector2(0, 1))
	_expect_shape_2d("circle", circle, Vector2.ZERO, -2.0, Vector2(0, -2), Vector2.UP, true)

	var rect := _rectangle(Vector2(2, 6))
	_expect_shape_2d("rectangle", rect, Vector2(4, 0), 3.0, Vector2(1, 0), Vector2.RIGHT)
	_expect_shape_2d("rectangle", rect, Vector2(0, -5), 2.0, Vector2(0, -3), Vector2.UP)
	_expect_shape_2d("rectangle", rect, Vector2(4, 7), 5.0, Vector2(1, 3), Vector2(0.6, 0.8))
	_expect_shape_2d("rectangle", rect, Vector2(0.5, 0), -0.5, Vector2(1, 0), Vector2.RIGHT)
	_expect_shape_2d("rectangle", rect, Vector2(0, 2.9), -0.1, Vector2(0, 3), Vector2.DOWN)
	_expect_shape_2d("rectangle", rect, Vector2.ZERO, -1.0, Vector2(1, 0), Vector2.RIGHT)

	# Full height 6 (caps included), so the axis segment is y in [-2, 2].
	var capsule := _capsule_2d(1.0, 6.0)
	_expect_shape_2d("capsule", capsule, Vector2(4, 0), 3.0, Vector2(1, 0), Vector2.RIGHT)
	_expect_shape_2d("capsule", capsule, Vector2(0, -6), 3.0, Vector2(0, -3), Vector2.UP)
	_expect_shape_2d("capsule", capsule, Vector2(0.6, 2.8), 0.0, Vector2(0.6, 2.8), Vector2(0.6, 0.8))
	_expect_shape_2d("capsule", capsule, Vector2(0, 1), -1.0, Vector2(1, 1), Vector2.RIGHT, true)
	_expect_shape_2d("capsule", capsule, Vector2(-0.5, 0), -0.5, Vector2(-1, 0), Vector2.LEFT)

	var segment := _segment(Vector2(-2, 0), Vector2(2, 0))
	_expect_shape_2d("segment", segment, Vector2(0, 3), 3.0, Vector2.ZERO, Vector2.DOWN)
	_expect_shape_2d("segment", segment, Vector2(5, 4), 5.0, Vector2(2, 0), Vector2(0.6, 0.8))
	# On the segment: the normal is (b - a).orthogonal(), here (0, -1).
	_expect_shape_2d("segment", segment, Vector2(1, 0), 0.0, Vector2(1, 0), Vector2.UP, true)

	var ground := _world_boundary_2d(Vector2(0, -1), 0.0)
	_expect_shape_2d("world boundary", ground, Vector2(3, -5), 5.0, Vector2(3, 0), Vector2.UP)
	_expect_shape_2d("world boundary", ground, Vector2(0, 2), -2.0, Vector2.ZERO, Vector2.UP)
	# Normal not unit length: -2y == 2 is the line y == -1.
	var long_ground := _world_boundary_2d(Vector2(0, -2), 2.0)
	_expect_shape_2d("world boundary (non-unit)", long_ground, Vector2(0, -5), 4.0, Vector2(0, -1), Vector2.UP)

	var square_points := PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 2), Vector2(0, 2)])
	var reversed_points := square_points.duplicate()
	reversed_points.reverse()
	for points in [square_points, reversed_points]:
		var poly := _convex_2d(points)
		_expect_shape_2d("polygon", poly, Vector2(5, 1), 1.0, Vector2(4, 1), Vector2.RIGHT)
		_expect_shape_2d("polygon", poly, Vector2(6, 4), sqrt(8.0), Vector2(4, 2), Vector2.ONE.normalized())
		_expect_shape_2d("polygon", poly, Vector2(1, 0.5), -0.5, Vector2(1, 0), Vector2.UP)
		_expect_shape_2d("polygon", poly, Vector2(2, -3), 3.0, Vector2(2, 0), Vector2.UP)
	var triangle := _convex_2d(PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(0, 3)]))
	_expect_shape_2d("triangle", triangle, Vector2(4, 3), 2.4, Vector2(2.56, 1.08), Vector2(0.6, 0.8))
	_expect_shape_2d("triangle", triangle, Vector2(0.5, 1), -0.5, Vector2(0, 1), Vector2.LEFT)
	_expect_shape_2d("triangle", triangle, Vector2(-1, -1), sqrt(2.0), Vector2.ZERO, Vector2(-1, -1).normalized())
	_end()


## Checks one hand-computed case, at the identity transform and under a random
## translation + rotation + uniform scale (where distance scales and normal rotates).
## At a degenerate point (several closest points, like a sphere's center) rounding in the
## transform picks another, equally valid closest point, so only the distance is compared
## there.
func _expect_3d(what: String, q: Callable, dist: Callable, p: Vector3, d: float, c: Vector3, n: Vector3, degenerate: bool) -> void:
	for k in 2:
		var xf := Transform3D.IDENTITY if k == 0 else _random_xform_3d(true)
		var s := absf(xf.basis.get_scale().x)
		var want_d := d * s
		var want_c := xf * c
		var want_n := xf.basis.orthonormalized() * n
		var hit: Dictionary = q.call(xf, xf * p)
		var ok := not hit.is_empty()
		if ok:
			ok = _near(hit["distance"], want_d, s) and ((degenerate and k == 1) or (
					_near_v3(hit["point"], want_c, s) and _near_v3(hit["normal"], want_n, 1.0)))
		_check(ok, "%s p=%s %s: got %s, want distance=%s point=%s normal=%s" % [
				what, p, "identity" if k == 0 else "transformed", hit, want_d, want_c, want_n])
		var got_d: float = dist.call(xf, xf * p)
		_check(_near(got_d, want_d, s), "%s p=%s: distance() = %s, want %s" % [what, p, got_d, want_d])


func _expect_shape_3d(what: String, shape: Shape3D, p: Vector3, d: float, c: Vector3, n: Vector3, degenerate := false) -> void:
	_expect_3d(what, _shape_query_3d(shape), _shape_distance_3d(shape), p, d, c, n, degenerate)


func _expect_torus(what: String, major: float, minor: float, p: Vector3, d: float, c: Vector3, n: Vector3, degenerate := false) -> void:
	_expect_3d(what, _torus_query(major, minor), _torus_distance(major, minor), p, d, c, n, degenerate)


func _expect_shape_2d(what: String, shape: Shape2D, p: Vector2, d: float, c: Vector2, n: Vector2, degenerate := false) -> void:
	for k in 2:
		var xf := Transform2D.IDENTITY if k == 0 else _random_xform_2d(true)
		var s := absf(xf.get_scale().x)
		var want_d := d * s
		var want_c := xf * c
		var want_n := xf.basis_xform(n).normalized()
		var hit := ShapeSDF2D.query(shape, xf, xf * p)
		var ok := not hit.is_empty()
		if ok:
			ok = _near(hit["distance"], want_d, s) and ((degenerate and k == 1) or (
					_near_v2(hit["point"], want_c, s) and _near_v2(hit["normal"], want_n, 1.0)))
		_check(ok, "%s p=%s %s: got %s, want distance=%s point=%s normal=%s" % [
				what, p, "identity" if k == 0 else "transformed", hit, want_d, want_c, want_n])
		var got_d := ShapeSDF2D.distance(shape, xf, xf * p)
		_check(_near(got_d, want_d, s), "%s p=%s: distance() = %s, want %s" % [what, p, got_d, want_d])


# --- Properties on random points -------------------------------------------------------

func _specs_3d() -> Array:
	return [
		["sphere r=1.5", _sphere(1.5), Vector3(4, 4, 4)],
		["sphere r=0.2", _sphere(0.2), Vector3(1, 1, 1)],
		["box 2x4x6", _box(Vector3(2, 4, 6)), Vector3(3, 5, 6)],
		["box 0.5x3x0.1", _box(Vector3(0.5, 3, 0.1)), Vector3(1.5, 3, 1)],
		["capsule r=0.5 h=3", _capsule_3d(0.5, 3.0), Vector3(2, 3, 2)],
		["capsule r=1 h=2", _capsule_3d(1.0, 2.0), Vector3(2.5, 2.5, 2.5)],
		["cylinder r=1 h=4", _cylinder(1.0, 4.0), Vector3(3, 4, 3)],
		["cylinder r=3 h=0.5", _cylinder(3.0, 0.5), Vector3(5, 2, 5)],
		["world boundary", _world_boundary_3d(Plane(Vector3(1, 2, -0.5).normalized(), 0.7)), Vector3(4, 4, 4)],
	]


func _specs_2d() -> Array:
	return [
		["circle r=2", _circle(2.0), Vector2(4, 4)],
		["circle r=0.3", _circle(0.3), Vector2(1, 1)],
		["rectangle 2x6", _rectangle(Vector2(2, 6)), Vector2(3, 5)],
		["rectangle 5x0.4", _rectangle(Vector2(5, 0.4)), Vector2(5, 1.5)],
		["capsule r=1 h=6", _capsule_2d(1.0, 6.0), Vector2(3, 5)],
		["capsule r=1 h=2", _capsule_2d(1.0, 2.0), Vector2(2.5, 2.5)],
		["pentagon (one winding)", _convex_2d(_regular_polygon(5, 2.0, false)), Vector2(4, 4)],
		["hexagon (other winding)", _convex_2d(_regular_polygon(6, 1.5, true)), Vector2(3, 3)],
		["triangle", _convex_2d(PackedVector2Array([Vector2(-1, -1), Vector2(3, 0), Vector2(0, 2)])), Vector2(4, 3)],
		["segment", _segment(Vector2(-2, 0.5), Vector2(2, -1)), Vector2(4, 3)],
		["world boundary", _world_boundary_2d(Vector2(0.3, -1), 0.5), Vector2(4, 4)],
	]


func _properties_3d() -> void:
	_begin("properties 3D (random points, random rigid + uniform or mirrored scale)")
	for spec in _specs_3d():
		_properties_3d_run(spec[0], _shape_query_3d(spec[1]), _shape_distance_3d(spec[1]), spec[2], false)
	_properties_3d_run("torus R=2 r=0.5", _torus_query(2.0, 0.5), _torus_distance(2.0, 0.5), Vector3(3.5, 1.5, 3.5), true)
	_properties_3d_run("torus R=1 r=0.9", _torus_query(1.0, 0.9), _torus_distance(1.0, 0.9), Vector3(2.5, 1.5, 2.5), true)
	_end()


func _properties_3d_run(what: String, q: Callable, dist: Callable, extent: Vector3, is_torus: bool) -> void:
	for i in 300:
		var xf := _random_xform_3d(true)
		var s := absf(xf.basis.get_scale().x)
		var local := _random_vec3(extent)
		var p := xf * local
		var hit: Dictionary = q.call(xf, p)
		if hit.is_empty():
			_check(false, "%s: empty result at %s" % [what, p])
			continue
		var d: float = hit["distance"]
		var c: Vector3 = hit["point"]
		var n: Vector3 = hit["normal"]
		var tol := TOL * s
		_check(absf(p.distance_to(c) - absf(d)) <= tol * maxf(1.0, absf(d)),
				"%s: |p - point| = %s but distance = %s (p=%s)" % [what, p.distance_to(c), d, p])
		var on_surface: float = dist.call(xf, c)
		_check(absf(on_surface) <= tol, "%s: distance(point) = %s, want 0 (p=%s)" % [what, on_surface, p])
		_check(absf(n.length() - 1.0) <= 1e-5, "%s: |normal| = %s" % [what, n.length()])
		var fast: float = dist.call(xf, p)
		_check(fast == d, "%s: distance() = %s but query() = %s" % [what, fast, d])
		if absf(d) > 1e-3 * s:
			var along := ((p - c) / d).normalized()
			_check(along.dot(n) > 0.9999, "%s: normal %s not along (p - point) / distance %s" % [what, n, along])
		# The SDF of these shapes is smooth outside them, except the torus on its axis.
		var near_axis := is_torus and Vector2(local.x, local.z).length() < 0.05
		if d > 0.01 * s and not near_axis:
			var g := _gradient_3d(dist, xf, p, 1e-3 * s)
			_check(g.dot(n) > 0.999, "%s: normal %s != gradient %s (p=%s)" % [what, n, g, p])


func _properties_2d() -> void:
	_begin("properties 2D (random points, random rigid + uniform or mirrored scale)")
	for spec in _specs_2d():
		var shape: Shape2D = spec[1]
		var extent: Vector2 = spec[2]
		var what: String = spec[0]
		for i in 300:
			var xf := _random_xform_2d(true)
			var s := absf(xf.get_scale().x)
			var p := xf * _random_vec2(extent)
			var hit := ShapeSDF2D.query(shape, xf, p)
			if hit.is_empty():
				_check(false, "%s: empty result at %s" % [what, p])
				continue
			var d: float = hit["distance"]
			var c: Vector2 = hit["point"]
			var n: Vector2 = hit["normal"]
			var tol := TOL * s
			_check(absf(p.distance_to(c) - absf(d)) <= tol * maxf(1.0, absf(d)),
					"%s: |p - point| = %s but distance = %s (p=%s)" % [what, p.distance_to(c), d, p])
			var on_surface := ShapeSDF2D.distance(shape, xf, c)
			_check(absf(on_surface) <= tol, "%s: distance(point) = %s, want 0 (p=%s)" % [what, on_surface, p])
			_check(absf(n.length() - 1.0) <= 1e-5, "%s: |normal| = %s" % [what, n.length()])
			_check(ShapeSDF2D.distance(shape, xf, p) == d, "%s: distance() != query().distance" % what)
			if absf(d) > 1e-3 * s:
				var along := ((p - c) / d).normalized()
				_check(along.dot(n) > 0.9999, "%s: normal %s not along (p - point) / distance %s" % [what, n, along])
			if d > 0.01 * s:
				var g := _gradient_2d(shape, xf, p, 1e-3 * s)
				_check(g.dot(n) > 0.999, "%s: normal %s != gradient %s (p=%s)" % [what, n, g, p])
	_end()


# --- Non-uniform scale: the weaker, documented contract --------------------------------

func _nonuniform_3d() -> void:
	_begin("non-uniform scale 3D (sign right, point on surface)")
	for spec in _specs_3d():
		var shape: Shape3D = spec[1]
		var extent: Vector3 = spec[2]
		for i in 100:
			var stretch := Vector3(_rng.randf_range(0.3, 3.0), _rng.randf_range(0.3, 3.0), _rng.randf_range(0.3, 3.0))
			var xf := Transform3D(_random_basis_3d() * Basis.from_scale(stretch), _random_vec3(Vector3(5, 5, 5)))
			var local := _random_vec3(extent)
			var p := xf * local
			var local_d := ShapeSDF3D.distance(shape, Transform3D.IDENTITY, local)
			var hit := ShapeSDF3D.query(shape, xf, p)
			var d: float = hit["distance"]
			if absf(local_d) > 1e-4:
				_check(signf(d) == signf(local_d), "%s: sign %s, local sign %s" % [spec[0], d, local_d])
			var back := ShapeSDF3D.distance(shape, Transform3D.IDENTITY, xf.affine_inverse() * (hit["point"] as Vector3))
			_check(absf(back) <= TOL * 10.0, "%s: point not on the surface (%s)" % [spec[0], back])
			var n: Vector3 = hit["normal"]
			_check(absf(n.length() - 1.0) <= 1e-5, "%s: |normal| = %s" % [spec[0], n.length()])
			if absf(d) > 1e-3:
				_check(signf(n.dot(p - (hit["point"] as Vector3))) == signf(d), "%s: normal faces the wrong way" % spec[0])
	_end()


func _nonuniform_2d() -> void:
	_begin("non-uniform scale and skew 2D (sign right, point on outline)")
	for spec in _specs_2d():
		var shape: Shape2D = spec[1]
		var extent: Vector2 = spec[2]
		for i in 100:
			var stretch := Vector2(_rng.randf_range(0.3, 3.0), _rng.randf_range(0.3, 3.0))
			var xf := Transform2D(_rng.randf_range(-PI, PI), stretch, _rng.randf_range(-0.5, 0.5), _random_vec2(Vector2(5, 5)))
			var local := _random_vec2(extent)
			var p := xf * local
			var local_d := ShapeSDF2D.distance(shape, Transform2D.IDENTITY, local)
			var hit := ShapeSDF2D.query(shape, xf, p)
			var d: float = hit["distance"]
			if absf(local_d) > 1e-4:
				_check(signf(d) == signf(local_d), "%s: sign %s, local sign %s" % [spec[0], d, local_d])
			var back := ShapeSDF2D.distance(shape, Transform2D.IDENTITY, xf.affine_inverse() * (hit["point"] as Vector2))
			_check(absf(back) <= TOL * 10.0, "%s: point not on the outline (%s)" % [spec[0], back])
			var n: Vector2 = hit["normal"]
			_check(absf(n.length() - 1.0) <= 1e-5, "%s: |normal| = %s" % [spec[0], n.length()])
			if absf(d) > 1e-3:
				_check(signf(n.dot(p - (hit["point"] as Vector2))) == signf(d), "%s: normal faces the wrong way" % spec[0])
	_end()


# --- Degenerate points and unsupported shapes ------------------------------------------

func _degenerate_and_unsupported() -> void:
	_begin("degenerate points, unsupported shapes, bad input")
	# Points where every direction is equally close get the documented fallback normal.
	var tall_cylinder := _cylinder(1.0, 4.0)
	_check(ShapeSDF3D.query(_sphere(1.0), Transform3D.IDENTITY, Vector3.ZERO)["normal"] == Vector3.UP, "sphere center -> +Y")
	_check(ShapeSDF3D.query(_capsule_3d(0.5, 3.0), Transform3D.IDENTITY, Vector3(0, -0.2, 0))["normal"] == Vector3.RIGHT, "capsule axis -> +X")
	_check(ShapeSDF3D.query(tall_cylinder, Transform3D.IDENTITY, Vector3(0, 0.5, 0))["normal"] == Vector3.RIGHT, "cylinder axis -> +X")
	_check(ShapeSDF3D.query(_box(Vector3(2, 2, 2)), Transform3D.IDENTITY, Vector3.ZERO)["normal"] == Vector3.RIGHT, "cube center -> +X (ties: X first)")
	_check(ShapeSDF3D.torus_query(Transform3D.IDENTITY, 2.0, 0.5, Vector3(0, 1, 0))["point"].x > 0.0, "torus axis -> ring point on +X")
	_check(ShapeSDF3D.torus_query(Transform3D.IDENTITY, 2.0, 0.5, Vector3(2, 0, 0))["normal"] == Vector3.UP, "torus ring -> +Y")
	_check(ShapeSDF2D.query(_circle(1.0), Transform2D.IDENTITY, Vector2.ZERO)["normal"] == Vector2.UP, "circle center -> Vector2.UP")
	_check(ShapeSDF2D.query(_capsule_2d(1.0, 4.0), Transform2D.IDENTITY, Vector2(0, 0.5))["normal"] == Vector2.RIGHT, "2D capsule axis -> +X")
	_check(ShapeSDF2D.query(_rectangle(Vector2(2, 2)), Transform2D.IDENTITY, Vector2.ZERO)["normal"] == Vector2.RIGHT, "square center -> +X")

	# Supported list.
	for shape in [_sphere(1.0), _box(Vector3.ONE), _capsule_3d(0.5, 2.0), _cylinder(0.5, 2.0), WorldBoundaryShape3D.new()]:
		_check(ShapeSDF3D.is_supported(shape), "%s should be supported" % shape.get_class())
	for shape in [_circle(1.0), _rectangle(Vector2.ONE), _capsule_2d(0.5, 2.0), _segment(Vector2.ZERO, Vector2.ONE),
			WorldBoundaryShape2D.new(), _convex_2d(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))]:
		_check(ShapeSDF2D.is_supported(shape), "%s should be supported" % shape.get_class())

	# Unsupported shapes: NAN, {} and false, without crashing.
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)]))
	var convex := ConvexPolygonShape3D.new()
	convex.points = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)])
	var no_plane := WorldBoundaryShape3D.new()
	no_plane.plane = Plane(Vector3.ZERO, 0.0)
	for shape in [SeparationRayShape3D.new(), concave, convex, HeightMapShape3D.new(), no_plane, null]:
		var label := "null" if shape == null else str(shape.get_class())
		_check(is_nan(ShapeSDF3D.distance(shape, Transform3D.IDENTITY, Vector3.ONE)), "%s: distance should be NAN" % label)
		_check(ShapeSDF3D.query(shape, Transform3D.IDENTITY, Vector3.ONE).is_empty(), "%s: query should be {}" % label)
		_check(not ShapeSDF3D.is_supported(shape), "%s: should not be supported" % label)
	var concave_2d := ConcavePolygonShape2D.new()
	concave_2d.segments = PackedVector2Array([Vector2(0, 0), Vector2(1, 0)])
	var flat := _convex_2d(PackedVector2Array([Vector2(0, 0), Vector2(1, 1), Vector2(2, 2)]))
	# (WorldBoundaryShape2D refuses a zero normal itself, so there is no such case here.)
	for shape in [SeparationRayShape2D.new(), concave_2d, ConvexPolygonShape2D.new(), flat, null]:
		var label := "null" if shape == null else str(shape.get_class())
		_check(is_nan(ShapeSDF2D.distance(shape, Transform2D.IDENTITY, Vector2.ONE)), "%s: distance should be NAN" % label)
		_check(ShapeSDF2D.query(shape, Transform2D.IDENTITY, Vector2.ONE).is_empty(), "%s: query should be {}" % label)
		_check(not ShapeSDF2D.is_supported(shape), "%s: should not be supported" % label)

	# Transforms that cannot be inverted, and bad torus radii.
	var flat_3d := Transform3D(Basis.from_scale(Vector3(1, 0, 1)), Vector3.ZERO)
	_check(is_nan(ShapeSDF3D.distance(_sphere(1.0), flat_3d, Vector3.ONE)), "zero scale 3D: NAN")
	_check(ShapeSDF3D.query(_sphere(1.0), flat_3d, Vector3.ONE).is_empty(), "zero scale 3D: {}")
	_check(is_nan(ShapeSDF3D.torus_distance(flat_3d, 2.0, 0.5, Vector3.ONE)), "zero scale torus: NAN")
	_check(is_nan(ShapeSDF3D.torus_distance(Transform3D.IDENTITY, 2.0, -0.5, Vector3.ONE)), "negative torus radius: NAN")
	_check(ShapeSDF3D.torus_query(Transform3D.IDENTITY, -2.0, 0.5, Vector3.ONE).is_empty(), "negative torus radius: {}")
	var flat_2d := Transform2D(Vector2(1, 0), Vector2(2, 0), Vector2.ZERO)
	_check(is_nan(ShapeSDF2D.distance(_circle(1.0), flat_2d, Vector2.ONE)), "zero area 2D: NAN")
	_check(ShapeSDF2D.query(_circle(1.0), flat_2d, Vector2.ONE).is_empty(), "zero area 2D: {}")

	# Helpers given null or nodes outside the tree.
	_check(ShapeSDF3D.query_node(null, Vector3.ONE).is_empty(), "query_node(null) -> {}")
	_check(ShapeSDF3D.query_object(null, Vector3.ONE).is_empty(), "query_object(null) -> {}")
	_check(ShapeSDF2D.query_node(null, Vector2.ONE).is_empty(), "2D query_node(null) -> {}")
	_check(ShapeSDF2D.query_object(null, Vector2.ONE).is_empty(), "2D query_object(null) -> {}")
	var loose := CollisionShape3D.new()
	loose.shape = _sphere(1.0)
	_check(ShapeSDF3D.query_node(loose, Vector3.ONE).is_empty(), "query_node outside the tree -> {}")
	loose.free()
	var loose_2d := CollisionShape2D.new()
	loose_2d.shape = _circle(1.0)
	_check(ShapeSDF2D.query_node(loose_2d, Vector2.ONE).is_empty(), "2D query_node outside the tree -> {}")
	loose_2d.free()
	_end()


# --- query_node and query_object ---------------------------------------------------------

func _objects_3d() -> void:
	_begin("query_node / query_object 3D")
	var body := StaticBody3D.new()
	body.collision_layer = 0
	body.transform = _random_xform_3d(false)
	var a := _collision_shape_3d(_box(Vector3(1, 2, 3)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(3, 0, 0)))
	var b := _collision_shape_3d(_sphere(0.75), Transform3D(Basis(), Vector3(-2, 0, 1)))
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)]))
	var c := _collision_shape_3d(concave, Transform3D(Basis(), Vector3(0, 0, -3)))
	# Disabled and in the middle: closest for most points, so it must be skipped.
	var e := _collision_shape_3d(_capsule_3d(0.5, 3.0), Transform3D.IDENTITY)
	e.disabled = true
	for node in [a, b, c, e]:
		body.add_child(node)
	add_child(body)
	await get_tree().physics_frame

	for i in 200:
		var p := body.transform * _random_vec3(Vector3(6, 4, 5))
		var hit_a := ShapeSDF3D.query_node(a, p)
		var hit_b := ShapeSDF3D.query_node(b, p)
		_check(hit_a == ShapeSDF3D.query(a.shape, a.global_transform, p), "query_node == query(shape, global_transform)")
		var want := hit_a if float(hit_a["distance"]) <= float(hit_b["distance"]) else hit_b
		var want_node := a if want == hit_a else b
		var got := ShapeSDF3D.query_object(body, p)
		_check(not got.is_empty() and got["distance"] == want["distance"] and got["point"] == want["point"]
				and got["normal"] == want["normal"], "query_object nearest: got %s, want %s" % [got, want])
		_check(got.get("shape_owner") == want_node, "query_object shape_owner")
		var index: int = got.get("shape", -1)
		_check(index >= 0 and body.shape_owner_get_owner(body.shape_find_owner(index)) == want_node, "query_object shape index")

	var only_unsupported := StaticBody3D.new()
	only_unsupported.add_child(_collision_shape_3d(concave, Transform3D.IDENTITY))
	add_child(only_unsupported)
	_check(ShapeSDF3D.query_object(only_unsupported, Vector3.ONE).is_empty(), "object with only unsupported shapes -> {}")
	body.queue_free()
	only_unsupported.queue_free()
	_end()


func _objects_2d() -> void:
	_begin("query_node / query_object 2D, CollisionPolygon2D")
	var body := StaticBody2D.new()
	body.collision_layer = 0
	body.transform = _random_xform_2d(false)
	var a := _collision_shape_2d(_rectangle(Vector2(1, 2)), Transform2D(0.4, Vector2(3, 0)))
	var b := _collision_shape_2d(_circle(0.75), Transform2D(0.0, Vector2(-2, 1)))
	var concave := ConcavePolygonShape2D.new()
	concave.segments = PackedVector2Array([Vector2(0, -3), Vector2(1, -3)])
	var c := _collision_shape_2d(concave, Transform2D.IDENTITY)
	var e := _collision_shape_2d(_capsule_2d(0.5, 3.0), Transform2D.IDENTITY)
	e.disabled = true
	for node in [a, b, c, e]:
		body.add_child(node)
	add_child(body)
	await get_tree().physics_frame

	for i in 200:
		var p := body.transform * _random_vec2(Vector2(6, 4))
		var hit_a := ShapeSDF2D.query_node(a, p)
		var hit_b := ShapeSDF2D.query_node(b, p)
		_check(hit_a == ShapeSDF2D.query(a.shape, a.global_transform, p), "query_node == query(shape, global_transform)")
		var want := hit_a if float(hit_a["distance"]) <= float(hit_b["distance"]) else hit_b
		var want_node := a if want == hit_a else b
		var got := ShapeSDF2D.query_object(body, p)
		_check(not got.is_empty() and got["distance"] == want["distance"] and got["point"] == want["point"],
				"query_object nearest: got %s, want %s" % [got, want])
		_check(got.get("shape_owner") == want_node, "query_object shape_owner")
		var index: int = got.get("shape", -1)
		_check(index >= 0 and body.shape_owner_get_owner(body.shape_find_owner(index)) == want_node, "query_object shape index")

	# A non-convex CollisionPolygon2D (BUILD_SOLIDS) is split into convex pieces. Outside it,
	# query_object must give the exact distance to the whole L shape; inside, a negative
	# distance no deeper than the true depth.
	var l_body := StaticBody2D.new()
	l_body.collision_layer = 0
	l_body.transform = Transform2D(0.7, Vector2(10, -4))
	var l_points := PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 1), Vector2(1, 1), Vector2(1, 4), Vector2(0, 4)])
	var polygon := CollisionPolygon2D.new()
	polygon.polygon = l_points
	l_body.add_child(polygon)
	add_child(l_body)
	await get_tree().physics_frame
	_check(l_body.get_shape_owners().size() == 1 and l_body.shape_owner_get_shape_count(l_body.get_shape_owners()[0]) >= 2,
			"CollisionPolygon2D was split into convex pieces")
	for i in 300:
		var local := _random_vec2(Vector2(3, 3)) + Vector2(2, 2)
		var want := INF
		for k in l_points.size():
			var on_edge := Geometry2D.get_closest_point_to_segment(local, l_points[k], l_points[(k + 1) % l_points.size()])
			want = minf(want, local.distance_to(on_edge))
		var got := ShapeSDF2D.query_object(l_body, l_body.transform * local)
		var d: float = got["distance"]
		if Geometry2D.is_point_in_polygon(local, l_points):
			_check(d <= 1e-4 and -d <= want + 1e-4, "L shape inside %s: got %s, true depth %s" % [local, d, want])
		else:
			_check(absf(d - want) <= 1e-4 * maxf(1.0, want), "L shape outside %s: got %s, want %s" % [local, d, want])
		_check(got.get("shape_owner") == polygon, "L shape owner is the CollisionPolygon2D")
	body.queue_free()
	l_body.queue_free()
	_end()


# --- Cross-check against Godot's physics engine --------------------------------------------

func _engine_3d() -> void:
	_begin("engine cross-check 3D (intersect_point / intersect_shape)")
	var specs := _specs_3d()
	var bodies: Array[StaticBody3D] = []
	for i in specs.size():
		var shape: Shape3D = (specs[i][1] as Shape3D).duplicate()
		# Jolt rounds edges by the margin (Godot Physics does not use it).
		shape.margin = 0.0
		var body := StaticBody3D.new()
		body.collision_layer = 1 << i
		body.collision_mask = 0
		body.transform = _random_xform_3d(false)
		body.add_child(_collision_shape_3d(shape, Transform3D.IDENTITY))
		add_child(body)
		bodies.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().find_world_3d().direct_space_state
	# Before Godot 4.7, Jolt placed a WorldBoundaryShape3D at -d instead of d (fixed by
	# godotengine/godot#118948), so the engine itself is wrong for an offset plane there.
	var version := Engine.get_version_info()
	var old_jolt: bool = ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics" \
			and int(version["major"]) * 100 + int(version["minor"]) < 407
	for i in specs.size():
		var what: String = specs[i][0]
		var extent: Vector3 = specs[i][2]
		var body := bodies[i]
		var node := body.get_child(0) as CollisionShape3D
		var mask := 1 << i
		if old_jolt and node.shape is WorldBoundaryShape3D:
			_log("  skip: %s with Jolt before Godot 4.7 (engine bug godotengine/godot#118948)" % what)
			continue
		for j in 150:
			var p := body.transform * _random_vec3(extent)
			var hit := ShapeSDF3D.query_node(node, p)
			var d: float = hit["distance"]
			var c: Vector3 = hit["point"]
			var n: Vector3 = hit["normal"]
			_check(not _point_hits_3d(space, c + n * 0.01, mask), "%s: engine says inside just outside %s" % [what, c])
			_check(_point_hits_3d(space, c - n * 0.01, mask), "%s: engine says outside just inside %s" % [what, c])
			if d > 0.05:
				_check(not _point_hits_3d(space, p, mask), "%s: engine says %s (d=%s) is inside" % [what, p, d])
				_check(not _sphere_hits_3d(space, p, d * 0.99, mask), "%s: sphere r=0.99d at %s touches (d=%s)" % [what, p, d])
				_check(_sphere_hits_3d(space, p, d * 1.01, mask), "%s: sphere r=1.01d at %s misses (d=%s)" % [what, p, d])
			elif d < -0.01:
				_check(_point_hits_3d(space, p, mask), "%s: engine says %s (d=%s) is outside" % [what, p, d])

	# The README's "nearest surface in the world" snippet against a brute-force search
	# over every body.
	for j in 200:
		var p := _random_vec3(Vector3(9, 9, 9))
		var max_distance := _rng.randf_range(0.5, 6.0)
		var want := {}
		for body in bodies:
			if old_jolt and (body.get_child(0) as CollisionShape3D).shape is WorldBoundaryShape3D:
				continue
			var hit := ShapeSDF3D.query_object(body, p)
			if float(hit["distance"]) <= max_distance and (want.is_empty() or float(hit["distance"]) < float(want["distance"])):
				want = hit
		var params_exclude: Array[RID] = []
		if old_jolt:
			for body in bodies:
				if (body.get_child(0) as CollisionShape3D).shape is WorldBoundaryShape3D:
					params_exclude.append(body.get_rid())
		var got := _nearest_surface(space, p, max_distance, params_exclude)
		_check(got.is_empty() == want.is_empty() and (got.is_empty() or (
				absf(float(got["distance"]) - float(want["distance"])) < 1e-6 and got["shape_owner"] == want["shape_owner"])),
				"nearest surface from %s within %s: got %s, want %s" % [p, max_distance, got, want])
	for body in bodies:
		body.queue_free()
	_end()


## Same code as the README's "nearest surface in the world" example (plus `exclude`, only
## used to leave out what old Jolt gets wrong).
func _nearest_surface(space: PhysicsDirectSpaceState3D, point: Vector3, max_distance: float, exclude: Array[RID] = []) -> Dictionary:
	var sphere := SphereShape3D.new()
	sphere.radius = max_distance
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.transform = Transform3D(Basis(), point)
	params.exclude = exclude
	var best := {}
	for overlap in space.intersect_shape(params, 32):
		var object := overlap["collider"] as CollisionObject3D
		if object == null:
			continue
		var hit := ShapeSDF3D.query_object(object, point)
		if not hit.is_empty() and (best.is_empty() or float(hit["distance"]) < float(best["distance"])):
			best = hit
	return best


func _engine_2d() -> void:
	_begin("engine cross-check 2D (intersect_point / intersect_shape)")
	# Godot 2D physics works in pixels, so use pixel-sized shapes.
	var specs := [
		["circle", _circle(60.0), Vector2(120, 120)],
		["rectangle", _rectangle(Vector2(80, 200)), Vector2(120, 180)],
		["capsule", _capsule_2d(30.0, 160.0), Vector2(90, 150)],
		["pentagon", _convex_2d(_regular_polygon(5, 70.0, false)), Vector2(120, 120)],
		["hexagon (other winding)", _convex_2d(_regular_polygon(6, 50.0, true)), Vector2(100, 100)],
		["segment", _segment(Vector2(-60, 10), Vector2(50, -30)), Vector2(100, 100)],
		["world boundary", _world_boundary_2d(Vector2(0.3, -1).normalized(), 15.0), Vector2(120, 120)],
	]
	var bodies: Array[StaticBody2D] = []
	for i in specs.size():
		var body := StaticBody2D.new()
		body.collision_layer = 1 << i
		body.collision_mask = 0
		body.transform = Transform2D(_rng.randf_range(-PI, PI), _random_vec2(Vector2(300, 300)))
		body.add_child(_collision_shape_2d(specs[i][1], Transform2D.IDENTITY))
		add_child(body)
		bodies.append(body)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().find_world_2d().direct_space_state
	for i in specs.size():
		var what: String = specs[i][0]
		var extent: Vector2 = specs[i][2]
		var body := bodies[i]
		var node := body.get_child(0) as CollisionShape2D
		var mask := 1 << i
		var has_inside := not (node.shape is SegmentShape2D)
		for j in 150:
			var p := body.transform * _random_vec2(extent)
			var hit := ShapeSDF2D.query_node(node, p)
			var d: float = hit["distance"]
			var c: Vector2 = hit["point"]
			var n: Vector2 = hit["normal"]
			if has_inside:
				_check(not _point_hits_2d(space, c + n * 0.5, mask), "%s: engine says inside just outside %s" % [what, c])
				_check(_point_hits_2d(space, c - n * 0.5, mask), "%s: engine says outside just inside %s" % [what, c])
			if d > 2.0:
				_check(not _point_hits_2d(space, p, mask), "%s: engine says %s (d=%s) is inside" % [what, p, d])
				_check(not _circle_hits_2d(space, p, d * 0.99, mask), "%s: circle r=0.99d at %s touches (d=%s)" % [what, p, d])
				_check(_circle_hits_2d(space, p, d * 1.01, mask), "%s: circle r=1.01d at %s misses (d=%s)" % [what, p, d])
			elif d < -0.5:
				_check(_point_hits_2d(space, p, mask), "%s: engine says %s (d=%s) is outside" % [what, p, d])
	for body in bodies:
		body.queue_free()
	_end()


# --- The README gravity example ---------------------------------------------------------

func _gravity_example() -> void:
	_begin("gravity example (README) on a capsule planet")
	var planet := StaticBody3D.new()
	planet.transform = Transform3D(Basis(Vector3.BACK, 0.5), Vector3(20, 0, 0))
	planet.add_child(_collision_shape_3d(_capsule_3d(2.0, 10.0), Transform3D.IDENTITY))
	add_child(planet)
	var ball := RigidBody3D.new()
	ball.set_script(load("res://test/gravity_ball.gd"))
	ball.set("planet", planet)
	ball.gravity_scale = 0.0
	ball.linear_damp = 2.0
	ball.angular_damp = 2.0
	var material := PhysicsMaterial.new()
	material.bounce = 0.0
	material.friction = 1.0
	ball.physics_material_override = material
	var ball_shape := CollisionShape3D.new()
	ball_shape.shape = _sphere(0.25)
	ball.add_child(ball_shape)
	# Beside the cylinder part and off to one side, so plain "pull to the center" would differ.
	ball.position = planet.transform * Vector3(4.0, 2.5, 1.5)
	add_child(ball)
	await get_tree().physics_frame
	var start := ShapeSDF3D.query_object(planet, ball.global_position)
	for i in 300:
		await get_tree().physics_frame
	var end_hit := ShapeSDF3D.query_object(planet, ball.global_position)
	var gap: float = end_hit["distance"]
	_log("  ball started %.3f from the surface, ended %.4f (ball radius 0.25), speed %.4f" % [
			start["distance"], gap, ball.linear_velocity.length()])
	_check(absf(gap - 0.25) < 0.03, "ball should rest on the surface: distance %s" % gap)
	_check(ball.linear_velocity.length() < 0.1, "ball should be at rest: speed %s" % ball.linear_velocity.length())
	# It falls straight down onto the closest surface point, not towards the center.
	var landed: Vector3 = end_hit["point"]
	_check(landed.distance_to(start["point"]) < 0.3, "ball landed at %s, closest point at start %s" % [landed, start["point"]])
	planet.queue_free()
	ball.queue_free()
	_end()


# --- Speed ----------------------------------------------------------------------------

func _benchmark() -> void:
	_log("speed (microseconds per call, this build, includes loop overhead):")
	var points: Array[Vector3] = []
	for i in 64:
		points.append(_random_vec3(Vector3(4, 4, 4)))
	var xf := _random_xform_3d(true)
	var calls := 20000
	for spec in _specs_3d():
		if spec[0].ends_with("0.2") or spec[0].ends_with("0.1") or spec[0].ends_with("h=2") or spec[0].ends_with("0.5"):
			continue
		var shape: Shape3D = spec[1]
		var t0 := Time.get_ticks_usec()
		for i in calls:
			ShapeSDF3D.distance(shape, xf, points[i & 63])
		var t1 := Time.get_ticks_usec()
		for i in calls:
			ShapeSDF3D.query(shape, xf, points[i & 63])
		var t2 := Time.get_ticks_usec()
		_log("  %-22s distance %5.2f   query %5.2f" % [spec[0], float(t1 - t0) / calls, float(t2 - t1) / calls])
	var t3 := Time.get_ticks_usec()
	for i in calls:
		ShapeSDF3D.torus_distance(xf, 2.0, 0.5, points[i & 63])
	var t4 := Time.get_ticks_usec()
	_log("  %-22s distance %5.2f" % ["torus", float(t4 - t3) / calls])
	var points_2d: Array[Vector2] = []
	for i in 64:
		points_2d.append(_random_vec2(Vector2(4, 4)))
	var xf_2d := _random_xform_2d(true)
	for shape in [_circle(2.0), _rectangle(Vector2(2, 6)), _convex_2d(_regular_polygon(8, 2.0, false))]:
		var t5 := Time.get_ticks_usec()
		for i in calls:
			ShapeSDF2D.distance(shape, xf_2d, points_2d[i & 63])
		var t6 := Time.get_ticks_usec()
		var label := "2D " + str(shape.get_class()).replace("Shape2D", "")
		if shape is ConvexPolygonShape2D:
			label += " (8 points)"
		_log("  %-22s distance %5.2f" % [label, float(t6 - t5) / calls])


# --- Helpers ----------------------------------------------------------------------------

func _shape_query_3d(shape: Shape3D) -> Callable:
	return func(xf: Transform3D, p: Vector3) -> Dictionary: return ShapeSDF3D.query(shape, xf, p)


func _shape_distance_3d(shape: Shape3D) -> Callable:
	return func(xf: Transform3D, p: Vector3) -> float: return ShapeSDF3D.distance(shape, xf, p)


func _torus_query(major: float, minor: float) -> Callable:
	return func(xf: Transform3D, p: Vector3) -> Dictionary: return ShapeSDF3D.torus_query(xf, major, minor, p)


func _torus_distance(major: float, minor: float) -> Callable:
	return func(xf: Transform3D, p: Vector3) -> float: return ShapeSDF3D.torus_distance(xf, major, minor, p)


func _gradient_3d(dist: Callable, xf: Transform3D, p: Vector3, h: float) -> Vector3:
	var g := Vector3.ZERO
	for axis in 3:
		var e := Vector3.ZERO
		e[axis] = h
		g[axis] = (float(dist.call(xf, p + e)) - float(dist.call(xf, p - e))) / (2.0 * h)
	return g.normalized()


func _gradient_2d(shape: Shape2D, xf: Transform2D, p: Vector2, h: float) -> Vector2:
	var gx := ShapeSDF2D.distance(shape, xf, p + Vector2(h, 0)) - ShapeSDF2D.distance(shape, xf, p - Vector2(h, 0))
	var gy := ShapeSDF2D.distance(shape, xf, p + Vector2(0, h)) - ShapeSDF2D.distance(shape, xf, p - Vector2(0, h))
	return Vector2(gx, gy).normalized()


func _point_hits_3d(space: PhysicsDirectSpaceState3D, p: Vector3, mask: int) -> bool:
	var params := PhysicsPointQueryParameters3D.new()
	params.position = p
	params.collision_mask = mask
	return not space.intersect_point(params, 1).is_empty()


func _sphere_hits_3d(space: PhysicsDirectSpaceState3D, p: Vector3, radius: float, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _sphere(radius)
	params.transform = Transform3D(Basis(), p)
	params.collision_mask = mask
	return not space.intersect_shape(params, 1).is_empty()


func _point_hits_2d(space: PhysicsDirectSpaceState2D, p: Vector2, mask: int) -> bool:
	var params := PhysicsPointQueryParameters2D.new()
	params.position = p
	params.collision_mask = mask
	return not space.intersect_point(params, 1).is_empty()


func _circle_hits_2d(space: PhysicsDirectSpaceState2D, p: Vector2, radius: float, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = _circle(radius)
	params.transform = Transform2D(0.0, p)
	params.collision_mask = mask
	return not space.intersect_shape(params, 1).is_empty()


func _random_vec3(extent: Vector3) -> Vector3:
	return Vector3(_rng.randf_range(-extent.x, extent.x), _rng.randf_range(-extent.y, extent.y),
			_rng.randf_range(-extent.z, extent.z))


func _random_vec2(extent: Vector2) -> Vector2:
	return Vector2(_rng.randf_range(-extent.x, extent.x), _rng.randf_range(-extent.y, extent.y))


func _random_basis_3d() -> Basis:
	var axis := _random_vec3(Vector3.ONE)
	if axis.length() < 0.1:
		axis = Vector3.UP
	return Basis(axis.normalized(), _rng.randf_range(-PI, PI))


## With scale: uniform, and mirrored (one axis negated) a quarter of the time.
func _random_xform_3d(with_scale: bool) -> Transform3D:
	var s := _rng.randf_range(0.3, 3.0) if with_scale else 1.0
	var mirror := -1.0 if with_scale and _rng.randf() < 0.25 else 1.0
	return Transform3D(_random_basis_3d() * Basis.from_scale(Vector3(s * mirror, s, s)), _random_vec3(Vector3(5, 5, 5)))


## With scale: uniform, and mirrored (like scale.x = -1 on a flipped sprite) a quarter
## of the time.
func _random_xform_2d(with_scale: bool) -> Transform2D:
	var s := _rng.randf_range(0.3, 3.0) if with_scale else 1.0
	var mirror := -1.0 if with_scale and _rng.randf() < 0.25 else 1.0
	return Transform2D(_rng.randf_range(-PI, PI), Vector2(s * mirror, s), 0.0, _random_vec2(Vector2(5, 5)))


func _regular_polygon(sides: int, radius: float, clockwise: bool) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		var angle := TAU * i / sides * (-1.0 if clockwise else 1.0) + 0.3
		points.append(Vector2(cos(angle), sin(angle)) * radius + Vector2(0.2, -0.1) * radius)
	return points


func _sphere(radius: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = radius
	return s


func _box(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


func _capsule_3d(radius: float, height: float) -> CapsuleShape3D:
	var s := CapsuleShape3D.new()
	s.radius = radius
	s.height = height
	return s


func _cylinder(radius: float, height: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return s


func _world_boundary_3d(plane: Plane) -> WorldBoundaryShape3D:
	var s := WorldBoundaryShape3D.new()
	s.plane = plane
	return s


func _circle(radius: float) -> CircleShape2D:
	var s := CircleShape2D.new()
	s.radius = radius
	return s


func _rectangle(size: Vector2) -> RectangleShape2D:
	var s := RectangleShape2D.new()
	s.size = size
	return s


func _capsule_2d(radius: float, height: float) -> CapsuleShape2D:
	var s := CapsuleShape2D.new()
	s.radius = radius
	s.height = height
	return s


func _segment(a: Vector2, b: Vector2) -> SegmentShape2D:
	var s := SegmentShape2D.new()
	s.a = a
	s.b = b
	return s


func _world_boundary_2d(normal: Vector2, line_distance: float) -> WorldBoundaryShape2D:
	var s := WorldBoundaryShape2D.new()
	s.normal = normal
	s.distance = line_distance
	return s


func _convex_2d(points: PackedVector2Array) -> ConvexPolygonShape2D:
	var s := ConvexPolygonShape2D.new()
	s.points = points
	return s


func _collision_shape_3d(shape: Shape3D, xf: Transform3D) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = xf
	return node


func _collision_shape_2d(shape: Shape2D, xf: Transform2D) -> CollisionShape2D:
	var node := CollisionShape2D.new()
	node.shape = shape
	node.transform = xf
	return node


func _near(a: float, b: float, s: float) -> bool:
	return absf(a - b) <= TOL * maxf(s, absf(b))


func _near_v3(a: Vector3, b: Vector3, s: float) -> bool:
	return a.distance_to(b) <= TOL * maxf(s, b.length())


func _near_v2(a: Vector2, b: Vector2, s: float) -> bool:
	return a.distance_to(b) <= TOL * maxf(s, b.length())


func _begin(title: String) -> void:
	_section = title
	_section_checks = 0
	_section_failures = 0


func _end() -> void:
	_log("%s  %s: %d checks" % ["PASS" if _section_failures == 0 else "FAIL", _section, _section_checks]
			+ ("" if _section_failures == 0 else ", %d failed" % _section_failures))


func _check(ok: bool, what: String) -> void:
	_checks += 1
	_section_checks += 1
	if ok:
		return
	_failures += 1
	_section_failures += 1
	if _section_failures <= MAX_FAIL_LINES:
		_log("  fail: " + what)
	elif _section_failures == MAX_FAIL_LINES + 1:
		_log("  (more failures in this section not shown)")


func _log(line: String) -> void:
	print(line)
	_lines.append(line)


func _finish() -> void:
	_done = true
	_log("RESULT: %d checks, %d failures" % [_checks, _failures])
	_write_results()
	get_tree().quit(1 if _failures > 0 else 0)


func _on_watchdog() -> void:
	if _done:
		return
	_log("ABORTED: the tests did not finish (script error?) in section: " + _section)
	_log("RESULT: %d checks, %d failures + aborted" % [_checks, _failures])
	_write_results()
	get_tree().quit(2)


func _write_results() -> void:
	var out := OS.get_environment("SDF_OUT")
	if out.is_empty():
		return
	var file := FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write " + out)
		return
	file.store_string("\n".join(_lines) + "\n")
	file.close()
