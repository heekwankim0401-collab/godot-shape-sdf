# Shape SDF

[English](README.md)

점에서 Godot 물리 형상까지의 부호 있는 거리, 표면에서 가장 가까운 점, 그 점의 법선을
구합니다. Godot 4.2 이상에서 쓸 수 있고(4.2.2, 4.6.3, 4.7.2에서 시험), 순수 GDScript라서
따로 켤 것이 없습니다.

[godotengine/godot-proposals#5218](https://github.com/godotengine/godot-proposals/issues/5218)
"Provide signed distance functions (SDFs) for physics shapes/colliders"를 애드온으로
만든 것입니다. 이 제안은 2026년에 관심이 적다는 이유로 닫혔고, 그때 Inigo Quilez의 공식으로
쉽게 다시 만들 수 있다는 말이 붙었습니다. 이 애드온이 그 구현이고, Godot 물리 엔진과
맞대어 시험했습니다.

![2D 데모: 다섯 형상의 부호 있는 거리장과 가장 가까운 점, 법선](media/thumbnail.png)

쓸 곳의 예: 캡슐·상자·토러스 모양 물체 주위의 중력이나 자력, 붙거나 순간이동할 가장 가까운
표면 찾기, "이 영역 안으로 얼마나 깊이 들어왔나", 충돌까지 남은 시간(`거리 / 속도`),
충돌체를 상대로 한 레이 마칭.

```gdscript
var hit := ShapeSDF3D.query_node($Planet/CollisionShape3D, global_position)
if not hit.is_empty():
	print(hit.distance)  # 안쪽이면 < 0, 표면이면 0, 바깥이면 > 0
	print(hit.point)     # 표면에서 가장 가까운 점
	print(hit.normal)    # 그 점의 바깥 방향 법선. -normal 쪽이 표면으로 당기는 방향
```

## 설치

1. `addons/shape_sdf` 폴더를 프로젝트의 `addons` 폴더에 복사합니다.
2. 끝입니다. 켤 플러그인이 없습니다. 에디터가 파일을 훑고 나면 `ShapeSDF3D`, `ShapeSDF2D`
   클래스를 바로 쓸 수 있습니다. 에디터가 아직 클래스를 모르면 프로젝트 메뉴의
   **Reload Current Project**(현재 프로젝트 다시 불러오기)를 실행합니다.

### 공식 에셋 배포처에서 설치

Shape SDF는 2026-11-26에 공식 배포처 두 곳에 제출했고, 지금 검토를 기다리고 있습니다. 아래
링크는 승인된 뒤에 열립니다.

- [Godot 에셋 스토어](https://store.godotengine.org/asset/khkhk/shape-sdf/): Godot 4.7 이상
  에디터의 Asset Store 탭에서도 보입니다.
- [Godot 에셋 라이브러리("Shape SDF" 검색)](https://godotengine.org/asset-library/asset?filter=Shape+SDF):
  Godot 4.2~4.6 에디터의 AssetLib 탭에서도 보입니다. 애셋 페이지의 고유 번호는 승인될 때
  정해지므로 지금은 검색 링크를 걸었습니다.

어느 쪽으로 받든 같은 `addons/shape_sdf/` 폴더가 설치되며, 켤 것은 없습니다.

## API

모든 함수는 정적 함수입니다. 위치, 변환, 거리는 모두 같은 공간(보통 전역 공간)의 값입니다.
2D는 `Shape2D`, `Transform2D`, `Vector2`, `CollisionShape2D`, `CollisionObject2D`를 씁니다.

| 함수 | 돌려주는 값 |
|---|---|
| `ShapeSDF3D.distance(shape, shape_xform, point)` | 부호 있는 거리(`float`). 지원하지 않는 형상이면 `NAN`. |
| `ShapeSDF3D.query(shape, shape_xform, point)` | `{distance, point, normal}`. 지원하지 않으면 `{}`. |
| `ShapeSDF3D.query_node(collision_shape, point)` | 노드의 형상과 `global_transform`으로 `query`. 노드는 씬 트리 안에 있어야 합니다. `disabled` 값은 보지 않습니다. |
| `ShapeSDF3D.query_object(collision_object, point)` | 바디나 에어리어의 켜진, 지원되는 형상 중 가장 가까운 것. 키 두 개가 더 붙습니다: `shape`(물리 질의 결과와 같은 형상 번호), `shape_owner`(그 형상을 가진 노드). |
| `ShapeSDF3D.torus_distance(xform, major_radius, minor_radius, point)` | 토러스까지의 부호 있는 거리. |
| `ShapeSDF3D.torus_query(xform, major_radius, minor_radius, point)` | 토러스에 대한 `{distance, point, normal}`. |
| `ShapeSDF3D.is_supported(shape)` | 질의할 수 있는 형상이면 `true`. |
| `ShapeSDF2D.distance / query / query_node / query_object / is_supported` | 2D용 같은 함수(토러스 없음). |

결과 `Dictionary`:

- `distance`(`float`): 형상 안쪽이면 음수, 표면이면 0, 바깥이면 양수.
- `point`(`Vector3` / `Vector2`): 표면에서 가장 가까운 점.
- `normal`(`Vector3` / `Vector2`): `point`에서의 바깥 방향 단위 법선. 형상 바깥에서는
  `point`에서 질의한 점 쪽을 가리킵니다.

`distance()`는 `query().distance`와 똑같은 값을 `Dictionary` 없이 돌려줍니다.

## 지원 형상

| 3D | 2D |
|---|---|
| `SphereShape3D` | `CircleShape2D` |
| `BoxShape3D` | `RectangleShape2D` |
| `CapsuleShape3D` | `CapsuleShape2D` |
| `CylinderShape3D` | `ConvexPolygonShape2D` (점 3개 이상, 넓이가 0이 아님, 감김 방향 무관) |
| `WorldBoundaryShape3D` (평면 아래가 고체) | `SegmentShape2D` (안쪽이 없어서 거리가 음수가 되지 않음) |
| 토러스: `torus_distance` / `torus_query`로 (Godot에는 토러스 형상이 없음) | `WorldBoundaryShape2D` (법선 반대쪽이 고체) |

지원하지 않는 형상(`distance`는 `NAN`, `query`는 `{}`, `query_object`는 건너뜀):
`ConvexPolygonShape3D`, `ConcavePolygonShape3D`, `HeightMapShape3D`,
`SeparationRayShape3D`, `ConcavePolygonShape2D`, `SeparationRayShape2D`.
`ConvexPolygonShape3D`는 점만 저장하고 Godot가 그 면을 스크립트에 내주지 않아서, 지원하려면
볼록 껍질을 직접 계산해야 합니다. 다음 버전의 첫 후보입니다.

토러스는 로컬 XZ 평면에 Y축을 둘러싸고 놓입니다(`TorusMesh`와 같음). `major_radius`는
중심에서 관 가운데까지의 거리, `minor_radius`는 관의 반지름입니다. `TorusMesh`라면
`major = (inner_radius + outer_radius) / 2`, `minor = (outer_radius - inner_radius) / 2`입니다.

## 예제: 어떤 형상으로든 끌어당기는 중력

이 스크립트는 테스트에도 그대로 들어 있습니다(`test/gravity_ball.gd`). 기울어진 캡슐 행성
옆에 떨어뜨린 공이 가장 가까운 표면 점에 내려앉아 멈추는지 확인합니다.

![3D 데모: 공들이 캡슐, 토러스, 상자 중 가장 가까운 표면으로 떨어지는 장면](media/screenshot_3d.png)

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

물리 형상이 없는 토러스 행성이라면
`ShapeSDF3D.torus_query(planet.global_transform, major, minor, state.transform.origin)`을
씁니다. 충돌에는 따로 메시 기반 형상(예: `TorusMesh`로 만든 `ConcavePolygonShape3D`)이
필요합니다.

## 예제: 월드에서 가장 가까운 표면

이 애드온에는 아직 공간 전체를 대상으로 한 질의가 없습니다. 아래 코드(이것도 테스트함)는
물리 엔진으로 후보를 찾은 뒤 `max_distance` 안에서 가장 가까운 지원 형상의 표면을 찾습니다.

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

`_physics_process`에서 `get_world_3d().direct_space_state`를 넘겨 부릅니다. 겹친 형상을
최대 32개까지만 봅니다(형상이 여러 개인 바디는 여러 자리를 차지할 수 있습니다).
`CollisionObject3D`가 아닌 것(`GridMap` 등)은 건너뜁니다.

## 데모

저장소 폴더를 Godot 프로젝트로 열어서 실행합니다. 애드온에는 들어가지 않습니다.

- `demo/sdf_2d.tscn`: 한 바디에 붙은 다섯 형상까지의 부호 있는 거리로 모든 화소를 칠합니다
  (안쪽 파랑, 바깥 주황, 외곽선 흰색). 마우스 위치에 대한 `query_object()` 결과인 가장
  가까운 점, 법선(초록), 거리를 보여 줍니다.
- `demo/gravity_3d.tscn`: 공들이 캡슐, 상자, 토러스 중 가장 가까운 표면으로 떨어지고, 끌어당기는
  행성의 색으로 칠해집니다. R 키를 누르면 다시 떨어뜨립니다.

이 README의 두 그림은 Godot 4.7.2에서 찍은 이 씬들의 화면입니다.

## 변환

- 이동, 회전, **균일** 스케일(좌우 반전 포함, 예: 뒤집은 2D 캐릭터의 `scale.x = -1`):
  정확합니다. 거리는 월드 단위라서, 반지름 1인 구를 2배로 키우면 반지름 2 기준의 거리가
  나옵니다.
- **비균일** 스케일(2D는 기울임 포함): 부호는 맞고 `point`는 표면 위에 있지만, 가장 가까운
  점이라는 보장은 없으므로 `distance`는 근삿값입니다. Godot 물리도 충돌 형상의 비균일
  스케일을 지원하지 않습니다.
- 역변환이 없는 변환(스케일 0)은 `NAN` / `{}`를 돌려줍니다.

## 가장 가까운 점이 하나로 정해지지 않는 점

구의 중심처럼 모든 방향이 똑같이 가까운 점에서는 정해진 답을 고릅니다. 거리는 항상 맞고,
점과 법선은 맞는 답 가운데 하나입니다. 입력이 아주 조금만 달라져도 다른 답이 골라질 수
있습니다.

| 위치 | 쓰는 법선 |
|---|---|
| 구 / 원의 중심 | 3D: +Y. 2D: `Vector2.UP` (0, -1) |
| 캡슐이나 원기둥의 축 위 | +X |
| 상자 / 직사각형: 두 면이 똑같이 가까움 | X, Y, Z 중 앞의 것 |
| 원기둥: 옆면과 뚜껑이 똑같이 가까움 | 옆면 |
| 토러스: Y축 위 / 관 중심의 고리 위 | +X 쪽 고리 점 / +Y |
| 선분 위 | `(b - a).orthogonal()` |

## 알려진 한계

- 지원하지 않는 형상은 위에 적었습니다. `query_object`는 이런 형상을 경고 없이 건너뛰므로,
  예를 들어 `ConcavePolygonShape3D`만 가진 물체는 `{}`를 돌려줍니다. `is_supported()`로
  확인할 수 있습니다.
- 겹치거나 맞닿은 형상에 대한 `query_object`: 모든 형상 바깥에서는 합집합까지의 거리가
  정확합니다. 안쪽에서는 가장 깊은 형상 하나 안에서의 깊이라서, 합집합 안에서의 실제
  깊이보다 작을 수 있습니다. Godot가 볼록 조각으로 나누는 오목한 `CollisionPolygon2D`도
  마찬가지입니다.
- 거리는 기하학적 형상까지의 거리입니다. `Shape3D.margin`(Jolt는 상자·원기둥·볼록 형상의
  모서리를 이 값만큼 둥글게 만듭니다), 접촉 여유, `safe_margin`은 더하지 않습니다.
- `ConvexPolygonShape2D`의 점들은 Godot가 기대하는 대로 볼록 다각형이어야 합니다. 오목한
  점 목록이면 결과가 틀립니다.
- 토러스 거리는 `minor_radius <= major_radius`일 때 정확합니다.
- Godot의 `Vector2` / `Vector3`는 32비트 실수라서 상대 오차가 1e-6 정도 있습니다.
- 속도(이 PC의 Windows, Godot 4.7.2 에디터 실행 파일(디버그 빌드), 반복문 비용 포함,
  테스트가 잰 값): 3D 기본 형상은 `distance()` 한 번에 약 3~4µs, `query()` 한 번에 약
  4~5µs입니다. 2D 원·직사각형은 약 3µs, 점 8개짜리 2D 다각형은 약 7µs입니다. 릴리스로
  내보낸 프로젝트에서는 재지 않았습니다.
- Godot 4.4~4.6의 Jolt(4.6.3에서 확인)는 원점을 지나지 않는 `WorldBoundaryShape3D` 평면을
  `normal · x = d` 대신 `normal · x = -d` 자리에 둡니다. Godot 4.7에서 고쳐진 엔진 버그입니다
  ([godotengine/godot#118948](https://github.com/godotengine/godot/pull/118948)). 이 애드온은
  문서대로의 평면을 따르므로(Godot Physics, 4.7의 Jolt와 같음), 예전 Jolt에서는 실제로
  부딪히는 위치와 답이 다릅니다.
- `query_node` / `query_object`에 넘기는 노드는 씬 트리 안에 있어야 합니다.

## 테스트

`test/`에는 헤드리스로 도는 테스트 씬이 있습니다(애드온에는 들어가지 않음). 확인하는 것:

- 모든 형상에 대해 손으로 계산한 거리, 가장 가까운 점, 법선. 무작위 이동·회전·균일 스케일
  (때로는 좌우 반전)을 준 뒤에도 확인합니다.
- 무작위 점 6,600개: `|point - p| == |distance|`, `distance(point) == 0`, `p - point` 방향의
  단위 법선, 형상 바깥에서 법선과 유한차분 기울기가 같음, `distance()`와 `query().distance`가
  같음.
- 비균일 스케일과 2D 기울임에서의 약한 약속.
- Godot 자체 물리: 표면 바로 안쪽·바깥쪽 점에서 `intersect_point`가 부호와 맞는지, 형상
  바깥의 점에서 반지름이 거리의 0.99배인 구·원은 닿지 않고 1.01배는 닿는지. 안쪽 점의
  깊이는 손 계산 값과 위의 검사로 확인하며, 엔진과는 맞대어 보지 않습니다.
- 퇴화 점, 지원하지 않는 형상, 잘못된 입력, `query_node` / `query_object`(오목한
  `CollisionPolygon2D` 포함), README의 두 예제.

Windows에서 이렇게 실행합니다.

```powershell
.\test\run_tests.ps1 -Godot C:\path\to\Godot_v4.7.2-stable_win64_console.exe
```

`-PhysicsEngine "Jolt Physics"`를 붙이면 3D 검사를 Jolt로 합니다. 스크립트는
`%TEMP%\shape_sdf_tests`에 프로젝트를 복사해서 돌리며, Godot가 오류로 끝나거나 결과를 쓰지
않거나 실패를 보고하면 실패로 끝납니다.

Windows 11에서 공식 Godot 4.2.2, 4.6.3, 4.7.2로 시험했습니다. 세 버전 모두 Godot Physics로,
4.6.3과 4.7.2는 Jolt로도 돌렸고, 기본으로 켜진 GDScript 경고를 모두 오류로 바꾼 상태로도
돌렸습니다. 시험하지 않은 것: Linux, macOS, Android, iOS, 웹, .NET 빌드, 배정밀도 빌드,
내보낸(릴리스) 프로젝트.

## 출처

- 거리 공식은 Inigo Quilez의
  [Distance functions](https://iquilezles.org/articles/distfunctions/)와
  [2D distance functions](https://iquilezles.org/articles/distfunctions2d/)를 따르고,
  가장 가까운 점과 법선도 돌려주도록 고쳐 썼습니다.
- 아이디어와 "가장 가까운 점부터 구하는" 방식은
  [godot-proposals#5218](https://github.com/godotengine/godot-proposals/issues/5218)의
  제안과 작성자 댓글에서 왔습니다.

## 라이선스

MIT. [LICENSE](LICENSE)를 보세요.
