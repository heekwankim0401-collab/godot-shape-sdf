# 에셋 등록 준비

Shape SDF를 Godot 공식 에셋 배포처 두 곳에 올릴 때 넣을 값과 순서입니다. 두 곳 모두 이름과
설명을 영어로 쓰라고 정해 두었으므로, 양식에 넣을 값은 영어이고 설명은 한국어로 적었습니다.

## 제출 상태 (2026-11-26)

| 배포처 | 상태 | 관리 주소 |
| --- | --- | --- |
| 예전 에셋 라이브러리 | 제출함, 모더레이터 검토 대기(번호 25124) | https://godotengine.org/asset-library/asset/edit/25124 |
| 새 에셋 스토어(베타) | 검토 요청함, 상태 "Pending"(버전 1.0.0은 "Pending Approval") | https://store.godotengine.org/asset/khkhk/shape-sdf/manage/ |

예전 라이브러리에는 아래 표의 값 그대로 제출했습니다. Download Commit은
`675bd25c3e4b6cd795c95071516fe490ff33fbe2`이고, 사이트가 계산한 다운로드 주소는
`https://github.com/heekwankim0401-collab/godot-shape-sdf/archive/675bd25c3e4b6cd795c95071516fe490ff33fbe2.zip`입니다.
이 zip에 `addons/shape_sdf/` 파일 7개만 들어 있는 것을 확인했습니다. 승인되기 전에는 검색에
나오지 않으며, 결과는 에셋 라이브러리의 Feed에서 확인합니다.

스토어에는 같은 날 사용자 Chrome(Godot 계정)에서 아래 값으로 올리고 검토를 요청했습니다.
퍼블리셔 `KHKHK`, 애셋 슬러그 `shape-sdf`, 버전 `1.0.0`(안정판, 최소 Godot 4.2, 최대 없음,
`dist/shape_sdf-1.0.0.zip` 10,168바이트, 커밋 675bd25의 애드온과 같은 내용). 계획과 달라진 점은
두 가지입니다.

- 태그: `Physics`, `Math`, `GDScript`, `3D`, `2D` 다섯 개. `Gravity`는 추천 목록에 기존 태그로
  나오지 않고 새 태그로 들어가서 뺐습니다.
- Media: `screenshot_3d.webp`와 함께 `thumbnail.webp`(2D 화면)도 올려서 두 장입니다. Media 칸은
  파일을 한 번에 하나만 받으므로, 한 장씩 올리고 그때마다 Save를 눌러야 합니다.

## 어디에 올리나

| 배포처 | 주소 | 어느 에디터에서 보이나 | 올리는 방식 |
| --- | --- | --- | --- |
| 예전 에셋 라이브러리 | https://godotengine.org/asset-library | Godot 4.0~4.6 에디터의 AssetLib 탭 | GitHub 저장소의 커밋 해시를 적음 |
| 새 에셋 스토어(베타) | https://store.godotengine.org | Godot 4.7 이상 에디터의 Asset Store 탭 | zip 파일을 직접 올림 |

애드온은 Godot 4.2 이상을 지원합니다(4.2.2, 4.6.3, 4.7.2에서 테스트). 그래서 두 곳 모두에
올리는 것을 권합니다. 예전 라이브러리에 4.2로 등록하면 4.3~4.6 에디터에서도 보입니다.

## 올리기 전에 할 일

1. 이 준비 작업을 커밋하고 GitHub에 푸시합니다. 아이콘과 미리보기 주소(raw.githubusercontent.com)는
   푸시한 뒤에야 열립니다.
2. 푸시한 커밋의 전체 해시를 확인합니다. 예전 라이브러리의 Download Commit 칸에 넣습니다.

   ```powershell
   git rev-parse HEAD
   ```

3. 스토어에 올릴 zip을 만듭니다. `.gitattributes` 설정 때문에 zip에는 `addons/shape_sdf/`만
   들어갑니다(테스트, 데모, 문서, 이미지는 빠짐). `dist` 폴더는 git에 올리지 않으므로 먼저
   만듭니다.

   ```powershell
   New-Item -ItemType Directory -Force dist
   ```

   ```powershell
   git archive --format=zip -o dist/shape_sdf-1.0.0.zip HEAD
   ```

   zip에 들어가는 파일은 7개입니다: `LICENSE`, `README.md`, `README.ko.md`,
   `shape_sdf_2d.gd`, `shape_sdf_3d.gd`와 두 `.uid` 파일. 크기는 10KB 안팎입니다.

## 예전 에셋 라이브러리에 넣을 값

godotengine.org/asset-library에 로그인한 뒤 Submit Asset에서 입력합니다.

