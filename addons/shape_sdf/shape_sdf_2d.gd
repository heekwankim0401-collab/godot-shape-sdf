@tool
class_name ShapeSDF2D
extends RefCounted
## Signed distance queries against 2D physics shapes.
##
## All functions are static; there is nothing to instantiate or enable.
## Distances are in world units (pixels): negative inside the shape, zero on its
## surface, positive outside.[br][br]
## [method query] and the other [code]query*[/code] functions return a [Dictionary]:[br]
## - [code]distance[/code] ([float]): the signed distance.[br]
## - [code]point[/code] ([Vector2]): the closest point on the shape's outline.[br]
## - [code]normal[/code] ([Vector2]): the unit outward normal at [code]point[/code].
## For a point outside the shape it points from [code]point[/code] towards the queried point,
## so [code]-normal[/code] pulls towards the outline.[br][br]
## They return an empty [Dictionary] (and [method distance] returns [constant @GDScript.NAN])
## when the shape is [code]null[/code], not supported (see [method is_supported]) or the
## transform cannot be inverted.[br][br]
## Supported: [CircleShape2D], [RectangleShape2D], [CapsuleShape2D], [ConvexPolygonShape2D],
## [SegmentShape2D] and [WorldBoundaryShape2D]. A segment has no inside, so its distance is
## never negative.[br][br]
## Exact for transforms made of translation, rotation and uniform scale. With non-uniform
## scale or skew the sign is still right and [code]point[/code] is on the outline, but it may
## not be the closest one.[br][br]
## The formulas follow Inigo Quilez, "2D distance functions"
## (https://iquilezles.org/articles/distfunctions2d/), reworked to also return the closest
## point.


## Returns the signed distance from [param point] to [param shape] placed with
## [param shape_xform], both in the same space (usually global).
## Returns [constant @GDScript.NAN] if the shape is not supported.
static func distance(shape: Shape2D, shape_xform: Transform2D, point: Vector2) -> float:
	if shape == null or not _is_invertible(shape_xform):
		return NAN
	var hit := _local_hit(shape, shape_xform.affine_inverse() * point)
	if hit.is_empty():
		return NAN
	return _world_distance(hit, shape_xform, point)


## Returns [code]{distance, point, normal}[/code] for [param point] against [param shape]
## placed with [param shape_xform]. Returns [code]{}[/code] if the shape is not supported.
static func query(shape: Shape2D, shape_xform: Transform2D, point: Vector2) -> Dictionary:
	if shape == null or not _is_invertible(shape_xform):
		return {}
	var inverse := shape_xform.affine_inverse()
	var hit := _local_hit(shape, inverse * point)
	if hit.is_empty():
		return {}
	return _world_result(hit, shape_xform, inverse, point)


## Same as [method query], using the shape and global transform of [param node].
## The node must be inside the scene tree. Its [member CollisionShape2D.disabled] flag
## is ignored.
static func query_node(node: CollisionShape2D, point: Vector2) -> Dictionary:
	if node == null or not node.is_inside_tree():
		return {}
	return query(node.shape, node.global_transform, point)


## Queries every enabled, supported shape of [param object] (a body or area, including
## the convex pieces a [CollisionPolygon2D] builds in [constant CollisionPolygon2D.BUILD_SOLIDS]
## mode) and returns the result with the smallest signed distance. Adds two keys:[br]
## - [code]shape[/code] ([int]): the shape index, as in physics query results.[br]
## - [code]shape_owner[/code] ([Object]): the node that owns the shape, usually a
## [CollisionShape2D] or [CollisionPolygon2D].[br]
## Outside all shapes this is the exact distance to their union. Inside overlapping or
## touching shapes it is the depth inside the single deepest shape, which can be less
## than the depth inside the union. Unsupported shapes are skipped. The object must be
## inside the scene tree. Returns [code]{}[/code] if no shape could be queried.
static func query_object(object: CollisionObject2D, point: Vector2) -> Dictionary:
	if object == null or not object.is_inside_tree():
		return {}
	var best := {}
	var object_xform := object.global_transform
	for owner_id in object.get_shape_owners():
		if object.is_shape_owner_disabled(owner_id):
			continue
		var owner_xform := object_xform * object.shape_owner_get_transform(owner_id)
		for i in object.shape_owner_get_shape_count(owner_id):
			var hit := query(object.shape_owner_get_shape(owner_id, i), owner_xform, point)
			if hit.is_empty():
				continue
			if best.is_empty() or float(hit["distance"]) < float(best["distance"]):
				hit["shape"] = object.shape_owner_get_shape_index(owner_id, i)
				hit["shape_owner"] = object.shape_owner_get_owner(owner_id)
				best = hit
	return best


## Returns [code]true[/code] if [param shape] can be queried: a [CircleShape2D],
## [RectangleShape2D], [CapsuleShape2D], [SegmentShape2D], a [ConvexPolygonShape2D] with
## at least three points and a non-zero area, or a [WorldBoundaryShape2D] whose normal is
## not zero.
static func is_supported(shape: Shape2D) -> bool:
	return not _local_hit(shape, Vector2.ZERO).is_empty()


# --- Internals -----------------------------------------------------------------------
# Each _shape function returns [closest_point: Vector2, normal: Vector2, inside: bool]
# in the shape's local space. The distance is always derived from the closest point.

