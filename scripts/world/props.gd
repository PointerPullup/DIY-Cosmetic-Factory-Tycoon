class_name Props
extends RefCounted
## 월드에 놓이는 모든 모형(재료, 설비, 사람, 나무)을 기본 도형으로 만듭니다.
## 앞쪽은 -Z 방향(Godot 기본)이 아니라, 설비는 +Z 쪽이 정면이 되게 만들고 배치할 때 돌립니다.

const WOOD := Color(0.64, 0.45, 0.29)
const WOOD_DARK := Color(0.42, 0.28, 0.18)
const WOOD_LIGHT := Color(0.82, 0.66, 0.46)
const LEAF := Color(0.38, 0.64, 0.32)
const LEAF_DARK := Color(0.2, 0.45, 0.26)
const STEM := Color(0.3, 0.55, 0.25)
const STONE := Color(0.62, 0.62, 0.6)
const GLASS := Color(0.7, 0.88, 0.95, 0.45)
const CLOTH_WHITE := Color(0.97, 0.95, 0.92)
const PINK := Color(0.95, 0.58, 0.68)
## 설비 단계별 금속 부분 색: 1단계 나무, 2단계 쇠, 3단계 놋쇠
const LEVEL_COLORS := [Color(0.5, 0.34, 0.22), Color(0.55, 0.58, 0.62), Color(0.88, 0.7, 0.3)]


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


# ---------------------------------------------------------------- 재료 (채집 지점)