| 칸 | 넣을 값 |
| --- | --- |
| Asset Name | `Shape SDF` |
| Description | 아래 "설명" |
| Category | `Scripts` |
| License | `MIT` |
| Repository host | `GitHub` |
| Repository URL | `https://github.com/heekwankim0401-collab/godot-shape-sdf` |
| Issues URL | 비움. 사이트가 `.../godot-shape-sdf/issues`로 자동으로 채움 |
| Minimum Godot version | `4.2` |
| Asset Version | `1.0.0` |
| Download Commit | 푸시한 커밋의 전체 해시(40자) |
| Icon URL | `https://raw.githubusercontent.com/heekwankim0401-collab/godot-shape-sdf/main/media/icon.png` |
| Preview 1 (Image, 썸네일도 같은 주소) | `https://raw.githubusercontent.com/heekwankim0401-collab/godot-shape-sdf/main/media/thumbnail.png` |
| Preview 2 (Image, 썸네일도 같은 주소) | `https://raw.githubusercontent.com/heekwankim0401-collab/godot-shape-sdf/main/media/screenshot_3d.png` |

- 아이콘은 256×256 PNG입니다. 규칙은 정사각형, 128×128 이상입니다.
- 분류는 `Scripts`를 권합니다. 편집기 기능 없이 정적 함수만 있는 GDScript 라이브러리이고,
  비슷한 수학·물리 보조 라이브러리(Math Extensions, BZ Physics Helper)가 Scripts에 있습니다.
  중력 쪽을 강조하려면 `3D Tools`도 가능합니다(Custom Gravity가 이 분류).
- 사이트가 계산하는 다운로드 주소는 `.../archive/<커밋 해시>.zip`입니다. 제출한 뒤 이 zip에
  `addons/shape_sdf/`만 들어 있는지 확인합니다.
- 이 애드온에는 `plugin.cfg`가 없습니다(켤 플러그인이 없음). 에셋 라이브러리는 `plugin.cfg`를
  요구하지 않고, 설치하면 `addons/shape_sdf/` 폴더가 그대로 복사됩니다.

## 새 에셋 스토어에 넣을 값

store.godotengine.org의 Upload Asset에서 시작합니다. Godot Account(sso.godotengine.org)
로그인이 필요합니다.

### 1단계: 애셋 만들기

| 칸 | 넣을 값 |
| --- | --- |
| Publisher | 기존 퍼블리셔 `KHKHK`(URL 슬러그 `khkhk`) |
| Asset Name | `Shape SDF` |
| Asset URL Slug | `shape-sdf` |
| Terms of Service 동의 | 사용자가 직접 확인하고 체크 |

퍼블리셔와 애셋의 URL 슬러그는 나중에 바꿀 수 없습니다. Continue를 누르면 초안(Draft)이
만들어지고, 아직 공개되지 않습니다.

### 2단계: Settings 탭

| 칸 | 넣을 값 |
| --- | --- |
| Asset Summary | `Signed distance, closest surface point and normal from a point to 2D and 3D physics shapes.`(91자) |
| Detailed Description | 아래 "설명" |
| Tags | `Physics`, `Math`, `GDScript`, `3D`, `2D`(추천 목록에서 클릭해 넣음) |
| Type | `Addon (tools, assets, etc...)` |
| License | `MIT` |
| Source Code URL | `https://github.com/heekwankim0401-collab/godot-shape-sdf` |
| Documentation URL | `https://github.com/heekwankim0401-collab/godot-shape-sdf#readme` |
| This asset uses AI generated assets and/or code | 체크 |
| AI Usage Explanation | 아래 "AI 사용 공개" |

태그는 스토어에 이미 있는 것만 고를 수 있습니다. 위 후보 중 추천 목록에 뜨지 않는 것은
빼고, 애셋 이름(`SDF` 등)은 태그로 쓰지 않습니다.

### 3단계: Media 탭

| 칸 | 올릴 파일 |
| --- | --- |
| Store Thumbnail | `media/thumbnail.webp`(1280×720, 97KB) |
| Featured Image | 비움(썸네일이 대신 쓰임) |
| Media | `media/screenshot_3d.webp`(54KB), `media/thumbnail.webp`(97KB). 둘 다 1280×720 |

- 스토어 이미지는 16:9, 1280×720 이상, 600KB 이하여야 합니다. `media/thumbnail.png`는
  747KB라서 스토어에는 같은 화면의 WebP를 씁니다.
