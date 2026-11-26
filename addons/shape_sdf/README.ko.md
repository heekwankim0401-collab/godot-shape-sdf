# Shape SDF

점에서 Godot 물리 형상까지의 부호 있는 거리, 표면에서 가장 가까운 점, 그 점의 법선을
2D와 3D에서 구합니다. Godot 4.2 이상. 순수 GDScript라서 켤 플러그인이 없습니다.

1. 이 폴더를 `res://addons/shape_sdf/`에 둡니다(Godot 4.4 이상에서는 `.uid` 파일도 함께
   둡니다).
2. `ShapeSDF3D`나 `ShapeSDF2D`의 정적 함수를 부릅니다.

```gdscript
var hit := ShapeSDF3D.query_node($Planet/CollisionShape3D, global_position)
if not hit.is_empty():
	print(hit.distance)  # 안쪽이면 < 0, 표면이면 0, 바깥이면 > 0
	print(hit.point)     # 표면에서 가장 가까운 점
	print(hit.normal)    # 그 점의 바깥 방향 법선. -normal 쪽이 표면으로 당기는 방향
```

이 밖에 `distance()`, `query()`, `query_object()`(바디나 에어리어에서 가장 가까운 형상),
`is_supported()`, 3D의 `torus_distance()` / `torus_query()`가 있습니다.

지원 형상: 3D는 Sphere, Box, Capsule, Cylinder, WorldBoundary. 2D는 Circle, Rectangle,
Capsule, ConvexPolygon, Segment, WorldBoundary.

전체 문서, 알려진 한계, 예제, 테스트:
https://github.com/heekwankim0401-collab/godot-shape-sdf

거리 공식은 Inigo Quilez의 글(https://iquilezles.org/articles/distfunctions/)을 따랐습니다.

MIT 라이선스(`LICENSE` 참고).