## 채집 지점 모양. "Yield" 노드는 남은 채집 횟수에 따라 작아짐.
static func material_look(id: String, seed_value: int) -> Node3D:
	var root := Node3D.new()
	var y := Node3D.new()
	y.name = "Yield"
	var r := _rng(seed_value)
	match id:
		"mat_lavender":
			Shapes.sphere(root, 0.55, Vector3(0, 0.1, 0), LEAF_DARK, Vector3(1.3, 0.45, 1.3))
			root.add_child(y)
			for i in 14:
				var a := r.randf() * TAU
				var d := r.randf_range(0.0, 0.62)
				var p := Vector3(cos(a) * d, 0.0, sin(a) * d)
				var h := r.randf_range(0.45, 0.7)
				Shapes.cyl(y, 0.015, h, p + Vector3(0, h * 0.5, 0), STEM, -1.0, Vector3(r.randf_range(-8, 8), 0, r.randf_range(-8, 8)), 5)
				Shapes.capsule(y, 0.045, 0.22, p + Vector3(0, h + 0.06, 0), Color(0.6, 0.45, 0.85))
		"mat_chamomile":
			Shapes.sphere(root, 0.5, Vector3(0, 0.05, 0), LEAF, Vector3(1.4, 0.35, 1.4))
			root.add_child(y)
			for i in 12:
				var a := r.randf() * TAU
				var d := r.randf_range(0.0, 0.6)
				var p := Vector3(cos(a) * d, 0.0, sin(a) * d)
				var h := r.randf_range(0.25, 0.45)
				Shapes.cyl(y, 0.012, h, p + Vector3(0, h * 0.5, 0), STEM, -1.0, Vector3.ZERO, 5)
				Shapes.sphere(y, 0.08, p + Vector3(0, h, 0), CLOTH_WHITE, Vector3(1, 0.3, 1))
				Shapes.sphere(y, 0.035, p + Vector3(0, h + 0.02, 0), Color(1.0, 0.82, 0.2))
		"mat_camellia_seed":
			Shapes.cyl(root, 0.16, 1.7, Vector3(0, 0.85, 0), WOOD_DARK, 0.11)
			Shapes.solid_cyl(root, 0.25, 2.0, Vector3(0, 1.0, 0))
			Shapes.sphere(root, 1.05, Vector3(0, 2.2, 0), LEAF_DARK, Vector3(1, 0.85, 1))
			Shapes.camera_blocker(root, Shapes.sphere_shape(1.2), Vector3(0, 2.2, 0))
			Shapes.sphere(root, 0.7, Vector3(0.6, 2.0, 0.3), LEAF_DARK)
			Shapes.sphere(root, 0.65, Vector3(-0.55, 2.1, -0.3), Color(0.17, 0.4, 0.22))
			root.add_child(y)
			for i in 12:
				var a := r.randf() * TAU
				var e := r.randf_range(-0.2, 0.9)
				var p := Vector3(cos(a) * cos(e), sin(e) * 0.85, sin(a) * cos(e)) * 1.02 + Vector3(0, 2.2, 0)
				Shapes.sphere(y, 0.11, p, Color(0.88, 0.18, 0.3))
			for i in 6:
				var a := r.randf() * TAU
				Shapes.sphere(y, 0.08, Vector3(cos(a) * 0.8, 1.45, sin(a) * 0.8), Color(0.45, 0.3, 0.18))
		"mat_honeycomb":
			# 벌통 (벌을 해치지 않고 남는 벌집만 얻음)
			for lx in [-0.25, 0.25]:
				for lz in [-0.2, 0.2]:
					Shapes.box(root, Vector3(0.06, 0.45, 0.06), Vector3(lx, 0.22, lz), WOOD_DARK)
			Shapes.box(root, Vector3(0.7, 0.38, 0.55), Vector3(0, 0.62, 0), WOOD_LIGHT)
			Shapes.box(root, Vector3(0.72, 0.05, 0.57), Vector3(0, 0.82, 0), WOOD)
			Shapes.box(root, Vector3(0.7, 0.34, 0.55), Vector3(0, 1.0, 0), Color(0.95, 0.82, 0.55))
			Shapes.box(root, Vector3(0.82, 0.08, 0.68), Vector3(0, 1.21, 0), Color(0.75, 0.35, 0.3))
			Shapes.box(root, Vector3(0.18, 0.05, 0.04), Vector3(0, 0.5, 0.29), Color(0.15, 0.1, 0.05))
			Shapes.solid(root, Vector3(0.8, 1.3, 0.65), Vector3(0, 0.65, 0))
			root.add_child(y)
			for i in 3:
				Shapes.cyl(y, 0.12, 0.1, Vector3(-0.2 + i * 0.2, 1.3 + i * 0.02, 0), Color(1.0, 0.72, 0.15), -1.0, Vector3(90, 0, 0), 6)
			var bees := Node3D.new()
			bees.name = "Bees"
			bees.position = Vector3(0, 1.1, 0)
			root.add_child(bees)
			for i in 4:
				var b := Node3D.new()
				b.position = Vector3(cos(i * 1.6) * 0.7, 0.2 + 0.15 * i, sin(i * 1.6) * 0.7)
				bees.add_child(b)
				Shapes.sphere(b, 0.05, Vector3.ZERO, Color(1.0, 0.8, 0.1), Vector3(1.3, 1, 1))
				Shapes.sphere(b, 0.035, Vector3(0, 0.04, 0), Color(1, 1, 1, 0.7), Vector3(1, 0.3, 1.6))
		"mat_clay":
			Shapes.sphere(root, 0.8, Vector3(0, -0.15, 0), Color(0.55, 0.42, 0.32), Vector3(1.4, 0.55, 1.1))
			root.add_child(y)
			Shapes.sphere(y, 0.5, Vector3(0.2, 0.15, 0.1), Color(0.72, 0.5, 0.38), Vector3(1.2, 0.6, 1.0))
			Shapes.sphere(y, 0.35, Vector3(-0.4, 0.1, -0.2), Color(0.78, 0.56, 0.42), Vector3(1, 0.55, 1))
			# 곡괭이
			Shapes.cyl(root, 0.03, 0.9, Vector3(0.75, 0.45, 0.3), WOOD, -1.0, Vector3(0, 0, 25))
			Shapes.box(root, Vector3(0.5, 0.06, 0.06), Vector3(0.95, 0.85, 0.3), Color(0.5, 0.5, 0.55), Vector3(0, 0, 25))
		"mat_aloe":
			Shapes.sphere(root, 0.35, Vector3(0, 0.0, 0), Color(0.5, 0.4, 0.3), Vector3(1.4, 0.3, 1.4))
			root.add_child(y)
			for i in 10:
				var a := TAU * i / 10.0 + r.randf_range(-0.2, 0.2)
				var tilt := r.randf_range(25, 45)
				var leaf := Shapes.cyl(y, 0.07, 0.75, Vector3.ZERO, Color(0.45, 0.68, 0.5), 0.0, Vector3.ZERO, 6)
				leaf.scale = Vector3(1, 1, 0.45)
				var t := Transform3D.IDENTITY
				t = t.rotated(Vector3.RIGHT, deg_to_rad(tilt))
				t = t.rotated(Vector3.UP, a)
				t.origin = Vector3(0, 0.05, 0) + t.basis.y * 0.37
				leaf.transform = Transform3D(t.basis.scaled(Vector3(1, 1, 0.45)), t.origin)
		"mat_sunflower_seed":
			root.add_child(y)
			for i in 3:
				var p := Vector3(r.randf_range(-0.45, 0.45), 0, r.randf_range(-0.45, 0.45))
				var h := r.randf_range(1.5, 2.0)
				Shapes.cyl(root, 0.04, h, p + Vector3(0, h * 0.5, 0), STEM, 0.03)
				Shapes.box(root, Vector3(0.35, 0.02, 0.16), p + Vector3(0.15, h * 0.45, 0), LEAF, Vector3(0, 20, -20))
				Shapes.box(root, Vector3(0.35, 0.02, 0.16), p + Vector3(-0.15, h * 0.6, 0), LEAF, Vector3(0, -30, 20))
				var head := Node3D.new()
				head.position = p + Vector3(0, h + 0.05, 0)
				head.rotation_degrees = Vector3(70, r.randf_range(-40, 40) + 180, 0)
				y.add_child(head)
				Shapes.cyl(head, 0.32, 0.04, Vector3.ZERO, Color(1.0, 0.8, 0.12), -1.0, Vector3.ZERO, 16)
				Shapes.cyl(head, 0.17, 0.07, Vector3(0, 0.01, 0), Color(0.35, 0.22, 0.1), -1.0, Vector3.ZERO, 14)
		"mat_spring_water":
			var pond := Shapes.cyl(root, 1.7, 0.06, Vector3(0, 0.03, 0), Color(0.35, 0.65, 0.85, 0.85), -1.0, Vector3.ZERO, 24)
			pond.material_override = Shapes.mat(Color(0.35, 0.65, 0.85, 0.85), 0.05, 0.0, 0.15)
			for i in 14:
				var a := TAU * i / 14.0
				Shapes.sphere(root, r.randf_range(0.18, 0.3), Vector3(cos(a) * 1.85, 0.05, sin(a) * 1.85), STONE, Vector3(1.2, 0.6, 1))
			# 작은 바위 샘
			Shapes.sphere(root, 0.5, Vector3(0, 0.2, -1.4), Color(0.55, 0.55, 0.55), Vector3(1.3, 1.1, 1))
			Shapes.solid(root, Vector3(1.0, 1.0, 0.8), Vector3(0, 0.4, -1.4))
			root.add_child(y)
			Shapes.cyl(y, 0.05, 0.5, Vector3(0, 0.4, -0.95), Color(0.6, 0.85, 1.0, 0.7), -1.0, Vector3(-30, 0, 0), 6)
			Shapes.sphere(y, 0.25, Vector3(0, 0.07, -0.6), Color(0.85, 0.95, 1.0, 0.6), Vector3(1.5, 0.2, 1.5))
		_:
			root.add_child(y)
			Shapes.box(y, Vector3(0.5, 0.5, 0.5), Vector3(0, 0.25, 0), Color.MAGENTA)
	return root


