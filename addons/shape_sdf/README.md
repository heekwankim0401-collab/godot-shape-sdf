# Shape SDF

Signed distance, closest surface point and surface normal from a point to a Godot
physics shape, in 2D and 3D. Godot 4.2 or later. Plain GDScript: there is no plugin to
enable.

1. Keep this folder at `res://addons/shape_sdf/` (on Godot 4.4 and later, keep the
   `.uid` files too).
2. Call the static functions of `ShapeSDF3D` or `ShapeSDF2D`:

```gdscript
var hit := ShapeSDF3D.query_node($Planet/CollisionShape3D, global_position)
if not hit.is_empty():
	print(hit.distance)  # < 0 inside, 0 on the surface, > 0 outside
	print(hit.point)     # closest point on the surface
	print(hit.normal)    # outward surface normal there; -normal pulls towards the surface
```

Also: `distance()`, `query()`, `query_object()` (nearest shape of a body or area),
`is_supported()`, and `torus_distance()` / `torus_query()` in 3D.

Supported: Sphere, Box, Capsule, Cylinder and WorldBoundary shapes in 3D; Circle,
Rectangle, Capsule, ConvexPolygon, Segment and WorldBoundary shapes in 2D.

Full documentation, known limitations, examples and tests:
https://github.com/heekwankim0401-collab/godot-shape-sdf

Distance formulas after Inigo Quilez, https://iquilezles.org/articles/distfunctions/

MIT License (see `LICENSE`).
