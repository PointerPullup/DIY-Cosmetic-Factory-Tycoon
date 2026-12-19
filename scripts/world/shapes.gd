class_name Shapes
extends RefCounted
## 기본 도형(상자·원기둥·구·캡슐)으로 3D 모형을 만드는 도우미.
## 외부 에셋 없이 회색 박스 단계의 3D 월드를 만들기 위해 씁니다. 나중에 진짜 모델로 바꿀 때는
## props.gd에서 이 함수 호출 부분만 .glb 모델로 바꾸면 됩니다.

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


static func mat(color: Color, rough: float = 0.85, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(true), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.15 if metal == 0.0 else 0.5
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


static func _add(parent: Node, mesh: Mesh, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "box%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _meshes[key]


static func cyl_mesh(radius: float, height: float, top_radius: float = -1.0, sides: int = 14) -> CylinderMesh:
	var top := radius if top_radius < 0.0 else top_radius
	var key := "cyl%.3f|%.3f|%.3f|%d" % [radius, height, top, sides]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.bottom_radius = radius
		m.top_radius = top
		m.height = height
		m.radial_segments = sides
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]


static func sphere_mesh(radius: float, segments: int = 14) -> SphereMesh:
	var key := "sph%.3f|%d" % [radius, segments]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = segments
		m.rings = maxi(4, segments / 2)
		_meshes[key] = m
	return _meshes[key]


static func capsule_mesh(radius: float, height: float) -> CapsuleMesh:
	var key := "cap%.3f|%.3f" % [radius, height]
	if not _meshes.has(key):
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = height
		m.radial_segments = 12
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]


static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, box_mesh(size), pos, color, rot)


static func cyl(parent: Node, radius: float, height: float, pos: Vector3, color: Color, top_radius: float = -1.0, rot: Vector3 = Vector3.ZERO, sides: int = 14) -> MeshInstance3D:
	return _add(parent, cyl_mesh(radius, height, top_radius, sides), pos, color, rot)


static func cone(parent: Node, radius: float, height: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, cyl_mesh(radius, height, 0.0, 10), pos, color, rot)


static func sphere(parent: Node, radius: float, pos: Vector3, color: Color, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := _add(parent, sphere_mesh(radius), pos, color)
	mi.scale = scl
	return mi


static func capsule(parent: Node, radius: float, height: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, capsule_mesh(radius, height), pos, color, rot)


static func plane(parent: Node, size: Vector2, pos: Vector3, color: Color, rot_y: float = 0.0) -> MeshInstance3D:
	var m := PlaneMesh.new()
	m.size = size
	var mi := _add(parent, m, pos, color, Vector3(0, rot_y, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 부딪히는 상자 (보이지 않음). 위치는 상자 중심.
static func solid(parent: Node, size: Vector3, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees.y = rot_y
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


## 부딪히는 원기둥 (보이지 않음). 위치는 원기둥 중심.
static func solid_cyl(parent: Node, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


## 카메라만 막는 충돌 (2번 층). 플레이어는 지나갈 수 있고, 3인칭 카메라가 지붕·나뭇잎 속으로 들어가지 않게 함.
static func camera_blocker(parent: Node, shape: Shape3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


static func box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


static func sphere_shape(radius: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = radius
	return s


## 보이는 상자 + 충돌
static func wall(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_y: float = 0.0) -> MeshInstance3D:
	solid(parent, size, pos, rot_y)
	return box(parent, size, pos, color, Vector3(0, rot_y, 0))


static func label(parent: Node, text: String, pos: Vector3, font_size: int = 40, billboard: bool = true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = font_size
	l.outline_size = 14
	l.pixel_size = 0.0055
	l.outline_modulate = Color(0.1, 0.06, 0.12, 0.85)
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.double_sided = true
	parent.add_child(l)
	return l


## 같은 모양을 여러 개 뿌릴 때 (풀, 꽃, 나무 잎). 그리기 호출 한 번으로 끝나 가벼움.
static func scatter(parent: Node, mesh: Mesh, color: Color, transforms: Array, shadows: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat(color)
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