static func _is_invertible(xform: Transform2D) -> bool:
	var det := xform.determinant()
	return det != 0.0 and is_finite(det)


static func _world_distance(hit: Array, xform: Transform2D, point: Vector2) -> float:
	var local_point: Vector2 = hit[0]
	var d := point.distance_to(xform * local_point)
	return -d if hit[2] else d


static func _world_result(hit: Array, xform: Transform2D, inverse: Transform2D, point: Vector2) -> Dictionary:
	var local_point: Vector2 = hit[0]
	var local_normal: Vector2 = hit[1]
	var closest := xform * local_point
	# Normals transform with the inverse transpose, which also handles scale and skew.
	var normal := inverse.basis_xform_inv(local_normal).normalized()
	var d := point.distance_to(closest)
	return {"distance": -d if hit[2] else d, "point": closest, "normal": normal}


static func _local_hit(shape: Shape2D, p: Vector2) -> Array:
	if shape is CircleShape2D:
		return _circle(p, (shape as CircleShape2D).radius)
	if shape is RectangleShape2D:
		return _rectangle(p, (shape as RectangleShape2D).size * 0.5)
	if shape is CapsuleShape2D:
		var capsule := shape as CapsuleShape2D
		return _capsule(p, capsule.radius, capsule.height)
	if shape is ConvexPolygonShape2D:
		return _convex_polygon(p, (shape as ConvexPolygonShape2D).points)
	if shape is SegmentShape2D:
		var segment := shape as SegmentShape2D
		return _segment(p, segment.a, segment.b)
	if shape is WorldBoundaryShape2D:
		var boundary := shape as WorldBoundaryShape2D
		return _world_boundary(p, boundary.normal, boundary.distance)
	return []


static func _circle(p: Vector2, radius: float) -> Array:
	var l := p.length()
	# At the center every direction is equally close: use Vector2.UP (0, -1).
	var n: Vector2 = p / l if l > 0.0 else Vector2.UP
	return [n * radius, n, l < radius]


static func _rectangle(p: Vector2, half: Vector2) -> Array:
	var q := p.abs() - half
	if q.x > 0.0 or q.y > 0.0:
		var clamped := p.clamp(-half, half)
		return [clamped, (p - clamped).normalized(), false]
	# Inside or on the outline: the nearest side is the one with the smallest gap.
	# Ties go to X.
	var axis := q.max_axis_index()
	var s := 1.0 if p[axis] >= 0.0 else -1.0
	var c := p
	c[axis] = s * half[axis]
	var n := Vector2.ZERO
	n[axis] = s
	return [c, n, q[axis] < 0.0]


static func _capsule(p: Vector2, radius: float, height: float) -> Array:
	# CapsuleShape2D.height is the full height, caps included, along local Y.
	var a := maxf(height * 0.5 - radius, 0.0)
	var axis_point := Vector2(0.0, clampf(p.y, -a, a))
	var v := p - axis_point
	var l := v.length()
	# On the axis both sides are equally close: use +X.
	var n: Vector2 = v / l if l > 0.0 else Vector2.RIGHT
	return [axis_point + n * radius, n, l < radius]


static func _convex_polygon(p: Vector2, points: PackedVector2Array) -> Array:
	var count := points.size()
	if count < 3:
		return []
	# Work out the winding from the signed area, so both windings work.
	var area2 := 0.0
	for i in count:
		area2 += points[i].cross(points[(i + 1) % count])
	if area2 == 0.0 or not is_finite(area2):
		return []
	var flip := 1.0 if area2 > 0.0 else -1.0
	var outside := false
	var best_gap := -INF
	var best_normal := Vector2.ZERO
	var best_point := Vector2.ZERO
	var best_distance_sq := INF
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		var edge := b - a
		var edge_length := edge.length()
		if edge_length == 0.0:
			continue
		var n := Vector2(edge.y, -edge.x) * (flip / edge_length)
		var gap := n.dot(p - a)
		if gap > 0.0:
			outside = true
		# Inside a convex polygon the closest point is on the nearest edge line.
		if gap > best_gap:
			best_gap = gap
			best_normal = n
		# Outside it is the closest point over all edges.
		var c := Geometry2D.get_closest_point_to_segment(p, a, b)
		var distance_sq := p.distance_squared_to(c)
		if distance_sq < best_distance_sq:
			best_distance_sq = distance_sq
			best_point = c
	if outside:
		var v := p - best_point
		var l := v.length()
		return [best_point, v / l if l > 0.0 else best_normal, false]
	return [p - best_normal * best_gap, best_normal, best_gap < 0.0]


static func _segment(p: Vector2, a: Vector2, b: Vector2) -> Array:
	var c := Geometry2D.get_closest_point_to_segment(p, a, b)
	var v := p - c
	var l := v.length()
	var n := Vector2.UP
	if l > 0.0:
		n = v / l
	elif a != b:
		# On the segment: use its perpendicular (b - a).orthogonal().
		n = (b - a).orthogonal().normalized()
	return [c, n, false]


static func _world_boundary(p: Vector2, normal: Vector2, line_distance: float) -> Array:
	# WorldBoundaryShape2D keeps bodies on the side the normal points to, so that side is
	# outside. The line is normal.dot(x) == distance, with normal not necessarily unit.
	var l := normal.length()
	if l == 0.0:
		return []
	var n := normal / l
	var sd := n.dot(p) - line_distance / l
	return [p - n * sd, n, sd < 0.0]
