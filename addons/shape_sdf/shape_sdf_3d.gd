@tool
class_name ShapeSDF3D
extends RefCounted
## Signed distance queries against 3D physics shapes.
##
## All functions are static; there is nothing to instantiate or enable.
## Distances are in world units: negative inside the shape, zero on its surface,
## positive outside.[br][br]
## [method query] and the other [code]query*[/code] functions return a [Dictionary]:[br]
## - [code]distance[/code] ([float]): the signed distance.[br]
## - [code]point[/code] ([Vector3]): the closest point on the shape's surface.[br]
## - [code]normal[/code] ([Vector3]): the unit outward surface normal at [code]point[/code].
## For a point outside the shape it points from [code]point[/code] towards the queried point,
## so [code]-normal[/code] pulls towards the surface.[br][br]
## They return an empty [Dictionary] (and [method distance] returns [constant @GDScript.NAN])
## when the shape is [code]null[/code], not supported (see [method is_supported]) or the
## transform cannot be inverted.[br][br]
## Supported: [SphereShape3D], [BoxShape3D], [CapsuleShape3D], [CylinderShape3D],
## [WorldBoundaryShape3D]. A torus has no physics shape in Godot; use [method torus_query].[br][br]
## Exact for transforms made of translation, rotation and uniform scale. With non-uniform
## scale the sign is still right and [code]point[/code] is on the surface, but it may not be
## the closest one (Godot physics does not support non-uniform scale on shapes either).[br][br]
## The formulas follow Inigo Quilez, "Distance functions"
## (https://iquilezles.org/articles/distfunctions/), reworked to also return the closest point.


## Returns the signed distance from [param point] to [param shape] placed with
## [param shape_xform], both in the same space (usually global).
## Returns [constant @GDScript.NAN] if the shape is not supported.
static func distance(shape: Shape3D, shape_xform: Transform3D, point: Vector3) -> float:
	if shape == null or not _is_invertible(shape_xform):
		return NAN
	var hit := _local_hit(shape, shape_xform.affine_inverse() * point)
	if hit.is_empty():
		return NAN
	return _world_distance(hit, shape_xform, point)


## Returns [code]{distance, point, normal}[/code] for [param point] against [param shape]
## placed with [param shape_xform]. Returns [code]{}[/code] if the shape is not supported.
static func query(shape: Shape3D, shape_xform: Transform3D, point: Vector3) -> Dictionary:
	if shape == null or not _is_invertible(shape_xform):
		return {}
	var inverse := shape_xform.affine_inverse()
	var hit := _local_hit(shape, inverse * point)
	if hit.is_empty():
		return {}
	return _world_result(hit, shape_xform, inverse, point)


## Same as [method query], using the shape and global transform of [param node].
## The node must be inside the scene tree. Its [member CollisionShape3D.disabled] flag
## is ignored.
static func query_node(node: CollisionShape3D, point: Vector3) -> Dictionary:
	if node == null or not node.is_inside_tree():
		return {}
	return query(node.shape, node.global_transform, point)


## Queries every enabled, supported shape of [param object] (a body or area, including
## shapes made by [CollisionPolygon3D] if they are supported) and returns the result
## with the smallest signed distance. Adds two keys:[br]
## - [code]shape[/code] ([int]): the shape index, as in physics query results.[br]
## - [code]shape_owner[/code] ([Object]): the node that owns the shape, usually a
## [CollisionShape3D].[br]
## Outside all shapes this is the exact distance to their union. Inside overlapping
## shapes it is the depth inside the single deepest shape, which can be less than the
## depth inside the union. Unsupported shapes are skipped. The object must be inside the
## scene tree. Returns [code]{}[/code] if no shape could be queried.
static func query_object(object: CollisionObject3D, point: Vector3) -> Dictionary:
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


## Signed distance to a torus placed with [param xform]. In its local space the torus lies
## in the XZ plane around the Y axis, like [TorusMesh]: [param major_radius] is the
## distance from the center to the middle of the tube and [param minor_radius] is the
## radius of the tube. For a [TorusMesh], major = (inner + outer) / 2 and
## minor = (outer - inner) / 2. Exact when minor_radius <= major_radius.
## Returns [constant @GDScript.NAN] if a radius is negative.
static func torus_distance(xform: Transform3D, major_radius: float, minor_radius: float, point: Vector3) -> float:
	if major_radius < 0.0 or minor_radius < 0.0 or not _is_invertible(xform):
		return NAN
	var hit := _torus(xform.affine_inverse() * point, major_radius, minor_radius)
	return _world_distance(hit, xform, point)


## Same as [method torus_distance], returning [code]{distance, point, normal}[/code].
static func torus_query(xform: Transform3D, major_radius: float, minor_radius: float, point: Vector3) -> Dictionary:
	if major_radius < 0.0 or minor_radius < 0.0 or not _is_invertible(xform):
		return {}
	var inverse := xform.affine_inverse()
	var hit := _torus(inverse * point, major_radius, minor_radius)
	return _world_result(hit, xform, inverse, point)


