extends Node2D
## Shape SDF demo (2D). Not part of the add-on.
##
## Colors every pixel by its signed distance to the shapes of one StaticBody2D, using
## ShapeSDF2D.distance(): blue inside, orange outside, a white line on the outline and a
## band every 24 pixels. Move the mouse to see ShapeSDF2D.query_object() for that point:
## the line to the closest point, the outward normal there (green) and the distance.
##
## Used to make the README images: with the environment variable SDF_CAPTURE set to a
## .png path the scene saves a screenshot once the field is done and quits; with SDF_ICON
## set it writes the 256x256 icon and quits right away.

const FIELD_SCALE := 2  # one distance sample per 2x2 pixels
const ROWS_PER_FRAME := 12
const BAND := 24.0
const FIELD_SIZE := Vector2i(640, 360)  # 1280x720 window / FIELD_SCALE

var _body: StaticBody2D
var _shapes: Array = []  # [Shape2D, Transform2D] pairs, for the field
var _image: Image
var _texture: ImageTexture
var _next_row := 0
var _probes: Array[Vector2] = [Vector2(530, 255), Vector2(610, 505), Vector2(815, 150),
		Vector2(1105, 500), Vector2(455, 640), Vector2(318, 238), Vector2(905, 668)]
var _capture := ""
var _frames_after_field := 0


func _ready() -> void:
	var icon := OS.get_environment("SDF_ICON")
	if not icon.is_empty():
		_write_icon(icon)
		get_tree().quit()
		return
	_capture = OS.get_environment("SDF_CAPTURE")
	_build_shapes()
	_image = Image.create(FIELD_SIZE.x, FIELD_SIZE.y, false, Image.FORMAT_RGB8)
	_image.fill(Color(0.12, 0.12, 0.14))
	_texture = ImageTexture.create_from_image(_image)
	var field := Sprite2D.new()
	field.texture = _texture
	field.centered = false
	field.scale = Vector2(FIELD_SCALE, FIELD_SCALE)
	field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	field.show_behind_parent = true
	add_child(field)


func _build_shapes() -> void:
	_body = StaticBody2D.new()
	add_child(_body)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(240, 130)
	_add_shape(rect, Transform2D(0.35, Vector2(310, 235)))
	var circle := CircleShape2D.new()
	circle.radius = 95.0
	_add_shape(circle, Transform2D(0.0, Vector2(640, 470)))
	var capsule := CapsuleShape2D.new()
	capsule.radius = 55.0
	capsule.height = 300.0
	_add_shape(capsule, Transform2D(-0.75, Vector2(990, 300)))
	var pentagon := ConvexPolygonShape2D.new()
	var points := PackedVector2Array()
	for i in 5:
		points.append(Vector2.from_angle(TAU * i / 5.0 - PI / 2.0) * 95.0)
	pentagon.points = points
	_add_shape(pentagon, Transform2D(0.2, Vector2(255, 560)))
	var segment := SegmentShape2D.new()
	segment.a = Vector2(-160, 0)
	segment.b = Vector2(160, 0)
	_add_shape(segment, Transform2D(0.25, Vector2(1010, 610)))


func _add_shape(shape: Shape2D, xform: Transform2D) -> void:
	var node := CollisionShape2D.new()
	node.shape = shape
	node.transform = xform
	_body.add_child(node)
	_shapes.append([shape, xform])


func _process(_delta: float) -> void:
	if _image == null:
		return
	if _next_row < _image.get_height():
		_fill_rows()
	elif not _capture.is_empty():
		_frames_after_field += 1
		if _frames_after_field == 3:
			_save_capture(get_viewport().get_texture().get_image(), _capture)
			get_tree().quit()
	queue_redraw()


func _fill_rows() -> void:
	var last := mini(_next_row + ROWS_PER_FRAME, _image.get_height())
	for y in range(_next_row, last):
		for x in _image.get_width():
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * FIELD_SCALE
			_image.set_pixel(x, y, field_color(_field_distance(p)))
	_next_row = last
	_texture.update(_image)


## The union of all shapes: the smallest signed distance.
func _field_distance(p: Vector2) -> float:
	var best := INF
	for pair in _shapes:
		best = minf(best, ShapeSDF2D.distance(pair[0], pair[1], p))
	return best


func field_color(d: float) -> Color:
	var base := Color(0.33, 0.62, 0.95) if d < 0.0 else Color(0.97, 0.64, 0.30)
	var shade := 0.35 + 0.65 * (1.0 - exp(-absf(d) / 70.0))
	var band := 0.86 + 0.14 * cos(TAU * d / BAND)
	var k := shade * band
	var c := Color(base.r * k, base.g * k, base.b * k)
	return c.lerp(Color.WHITE, 1.0 - smoothstep(1.0, 2.6, absf(d)))


func _draw() -> void:
	if _image == null:
		return
	var font := ThemeDB.fallback_font
	var probes := _probes.duplicate()
	if _capture.is_empty():
		probes.append(get_local_mouse_position())
	for p in probes:
		var hit := ShapeSDF2D.query_object(_body, p)
		if hit.is_empty():
			continue
		var c: Vector2 = hit["point"]
		var n: Vector2 = hit["normal"]
		var d: float = hit["distance"]
		draw_line(p, c, Color(1, 1, 1, 0.95), 2.0, true)
		_draw_arrow(c, c + n * 42.0, Color(0.25, 0.95, 0.45))
		draw_circle(p, 6.0, Color.WHITE)
		draw_circle(p, 3.5, Color(0.1, 0.1, 0.12))
		draw_circle(c, 4.5, Color(0.1, 0.1, 0.12))
		var label := "d = %.1f" % d
		var at: Vector2 = p + Vector2(12, -12)
		draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
		draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	# Title.
	draw_rect(Rect2(24, 22, 640, 104), Color(0.05, 0.06, 0.08, 0.78))
	draw_string(font, Vector2(44, 70), "Shape SDF", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
	draw_string(font, Vector2(46, 108), "ShapeSDF2D.query_object(body, point)  ->  distance, point, normal",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.85, 0.88, 0.92))
	if _next_row < _image.get_height():
		draw_string(font, Vector2(46, 160), "Computing the distance field...", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


## Saves the PNG, plus a lossy .webp next to it (the Asset Store takes 600 KB at most).
func _save_capture(image: Image, path: String) -> void:
	image.save_png(path)
	image.save_webp(path.get_basename() + ".webp", true, 0.9)


func _draw_arrow(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from, to, color, 4.0, true)
	var dir := (to - from).normalized()
	var side := dir.orthogonal() * 8.0
	draw_colored_polygon(PackedVector2Array([to + dir * 12.0, to + side, to - side]), color)


## 256x256 icon: the distance field of a tilted capsule and a circle.
func _write_icon(path: String) -> void:
	var capsule := CapsuleShape2D.new()
	capsule.radius = 34.0
	capsule.height = 170.0
	var capsule_xform := Transform2D(0.75, Vector2(112, 140))
	var circle := CircleShape2D.new()
	circle.radius = 38.0
	var circle_xform := Transform2D(0.0, Vector2(184, 78))
	var image := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := minf(ShapeSDF2D.distance(capsule, capsule_xform, p), ShapeSDF2D.distance(circle, circle_xform, p))
			image.set_pixel(x, y, field_color(d * 0.75))
	image.save_png(path)