static func label_height_for_material(id: String) -> float:
	match id:
		"mat_camellia_seed": return 3.6
		"mat_sunflower_seed": return 2.6
		"mat_honeycomb": return 2.0
		"mat_spring_water": return 1.6
	return 1.4


static func reach_for_material(id: String) -> float:
	match id:
		"mat_spring_water": return 3.2
		"mat_camellia_seed": return 2.4
	return 2.0


# ---------------------------------------------------------------- 설비

## 설비 모양. 정면은 +Z. 단계에 따라 색이 바뀌는 부분은 meta "accents"에 담음.
static func station_look(kind: String, process: String) -> Node3D:
	var root := Node3D.new()
	var accents: Array = []
	match kind:
		"process":
			match process:
				"압착":
					Shapes.box(root, Vector3(1.3, 0.75, 0.8), Vector3(0, 0.375, 0), WOOD)
					Shapes.box(root, Vector3(1.0, 0.08, 0.6), Vector3(0, 0.79, 0), WOOD_DARK)
					for x in [-0.55, 0.55]:
						accents.append(Shapes.box(root, Vector3(0.12, 1.4, 0.12), Vector3(x, 1.45, 0), LEVEL_COLORS[0]))
					accents.append(Shapes.box(root, Vector3(1.25, 0.16, 0.16), Vector3(0, 2.15, 0), LEVEL_COLORS[0]))
					accents.append(Shapes.cyl(root, 0.06, 1.1, Vector3(0, 1.55, 0), LEVEL_COLORS[0]))
					Shapes.cyl(root, 0.3, 0.1, Vector3(0, 1.05, 0), WOOD_LIGHT)
					var wheel := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = 0.22
					tm.outer_radius = 0.28
					wheel.mesh = tm
					wheel.material_override = Shapes.mat(Color(0.3, 0.3, 0.32), 0.5, 0.6)
					wheel.position = Vector3(0, 2.32, 0)
					root.add_child(wheel)
					# 동백유 병
					Shapes.cyl(root, 0.1, 0.25, Vector3(0.45, 0.95, 0.25), Color(0.95, 0.8, 0.3, 0.75))
					Shapes.solid(root, Vector3(1.35, 2.3, 0.85), Vector3(0, 1.15, 0))
				"정제":
					Shapes.box(root, Vector3(1.6, 0.08, 0.8), Vector3(0, 0.86, 0), WOOD_LIGHT)
					for x in [-0.72, 0.72]:
						for z in [-0.32, 0.32]:
							Shapes.box(root, Vector3(0.08, 0.84, 0.08), Vector3(x, 0.42, z), WOOD_DARK)
					accents.append(Shapes.box(root, Vector3(0.6, 0.25, 0.5), Vector3(-0.4, 1.02, 0), LEVEL_COLORS[0]))
					Shapes.cyl(root, 0.2, 0.3, Vector3(-0.4, 1.3, 0), Color(0.75, 0.75, 0.78), 0.22)
					Shapes.cone(root, 0.18, 0.3, Vector3(0.35, 1.45, 0), Color(0.85, 0.85, 0.9), Vector3(180, 0, 0))
					accents.append(Shapes.cyl(root, 0.02, 0.6, Vector3(0.35, 1.3, -0.25), LEVEL_COLORS[0]))
					Shapes.sphere(root, 0.15, Vector3(0.35, 1.05, 0), GLASS)
					Shapes.cyl(root, 0.06, 0.25, Vector3(0.65, 1.02, 0.2), Color(1.0, 0.9, 0.55, 0.8))
					Shapes.cyl(root, 0.06, 0.2, Vector3(0.6, 1.0, -0.2), Color(0.8, 0.95, 0.75, 0.8))
					Shapes.solid(root, Vector3(1.6, 1.6, 0.8), Vector3(0, 0.8, 0))
				"건조·분쇄":
					# 건조대
					for x in [-0.75, 0.75]:
						accents.append(Shapes.box(root, Vector3(0.08, 1.9, 0.08), Vector3(x, 0.95, -0.15), LEVEL_COLORS[0]))
					for i in 3:
						var hy := 0.8 + i * 0.45
						Shapes.box(root, Vector3(1.5, 0.03, 0.5), Vector3(0, hy, -0.15), WOOD_LIGHT)
						for j in 5:
							var c: Color = [Color(0.6, 0.45, 0.85), LEAF, CLOTH_WHITE][i]
							Shapes.box(root, Vector3(0.18, 0.04, 0.12), Vector3(-0.55 + j * 0.27, hy + 0.03, -0.15 + (j % 2) * 0.12), c)
					# 절구
					Shapes.box(root, Vector3(0.6, 0.6, 0.5), Vector3(0.0, 0.3, 0.45), WOOD)
					accents.append(Shapes.cyl(root, 0.2, 0.22, Vector3(0.0, 0.71, 0.45), LEVEL_COLORS[0], 0.15))
					Shapes.cyl(root, 0.04, 0.4, Vector3(0.08, 0.9, 0.45), WOOD_LIGHT, -1.0, Vector3(0, 0, -20))
					Shapes.solid(root, Vector3(1.6, 1.9, 1.1), Vector3(0, 0.95, 0.15))
		"craft":
			# 배합 작업대 + 할머니 노트
			Shapes.box(root, Vector3(2.2, 0.1, 0.95), Vector3(0, 0.9, 0), WOOD_LIGHT)
			for x in [-1.0, 1.0]:
				for z in [-0.4, 0.4]:
					Shapes.box(root, Vector3(0.1, 0.88, 0.1), Vector3(x, 0.44, z), WOOD_DARK)
			Shapes.box(root, Vector3(2.0, 0.05, 0.8), Vector3(0, 0.3, 0), WOOD)
			accents.append(Shapes.cyl(root, 0.24, 0.18, Vector3(-0.5, 1.04, 0), LEVEL_COLORS[0], 0.3))
			Shapes.cyl(root, 0.2, 0.05, Vector3(-0.5, 1.12, 0), Color(1.0, 0.95, 0.85))
			Shapes.cyl(root, 0.02, 0.45, Vector3(-0.45, 1.25, 0), Color(0.75, 0.75, 0.75), -1.0, Vector3(0, 0, -20))
			# 노트 (펼친 책)
			Shapes.box(root, Vector3(0.28, 0.03, 0.38), Vector3(0.25, 0.97, 0.15), Color(0.98, 0.94, 0.85), Vector3(0, 0, 6))
			Shapes.box(root, Vector3(0.28, 0.03, 0.38), Vector3(0.53, 0.97, 0.15), Color(0.98, 0.94, 0.85), Vector3(0, 0, -6))
			Shapes.box(root, Vector3(0.6, 0.02, 0.42), Vector3(0.39, 0.95, 0.15), Color(0.55, 0.25, 0.3))
			# 저울과 병
			accents.append(Shapes.box(root, Vector3(0.3, 0.06, 0.25), Vector3(0.85, 0.98, -0.15), LEVEL_COLORS[0]))
			Shapes.cyl(root, 0.12, 0.02, Vector3(0.85, 1.05, -0.15), Color(0.8, 0.8, 0.82))
			for i in 4:
				var c: Color = [PINK, Color(0.7, 0.85, 1.0), Color(1.0, 0.9, 0.6), Color(0.85, 0.75, 1.0)][i]
				Shapes.cyl(root, 0.07, 0.16, Vector3(-0.95 + i * 0.18, 1.03, -0.3), c)
			Shapes.solid(root, Vector3(2.2, 1.2, 1.0), Vector3(0, 0.6, 0))
		"shop":
			# 설비 카탈로그: 책상과 게시판
			Shapes.box(root, Vector3(1.2, 0.08, 0.6), Vector3(0, 0.8, 0.1), WOOD)
			for x in [-0.55, 0.55]:
				Shapes.box(root, Vector3(0.08, 0.78, 0.5), Vector3(x, 0.39, 0.1), WOOD_DARK)
			Shapes.box(root, Vector3(1.4, 1.0, 0.06), Vector3(0, 1.75, -0.25), Color(0.72, 0.55, 0.38))
			Shapes.box(root, Vector3(1.5, 0.08, 0.1), Vector3(0, 2.28, -0.25), WOOD_DARK)
			var rr := _rng(7)
			for i in 6:
				var c: Color = [CLOTH_WHITE, Color(1, 0.95, 0.7), Color(0.85, 0.95, 1.0)][i % 3]
				Shapes.box(root, Vector3(0.3, 0.36, 0.01), Vector3(-0.45 + (i % 3) * 0.45, 1.53 + floorf(i / 3.0) * 0.42, -0.21), c, Vector3(0, 0, rr.randf_range(-6, 6)))
			Shapes.box(root, Vector3(0.4, 0.05, 0.3), Vector3(0.1, 0.86, 0.15), Color(0.3, 0.45, 0.7))
			Shapes.solid(root, Vector3(1.3, 1.2, 0.7), Vector3(0, 0.6, 0.05))
		"bed":
			Shapes.box(root, Vector3(1.2, 0.4, 2.1), Vector3(0, 0.2, 0), WOOD)
			Shapes.box(root, Vector3(1.1, 0.18, 2.0), Vector3(0, 0.49, 0), CLOTH_WHITE)
			Shapes.box(root, Vector3(1.14, 0.1, 1.3), Vector3(0, 0.6, 0.35), Color(0.72, 0.6, 0.88))
			Shapes.box(root, Vector3(0.7, 0.14, 0.35), Vector3(0, 0.65, -0.75), Color(1, 0.98, 0.96))
			Shapes.box(root, Vector3(1.2, 0.9, 0.1), Vector3(0, 0.45, -1.05), WOOD_DARK)
			Shapes.solid(root, Vector3(1.2, 0.7, 2.1), Vector3(0, 0.35, 0))
		"storage":
			Shapes.box(root, Vector3(1.1, 0.55, 0.65), Vector3(0, 0.275, 0), WOOD)
			Shapes.box(root, Vector3(1.12, 0.2, 0.67), Vector3(0, 0.65, 0), WOOD_DARK)
			for x in [-0.35, 0.35]:
				Shapes.box(root, Vector3(0.06, 0.76, 0.69), Vector3(x, 0.38, 0), Color(0.4, 0.4, 0.42))
			Shapes.box(root, Vector3(0.12, 0.14, 0.04), Vector3(0, 0.55, 0.34), Color(0.9, 0.75, 0.3))
			Shapes.solid(root, Vector3(1.1, 0.8, 0.7), Vector3(0, 0.4, 0))
		"test":
			# 외부 시험 기관으로 보내는 의뢰함 (우체통)
			Shapes.cyl(root, 0.06, 1.1, Vector3(0, 0.55, 0), WOOD_DARK)
			Shapes.box(root, Vector3(0.55, 0.45, 0.4), Vector3(0, 1.3, 0), Color(0.3, 0.55, 0.78))
			Shapes.cyl(root, 0.2, 0.55, Vector3(0, 1.52, 0), Color(0.3, 0.55, 0.78), -1.0, Vector3(0, 0, 90))
			Shapes.box(root, Vector3(0.3, 0.03, 0.02), Vector3(0, 1.38, 0.21), Color(0.1, 0.1, 0.12))
			Shapes.box(root, Vector3(0.03, 0.3, 0.03), Vector3(0.3, 1.55, 0), Color(0.3, 0.3, 0.3))
			Shapes.box(root, Vector3(0.03, 0.12, 0.18), Vector3(0.3, 1.66, 0.09), Color(0.95, 0.3, 0.3))
			Shapes.solid(root, Vector3(0.5, 1.8, 0.5), Vector3(0, 0.9, 0))
		"sell", "merchant":
			_stall(root, kind)
	root.set_meta("accents", accents)
	return root