- 두 장 모두 이 저장소의 데모 씬을 Godot 4.7.2에서 `--resolution 1280x720`으로 실행해 찍은
  실제 화면입니다. `thumbnail`은 `demo/sdf_2d.tscn`(2D 거리장과 가장 가까운 점·법선),
  `screenshot_3d`는 `demo/gravity_3d.tscn`(공이 가장 가까운 표면으로 떨어지는 장면)입니다.
- 아이콘(`media/icon.png`)도 2D 데모 스크립트가 `ShapeSDF2D.distance()`로 그린 거리장입니다.

### 4단계: Versions 탭

| 칸 | 넣을 값 |
| --- | --- |
| Version Name | `1.0.0` |
| Version Changelog | `First release.` |
| Stable | 체크 |
| Minimum Required Godot Version | `Godot 4.2` |
| Maximum Compatible Godot Version | `None` |
| Additional Information | 비움 |
| File | `dist/shape_sdf-1.0.0.zip` |

Submit Version을 누르면 버전이 올라가고 "Pending Approval"로 표시됩니다.

### 5단계: Overview 탭

공개 조건(썸네일, 요약, 설명, 태그 1개 이상, 라이선스)이 모두 체크된 것을 확인한 뒤
**Publish (submit for review)**를 누릅니다. 팀원이 검토한 뒤에 공개됩니다.

### 앞의 두 애드온을 올리며 알게 된 주의점

- AI Usage Explanation은 256자까지만 들어갑니다. 넘으면 저장할 때 오류가 나고, 그때 입력한
  태그가 사라집니다. 아래 문장은 213자입니다.
- 태그 입력칸에서 Enter를 누르면 태그가 추가되지 않고 Settings 양식 전체가 저장될 때가
  있습니다. 태그를 입력한 뒤 아래에 뜨는 추천 태그를 클릭해서 넣습니다. 추천 목록이 뜨지 않으면
  페이지를 새로 엽니다.
- 스토어 가이드라인은 zip에서 `.gitignore`, `.gitattributes` 같은 불필요한 파일을 빼고, 스크립트
  경고를 없애라고 권합니다. 이 애드온의 zip과 스크립트는 둘 다 지킵니다(기본으로 켜진 GDScript
  경고를 오류로 바꿔도 4.2.2, 4.6.3, 4.7.2에서 통과).

## 설명 (영어, 두 곳 공통)

예전 라이브러리 양식은 마크다운을 지원하지 않으므로 그대로 붙여 넣습니다.

```text
Shape SDF answers "how far is this point from that collision shape?" It returns the signed distance (negative inside), the closest point on the surface and the outward surface normal, for Godot's own physics shapes in 2D and 3D.

Use it for gravity or magnet forces around capsule, box or torus shaped planets, to find the nearest surface to snap or teleport to, to measure how deep something is inside an area, for time to impact, or for ray marching against colliders.

It is plain GDScript with static functions in ShapeSDF3D and ShapeSDF2D, so there is nothing to enable. Query a shape with a transform, a CollisionShape node, or every shape of a body or area at once. Supported: Sphere, Box, Capsule, Cylinder and WorldBoundary shapes and tori in 3D; Circle, Rectangle, Capsule, ConvexPolygon, Segment and WorldBoundary shapes in 2D. ConvexPolygonShape3D, concave and heightmap shapes are not supported yet.

This add-on implements godot-proposals#5218. The distance formulas follow Inigo Quilez's distance functions. It was tested in Godot 4.2.2, 4.6.3 and 4.7.2 (also with Jolt in 4.6.3 and 4.7.2), including checks against the physics engine's own queries. Documentation, known limitations, demos and a Korean version are in the repository.
```

## AI 사용 공개 (영어, 스토어용)

스토어는 AI로 만든 부분과 AI를 쓴 방식을 밝히라고 요구합니다. 칸이 256자까지만 받으므로
213자로 맞췄습니다.

```text
Made with an AI coding assistant (Claude by Anthropic): it wrote the add-on code, tests, demos and docs; the images are screenshots of those demos. Tested in real Godot 4.2.2, 4.6.3 and 4.7.2 with automated tests.
```

## 새 버전을 낼 때

1. 바뀐 내용을 커밋하고 GitHub에 푸시합니다. `plugin.cfg`가 없으므로 버전 번호는 아래 양식에만
   적습니다.
2. 예전 라이브러리: 내 애셋의 Edit에서 Asset Version과 Download Commit을 새 값으로 바꿉니다.
3. 새 스토어: 새 버전의 zip을 만든 뒤 Versions 탭의 "Upload A New Version"에서 버전 이름,
   변경 내용, 최소 Godot 버전, zip을 넣고 Submit Version을 누릅니다.
