# Shape SDF

[한국어](README.ko.md)

Signed distance, closest surface point and surface normal from a point to a Godot
physics shape. For Godot 4.2 and later (tested on 4.2.2, 4.6.3 and 4.7.2), in plain
GDScript, with nothing to enable.

This is an add-on for
[godotengine/godot-proposals#5218](https://github.com/godotengine/godot-proposals/issues/5218),
"Provide signed distance functions (SDFs) for physics shapes/colliders". The proposal was
closed in 2026 for low interest, noting that the functions are easy to rebuild from Inigo
Quilez's formulas. This add-on is that rebuild, tested against Godot's own physics.

![The 2D demo: signed distance field of five shapes, with closest points and normals](media/thumbnail.png)

Typical uses: gravity or magnet forces around capsule, box or torus shaped objects, the
nearest surface to snap or teleport to, "how deep inside this area am I", time to impact
(`distance / speed`), ray marching against colliders.

```gdscript
var hit := ShapeSDF3D.query_node($Planet/CollisionShape3D, global_position)
if not hit.is_empty():
	print(hit.distance)  # < 0 inside, 0 on the surface, > 0 outside
	print(hit.point)     # closest point on the surface
	print(hit.normal)    # outward surface normal there; -normal pulls towards the surface
```

## Install

1. Copy the `addons/shape_sdf` folder into your project's `addons` folder.
2. That's it. There is no plugin to enable: the `ShapeSDF3D` and `ShapeSDF2D` classes are
   available once the editor has scanned the files. If the editor does not know them
   yet, use **Project > Reload Current Project**.

### From the official asset catalogs

Shape SDF was submitted to both official catalogs on 2026-11-26 and is waiting for
review. The links work once it is approved.

- [Godot Asset Store](https://store.godotengine.org/asset/khkhk/shape-sdf/): also the
  Asset Store tab in Godot 4.7 and later.
- [Godot Asset Library (search for "Shape SDF")](https://godotengine.org/asset-library/asset?filter=Shape+SDF):
  also the AssetLib tab in Godot 4.2 to 4.6. The direct link gets its number when the
  asset is approved.

Both install the same `addons/shape_sdf/` folder, with nothing to enable.

## API

All functions are static. Positions, transforms and distances are in the same space,
usually global. 2D uses `Shape2D`, `Transform2D`, `Vector2`, `CollisionShape2D` and
`CollisionObject2D` instead.

| Function | Returns |
|---|---|
| `ShapeSDF3D.distance(shape, shape_xform, point)` | Signed distance (`float`). `NAN` if the shape is not supported. |
| `ShapeSDF3D.query(shape, shape_xform, point)` | `{distance, point, normal}`. `{}` if not supported. |
| `ShapeSDF3D.query_node(collision_shape, point)` | Same, with the node's shape and `global_transform`. The node must be in the scene tree. Its `disabled` flag is ignored. |
| `ShapeSDF3D.query_object(collision_object, point)` | The nearest of all enabled, supported shapes of a body or area, with two more keys: `shape` (shape index, as in physics query results) and `shape_owner` (the node that owns the shape). |
| `ShapeSDF3D.torus_distance(xform, major_radius, minor_radius, point)` | Signed distance to a torus. |
| `ShapeSDF3D.torus_query(xform, major_radius, minor_radius, point)` | `{distance, point, normal}` for a torus. |
| `ShapeSDF3D.is_supported(shape)` | `true` if the shape can be queried. |
| `ShapeSDF2D.distance / query / query_node / query_object / is_supported` | The same for 2D (no torus). |

The result `Dictionary`:

- `distance` (`float`): negative inside the shape, zero on its surface, positive outside.
- `point` (`Vector3` / `Vector2`): the closest point on the surface.
- `normal` (`Vector3` / `Vector2`): the unit outward surface normal at `point`. Outside
  the shape it points from `point` towards the queried point.

`distance()` gives exactly the same number as `query().distance`, without building a
`Dictionary`.

## Supported shapes

| 3D | 2D |
|---|---|
| `SphereShape3D` | `CircleShape2D` |
| `BoxShape3D` | `RectangleShape2D` |
| `CapsuleShape3D` | `CapsuleShape2D` |
| `CylinderShape3D` | `ConvexPolygonShape2D` (at least 3 points, non-zero area, either winding) |
| `WorldBoundaryShape3D` (solid below the plane) | `SegmentShape2D` (no inside: distance is never negative) |
| Torus, through `torus_distance` / `torus_query` (Godot has no torus shape) | `WorldBoundaryShape2D` (solid on the side away from the normal) |

Not supported (`distance` returns `NAN`, `query` returns `{}`, `query_object` skips them):
`ConvexPolygonShape3D`, `ConcavePolygonShape3D`, `HeightMapShape3D`,
`SeparationRayShape3D`, `ConcavePolygonShape2D`, `SeparationRayShape2D`.
`ConvexPolygonShape3D` only stores points, and Godot does not expose its faces to scripts,
so supporting it means computing a convex hull. It is the first candidate for a later
version.

The torus lies in its local XZ plane around the Y axis, like `TorusMesh`.
`major_radius` is the distance from the center to the middle of the tube and
`minor_radius` the radius of the tube. For a `TorusMesh`:
`major = (inner_radius + outer_radius) / 2`, `minor = (outer_radius - inner_radius) / 2`.

## Example: gravity towards any shape

This exact script is part of the tests (`test/gravity_ball.gd`): a ball dropped next to a
tilted capsule planet comes to rest on the closest surface point.

![The 3D demo: balls falling towards the closest surface of a capsule, a torus and a box](media/screenshot_3d.png)

```gdscript
extends RigidBody3D

@export var planet: CollisionObject3D  # any body or area with supported shapes
@export var strength := 9.8

func _ready() -> void:
	gravity_scale = 0.0  # don't add the project's default gravity

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var hit := ShapeSDF3D.query_object(planet, state.transform.origin)
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	state.apply_central_force(-normal * strength * mass)
```

For a torus planet, which has no physics shape, use
`ShapeSDF3D.torus_query(planet.global_transform, major, minor, state.transform.origin)`.
Its collision still needs a mesh-based shape, such as a `ConcavePolygonShape3D` made
from a `TorusMesh`.

## Example: nearest surface in the world

The add-on has no space-wide query yet. This snippet (also tested) finds the nearest
supported surface within `max_distance`, using the physics engine to find candidates:

```gdscript
func nearest_surface(space: PhysicsDirectSpaceState3D, point: Vector3, max_distance: float) -> Dictionary:
	var sphere := SphereShape3D.new()
	sphere.radius = max_distance
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.transform = Transform3D(Basis(), point)
	var best := {}
	for overlap in space.intersect_shape(params, 32):
		var object := overlap["collider"] as CollisionObject3D
		if object == null:
			continue
		var hit := ShapeSDF3D.query_object(object, point)
		if not hit.is_empty() and (best.is_empty() or float(hit["distance"]) < float(best["distance"])):
			best = hit
	return best
```

Call it from `_physics_process` with `get_world_3d().direct_space_state`. It looks at
32 overlapping shapes at most (a body with several shapes can take several of them) and
skips objects that are not `CollisionObject3D` (such as `GridMap`).

## Demos

Open the repository folder as a Godot project to run them. They are not part of the
add-on.

- `demo/sdf_2d.tscn`: colors every pixel by its signed distance to the five shapes of one
  body (blue inside, orange outside, white outline) and shows `query_object()` for the
  mouse position: the closest point, the normal (green) and the distance.
- `demo/gravity_3d.tscn`: balls fall towards the closest surface of a capsule, a box and a
  torus, colored like the planet that pulls them. Press R to drop them again.

The two pictures in this README are screenshots of these scenes in Godot 4.7.2.

## Transforms

- Translation, rotation and **uniform** scale, also mirrored (like `scale.x = -1` on a
  flipped 2D character): exact. Distances are in world units, so a sphere of radius 1
  scaled by 2 reports distances to radius 2.
- **Non-uniform** scale (or skew in 2D): the sign is right and `point` is on the surface,
  but it may not be the closest point, so `distance` is an approximation. Godot physics
  does not support non-uniform scale on collision shapes either.
- A transform that cannot be inverted (zero scale) gives `NAN` / `{}`.

## Points with no single closest point

At some points every direction is equally close, for example a sphere's center. The
add-on then picks a fixed answer. The distance is always right; the point and normal
are one valid choice, and a tiny change of the input can pick another.

| Where | Normal used |
|---|---|
| Sphere / circle center | 3D: +Y. 2D: `Vector2.UP` (0, -1) |
| On a capsule's or cylinder's axis | +X |
| Box / rectangle: two faces equally close | The first of X, Y, Z |
| Cylinder: side and cap equally close | The side |
| Torus: on the Y axis / on the ring at the tube's center | Ring point on +X / +Y |
| On a segment | `(b - a).orthogonal()` |

## Known limitations

- Not supported shapes are listed above. `query_object` skips them without a warning, so
  an object made only of, say, a `ConcavePolygonShape3D` returns `{}`. Use
  `is_supported()` to check.
- `query_object` on overlapping or touching shapes: outside all of them the distance to
  their union is exact. Inside, it is the depth inside the single deepest shape, which
  can be less than the depth inside the union. This also applies to a non-convex
  `CollisionPolygon2D`, which Godot splits into convex pieces.
- The distance is to the geometric shape. `Shape3D.margin` is not added (Jolt rounds the
  edges of boxes, cylinders and convex shapes by up to that margin), nor are contact
  margins or `safe_margin`.
- `ConvexPolygonShape2D` points must form a convex polygon, as Godot expects; the result
  is wrong for a non-convex point list.
- The torus distance is exact when `minor_radius <= major_radius`.
- Godot's `Vector2` / `Vector3` are 32-bit floats, so expect about 1e-6 relative error.
- Speed, measured by the tests on one Windows PC with the Godot 4.7.2 editor binary
  (a debug build), loop overhead included: about 3 to 4 µs per `distance()` call and 4 to
  5 µs per `query()` call for the 3D primitives; about 3 µs for a 2D circle or rectangle
  and 7 µs for an 8-point 2D polygon. Not measured in a release export.
- Jolt in Godot 4.4 to 4.6 (checked on 4.6.3) puts a `WorldBoundaryShape3D` whose plane
  does not pass through the origin at the mirrored offset, `normal · x = -d` instead of
  `d`. This is an engine bug fixed in Godot 4.7
  ([godotengine/godot#118948](https://github.com/godotengine/godot/pull/118948)). This
  add-on follows the plane as documented, like Godot Physics and Jolt in 4.7, so with
  old Jolt its answer differs from what the bodies collide with.
- Nodes passed to `query_node` / `query_object` must be inside the scene tree.

## Tests

`test/` holds a headless test scene (not part of the add-on) that checks:

- Hand-computed distances, closest points and normals for every shape, also after a
  random move, rotation and uniform (sometimes mirrored) scale.
- 6,600 random points: `|point - p| == |distance|`, `distance(point) == 0`, unit normal
  along `p - point`, normal equal to the finite-difference gradient outside the shape,
  `distance()` equal to `query().distance`.
- The weaker contract for non-uniform scale and 2D skew.
- Godot's own physics: `intersect_point` agrees with the sign just inside and outside
  the surface, and for points outside the shape, spheres / circles of radius
  0.99 × distance miss while 1.01 × distance hit. The depth of points inside is checked by
  the hand-computed cases and the checks above, not against the engine.
- Degenerate points, unsupported shapes, bad input, `query_node` / `query_object`
  (including a non-convex `CollisionPolygon2D`), the two README examples.

Run them on Windows with:

```powershell
.\test\run_tests.ps1 -Godot C:\path\to\Godot_v4.7.2-stable_win64_console.exe
```

Add `-PhysicsEngine "Jolt Physics"` to use Jolt for the 3D checks. The script works on a
copy of the project in `%TEMP%\shape_sdf_tests` and fails if Godot exits with an error,
writes no results or reports a failure.

Tested on Windows 11 with the official Godot 4.2.2, 4.6.3 and 4.7.2 builds: Godot Physics
on all three, Jolt on 4.6.3 and 4.7.2, and with every default-on GDScript warning turned
into an error. Not tested: Linux, macOS, Android, iOS, Web, .NET builds,
double-precision builds and exported (release) projects.

## Credits

- The distance formulas follow Inigo Quilez,
  [Distance functions](https://iquilezles.org/articles/distfunctions/) and
  [2D distance functions](https://iquilezles.org/articles/distfunctions2d/), reworked to
  return the closest point and normal as well.
- The idea and the closest-point approach come from the proposal and its author's
  comments in
  [godot-proposals#5218](https://github.com/godotengine/godot-proposals/issues/5218).

## License

MIT, see [LICENSE](LICENSE).