static func _stall(root: Node3D, kind: String) -> void:
	var col_a := Color(0.95, 0.5, 0.6) if kind == "sell" else Color(0.4, 0.65, 0.45)
	var col_b := CLOTH_WHITE
	Shapes.box(root, Vector3(2.6, 0.1, 1.0), Vector3(0, 0.95, 0.2), WOOD_LIGHT)
	Shapes.box(root, Vector3(2.6, 0.9, 0.08), Vector3(0, 0.45, 0.68), WOOD)
	for x in [-1.25, 1.25]:
		for z in [-0.4, 0.65]:
			Shapes.box(root, Vector3(0.1, 2.4, 0.1), Vector3(x, 1.2, z), WOOD_DARK)
	for i in 8:
		Shapes.box(root, Vector3(0.36, 0.06, 1.5), Vector3(-1.26 + i * 0.36, 2.45, 0.2), col_a if i % 2 == 0 else col_b, Vector3(-12, 0, 0))
	if kind == "sell":
		for i in 7:
			var c: Color = [PINK, Color(0.75, 0.88, 1.0), Color(1.0, 0.9, 0.6), Color(0.85, 0.75, 1.0)][i % 4]
			Shapes.cyl(root, 0.08, 0.16 + (i % 3) * 0.04, Vector3(-0.9 + i * 0.3, 1.09, 0.25), c)
		Shapes.box(root, Vector3(1.4, 0.35, 0.04), Vector3(0, 2.05, 0.75), CLOTH_WHITE)
	else:
		for i in 3:
			Shapes.box(root, Vector3(0.5, 0.4, 0.4), Vector3(-0.8 + i * 0.8, 1.2, 0.15), WOOD)
			Shapes.sphere(root, 0.22, Vector3(-0.8 + i * 0.8, 1.42, 0.15), [Color(0.6, 0.45, 0.85), Color(0.72, 0.5, 0.38), LEAF][i], Vector3(1, 0.5, 1))
		Shapes.sphere(root, 0.35, Vector3(1.6, 0.35, 0.5), Color(0.85, 0.75, 0.55), Vector3(1, 1.2, 1))
		# 상인
		var npc := person(Color(0.35, 0.55, 0.4), Color(0.3, 0.25, 0.2), Color(0.95, 0.8, 0.68), Color(0.25, 0.2, 0.18), false)
		npc.position = Vector3(0, 0, -0.9)
		npc.rotation_degrees.y = 180
		root.add_child(npc)
	Shapes.solid(root, Vector3(2.7, 1.1, 1.1), Vector3(0, 0.55, 0.2))