## Returns [code]true[/code] if [param shape] can be queried: a [SphereShape3D],
## [BoxShape3D], [CapsuleShape3D], [CylinderShape3D], or a [WorldBoundaryShape3D]
## whose plane normal is not zero.
static func is_supported(shape: Shape3D) -> bool:
	return not _local_hit(shape, Vector3.ZERO).is_empty()


# --- Internals -----------------------------------------------------------------------
# Each _shape function returns [closest_point: Vector3, normal: Vector3, inside: bool]
# in the shape's local space. The distance is always derived from the closest point.

static func _is_invertible(xform: Transform3D) -> bool:
	var det := xform.basis.determinant()
	return det != 0.0 and is_finite(det)


static func _world_distance(hit: Array, xform: Transform3D, point: Vector3) -> float:
	var local_point: Vector3 = hit[0]
	var d := point.distance_to(xform * local_point)
	return -d if hit[2] else d


static func _world_result(hit: Array, xform: Transform3D, inverse: Transform3D, point: Vector3) -> Dictionary:
	var local_point: Vector3 = hit[0]
	var local_normal: Vector3 = hit[1]
	var closest := xform * local_point
	# Normals transform with the inverse transpose, which also handles scale.
	var normal := (inverse.basis.transposed() * local_normal).normalized()
	var d := point.distance_to(closest)
	return {"distance": -d if hit[2] else d, "point": closest, "normal": normal}


static func _local_hit(shape: Shape3D, p: Vector3) -> Array:
	if shape is SphereShape3D:
		return _sphere(p, (shape as SphereShape3D).radius)
	if shape is BoxShape3D:
		return _box(p, (shape as BoxShape3D).size * 0.5)
	if shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		return _capsule(p, capsule.radius, capsule.height)
	if shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		return _cylinder(p, cylinder.radius, cylinder.height)
	if shape is WorldBoundaryShape3D:
		return _plane(p, (shape as WorldBoundaryShape3D).plane)
	return []


static func _sphere(p: Vector3, radius: float) -> Array:
	var l := p.length()
	# At the center every direction is equally close: use +Y.
	var n: Vector3 = p / l if l > 0.0 else Vector3.UP
	return [n * radius, n, l < radius]


static func _box(p: Vector3, half: Vector3) -> Array:
	var q := p.abs() - half
	if q.x > 0.0 or q.y > 0.0 or q.z > 0.0:
		var clamped := p.clamp(-half, half)
		return [clamped, (p - clamped).normalized(), false]
	# Inside or on the surface: the nearest face is the one with the smallest gap.
	# Ties go to X, then Y, then Z.
	var axis := q.max_axis_index()
	var s := 1.0 if p[axis] >= 0.0 else -1.0
	var c := p
	c[axis] = s * half[axis]
	var n := Vector3.ZERO
	n[axis] = s
	return [c, n, q[axis] < 0.0]


static func _capsule(p: Vector3, radius: float, height: float) -> Array:
	# CapsuleShape3D.height is the full height, caps included, along local Y.
	var a := maxf(height * 0.5 - radius, 0.0)
	var axis_point := Vector3(0.0, clampf(p.y, -a, a), 0.0)
	var v := p - axis_point
	var l := v.length()
	# On the axis every direction around it is equally close: use +X.
	var n: Vector3 = v / l if l > 0.0 else Vector3.RIGHT
	return [axis_point + n * radius, n, l < radius]


static func _cylinder(p: Vector3, radius: float, height: float) -> Array:
	var h := height * 0.5
	var rho := Vector2(p.x, p.z).length()
	# On the axis use +X as the radial direction.
	var u: Vector3 = Vector3(p.x / rho, 0.0, p.z / rho) if rho > 0.0 else Vector3.RIGHT
	var dr := rho - radius
	var dy := absf(p.y) - h
	var sy := 1.0 if p.y >= 0.0 else -1.0
	if dr > 0.0 or dy > 0.0:
		var c := u * minf(rho, radius) + Vector3(0.0, clampf(p.y, -h, h), 0.0)
		return [c, (p - c).normalized(), false]
	# Inside: the side wins ties against the caps.
	if dr >= dy:
		return [u * radius + Vector3(0.0, p.y, 0.0), u, dr < 0.0]
	return [Vector3(p.x, sy * h, p.z), Vector3(0.0, sy, 0.0), dy < 0.0]


static func _plane(p: Vector3, plane: Plane) -> Array:
	# WorldBoundaryShape3D is solid below the plane, so "above" (along the normal) is outside.
	if plane.normal == Vector3.ZERO:
		return []
	var unit := plane.normalized()
	var sd := unit.distance_to(p)
	return [p - unit.normal * sd, unit.normal, sd < 0.0]


static func _torus(p: Vector3, major_radius: float, minor_radius: float) -> Array:
	var rho := Vector2(p.x, p.z).length()
	# On the Y axis every point of the ring is equally close: use the one on +X.
	var u: Vector3 = Vector3(p.x / rho, 0.0, p.z / rho) if rho > 0.0 else Vector3.RIGHT
	var ring := u * major_radius
	var v := p - ring
	var l := v.length()
	# On the ring itself use +Y.
	var n: Vector3 = v / l if l > 0.0 else Vector3.UP
	return [ring + n * minor_radius, n, l < minor_radius]