static func label_height_for_station(kind: String) -> float:
	match kind:
		"process": return 2.7
		"sell", "merchant": return 3.0
		"bed", "storage": return 1.4
		"test": return 2.1
		"shop": return 2.6
	return 2.0


# ---------------------------------------------------------------- 사람

## 사람 모형. 앞쪽은 -Z. 팔·다리는 회전 축(어깨·엉덩이)에 붙어 있어 흔들어 걷게 할 수 있음.
static func person(shirt: Color, pants: Color, skin: Color, hair: Color, apron: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "Person"
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		leg.position = Vector3(0.11 * side, 0.82, 0)
		root.add_child(leg)
		Shapes.capsule(leg, 0.09, 0.82, Vector3(0, -0.4, 0), pants)
		Shapes.sphere(leg, 0.09, Vector3(0, -0.78, -0.05), Color(0.3, 0.22, 0.18), Vector3(1, 0.7, 1.5))
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0.82, 0)
	root.add_child(body)
	Shapes.capsule(body, 0.23, 0.78, Vector3(0, 0.33, 0), shirt)
	if apron:
		Shapes.box(body, Vector3(0.32, 0.5, 0.03), Vector3(0, 0.2, -0.205), CLOTH_WHITE)
		Shapes.box(body, Vector3(0.12, 0.07, 0.01), Vector3(0, 0.25, -0.225), PINK)
	Shapes.sphere(body, 0.2, Vector3(0, 0.88, 0), skin)
	Shapes.sphere(body, 0.215, Vector3(0, 0.93, 0.04), hair, Vector3(1.02, 0.85, 1.0))
	Shapes.sphere(body, 0.03, Vector3(-0.075, 0.88, -0.18), Color(0.1, 0.08, 0.1))
	Shapes.sphere(body, 0.03, Vector3(0.075, 0.88, -0.18), Color(0.1, 0.08, 0.1))
	Shapes.sphere(body, 0.035, Vector3(-0.12, 0.83, -0.15), Color(1.0, 0.6, 0.65, 0.8), Vector3(1, 0.6, 0.5))
	Shapes.sphere(body, 0.035, Vector3(0.12, 0.83, -0.15), Color(1.0, 0.6, 0.65, 0.8), Vector3(1, 0.6, 0.5))
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.29 * side, 0.6, 0)
		body.add_child(arm)
		Shapes.capsule(arm, 0.07, 0.6, Vector3(0, -0.26, 0), shirt)
		Shapes.sphere(arm, 0.07, Vector3(0, -0.58, 0), skin)
	return root


## 걷기 동작: phase는 계속 늘어나는 값, amount는 0(서 있음)~1(뜀)
static func animate_person(p: Node3D, phase: float, amount: float, working: float = 0.0) -> void:
	var s := sin(phase) * 0.7 * amount
	p.get_node("LegL").rotation.x = s
	p.get_node("LegR").rotation.x = -s
	var body: Node3D = p.get_node("Body")
	body.position.y = 0.82 + abs(cos(phase)) * 0.04 * amount
	var arm_l: Node3D = body.get_node("ArmL")
	var arm_r: Node3D = body.get_node("ArmR")
	if working > 0.0:
		var w := sin(phase * 1.6) * 0.35
		arm_l.rotation.x = lerpf(-s, -1.1 + w, working)
		arm_r.rotation.x = lerpf(s, -1.1 - w, working)
		body.rotation.x = lerpf(0.0, -0.25, working)
	else:
		arm_l.rotation.x = -s
		arm_r.rotation.x = s
		body.rotation.x = 0.0


# ---------------------------------------------------------------- 나무 (여러 그루를 한 번에)

## 나무 줄기·잎 위치를 모아 MultiMesh 몇 개로 그림. 줄기에는 충돌을 넣음.
static func forest(parent: Node3D, spots: Array, seed_value: int) -> void:
	var r := _rng(seed_value)
	var trunks: Array = []
	var round_leaves: Array = []
	var round_leaves_dark: Array = []
	var pine_leaves: Array = []
	for s in spots:
		var p: Vector3 = s
		var sc := r.randf_range(0.8, 1.35)
		Shapes.solid_cyl(parent, 0.3 * sc, 3.0, p + Vector3(0, 1.5, 0))
		trunks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), p + Vector3(0, 1.0 * sc, 0)))
		Shapes.camera_blocker(parent, Shapes.sphere_shape(1.4 * sc), p + Vector3(0, 3.0 * sc, 0))
		if r.randf() < 0.45:
			for i in 3:
				var w := (1.6 - i * 0.4) * sc
				pine_leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w, sc, w)), p + Vector3(0, (2.0 + i * 0.9) * sc, 0)))
		else:
			round_leaves.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc * 1.5), p + Vector3(0, 2.8 * sc, 0)))
			var off := Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6)) * sc
			round_leaves_dark.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc * 1.05), p + off + Vector3(0, 3.6 * sc, 0)))
	Shapes.scatter(parent, Shapes.cyl_mesh(0.22, 2.0, 0.15, 8), WOOD_DARK, trunks)
	Shapes.scatter(parent, Shapes.sphere_mesh(1.0, 12), LEAF, round_leaves)
	Shapes.scatter(parent, Shapes.sphere_mesh(1.0, 12), Color(0.3, 0.55, 0.28), round_leaves_dark)
	Shapes.scatter(parent, Shapes.cyl_mesh(1.0, 1.4, 0.0, 9), LEAF_DARK, pine_leaves)
