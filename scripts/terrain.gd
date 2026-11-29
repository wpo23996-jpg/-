extends MeshInstance3D
# Deformable construction-site ground.
# Heights live in `data` (3 floats per cell: height, fresh soil, track mark) and are
# sent to the shader as a float texture, so pushing soil never rebuilds a mesh.

const N: int = 160
const SIZE: float = 64.0
const CELL: float = SIZE / N
const MAXD: float = 0.2
const TOL: float = 0.12
const DL: String = "res://assets/dl/"

var data: PackedFloat32Array = PackedFloat32Array()
var img: Image
var tex: ImageTexture
var dirty: bool = true
var smat: ShaderMaterial


static func try_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Texture2D:
			return r
	return null


func _ready() -> void:
	data.resize(N * N * 3)
	_generate()
	img = Image.create_from_data(N, N, false, Image.FORMAT_RGBF, data.to_byte_array())
	tex = ImageTexture.create_from_image(img)
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = N * 2 - 1
	pm.subdivide_depth = N * 2 - 1
	mesh = pm
	custom_aabb = AABB(Vector3(-SIZE * 0.5, -6.0, -SIZE * 0.5), Vector3(SIZE, 14.0, SIZE))
	smat = ShaderMaterial.new()
	smat.shader = load("res://shaders/terrain.gdshader")
	smat.set_shader_parameter("hmap", tex)
	smat.set_shader_parameter("size", SIZE)
	smat.set_shader_parameter("cells", float(N))
	_bind("a")
	_bind("b")
	_bind("c")
	material_override = smat


func _bind(k: String) -> void:
	var alb := try_tex(DL + "ground_" + k + "_diff.jpg")
	var nor := try_tex(DL + "ground_" + k + "_nor.jpg")
	var rgh := try_tex(DL + "ground_" + k + "_rough.jpg")
	if alb != null and nor != null:
		smat.set_shader_parameter("alb_" + k, alb)
		smat.set_shader_parameter("nor_" + k, nor)
		smat.set_shader_parameter("has_" + k, 1.0)
	if rgh != null:
		smat.set_shader_parameter("rgh_" + k, rgh)
		smat.set_shader_parameter("has_r" + k, 1.0)


func _generate() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.08
	# x, z, radius, height (negative = hole)
	var mounds: Array = [
		Vector4(-11.0, 3.0, 5.0, 1.5), Vector4(3.0, 4.0, 6.0, 1.9), Vector4(15.0, 2.5, 4.5, 1.3),
		Vector4(-5.0, 10.0, 6.0, 1.6), Vector4(12.0, 11.0, 5.0, 1.4), Vector4(-18.0, 8.0, 4.0, 1.2),
		Vector4(-14.0, -9.0, 6.5, 2.2), Vector4(2.0, -12.0, 7.0, 2.6), Vector4(17.0, -8.0, 5.5, 1.8),
		Vector4(8.0, -21.0, 6.0, 2.0), Vector4(-6.0, -20.0, 5.0, 1.5), Vector4(-22.0, -20.0, 4.0, 1.2),
		Vector4(22.0, 18.0, 5.0, 1.5), Vector4(-20.0, 20.0, 5.5, 1.7), Vector4(0.0, 22.0, 5.0, 1.4),
		Vector4(-2.0, -3.0, 3.5, -0.6), Vector4(20.0, 6.0, 3.0, -0.5),
	]
	for iz in N:
		for ix in N:
			var x: float = (ix + 0.5) * CELL - SIZE * 0.5
			var z: float = (iz + 0.5) * CELL - SIZE * 0.5
			var hh: float = noise.get_noise_2d(x, z) * 0.10 + noise.get_noise_2d(x * 4.0, z * 4.0) * 0.035
			var lump: float = 1.0 + noise.get_noise_2d(x * 2.3 + 40.0, z * 2.3) * 0.3
			for m in mounds:
				var d: float = Vector2(x - m.x, z - m.y).length() / m.z
				if d < 1.0:
					var cs: float = cos(d * PI * 0.5)
					hh += m.w * cs * cs * lump
			var border: float = minf(minf(ix, N - 1 - ix), minf(iz, N - 1 - iz)) * CELL
			hh *= smoothstep(0.4, 5.0, border)
			var i: int = (iz * N + ix) * 3
			data[i] = hh
			data[i + 1] = 0.0
			data[i + 2] = 0.0
	dirty = true


func flush() -> void:
	if not dirty:
		return
	img.set_data(N, N, false, Image.FORMAT_RGBF, data.to_byte_array())
	tex.update(img)
	dirty = false


func height_at(x: float, z: float) -> float:
	var fx: float = clampf((x + SIZE * 0.5) / CELL - 0.5, 0.0, N - 1.001)
	var fz: float = clampf((z + SIZE * 0.5) / CELL - 0.5, 0.0, N - 1.001)
	var ix: int = int(fx)
	var iz: int = int(fz)
	var tx: float = fx - ix
	var tz: float = fz - iz
	var i: int = (iz * N + ix) * 3
	var a: float = data[i]
	var b: float = data[i + 3]
	var c: float = data[i + N * 3]
	var d: float = data[i + N * 3 + 3]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _cell(p: Vector2) -> int:
	var ix: int = int(floor((p.x + SIZE * 0.5) / CELL))
	var iz: int = int(floor((p.y + SIZE * 0.5) / CELL))
	if ix < 2 or iz < 2 or ix >= N - 2 or iz >= N - 2:
		return -1
	return iz * N + ix


# Blade pass: anything above `grade` under the blade is cut and moved ahead of it.
# Returns the amount of soil moved this step (used for dust and engine load).
func doze(bc: Vector2, fwd: Vector2, halfw: float, grade: float) -> float:
	var right := Vector2(-fwd.y, fwd.x)
	var moved: float = 0.0
	var seen: Dictionary = {}
	var w: float = -halfw
	while w <= halfw:
		for d in [0.0, 0.3]:
			var p: Vector2 = bc + right * w + fwd * d
			var i: int = _cell(p)
			if i < 0 or seen.has(i):
				continue
			seen[i] = true
			var hh: float = data[i * 3]
			if hh > grade:
				var ex: float = hh - grade
				data[i * 3] = grade
				data[i * 3 + 1] = 1.0
				for ahead in [0.9, 1.5]:
					var j: int = _cell(p + fwd * ahead)
					if j >= 0:
						data[j * 3] += ex * 0.5
						data[j * 3 + 1] = 1.0
				moved += ex
			elif hh > grade - 0.03:
				data[i * 3 + 1] = maxf(data[i * 3 + 1], 0.6)
		w += CELL * 0.5
	if moved > 0.0:
		dirty = true
	return moved


# Let the pile in front of the blade slump to its natural slope. Soil cannot flow
# back through the blade, so it builds up against it and spills off the sides.
func relax(bc: Vector2, fwd: Vector2, halfw: float) -> void:
	var right := Vector2(-fwd.y, fwd.x)
	var c: Vector2 = bc + fwd * 1.2
	var cx: int = int(floor((c.x + SIZE * 0.5) / CELL))
	var cz: int = int(floor((c.y + SIZE * 0.5) / CELL))
	var rad: int = 14
	var offs: Array = [1, -1, N, -N]
	var x0: int = maxi(2, cx - rad)
	var x1: int = mini(N - 2, cx + rad + 1)
	var z0: int = maxi(2, cz - rad)
	var z1: int = mini(N - 2, cz + rad + 1)
	for it in 5:
		for iz in range(z0, z1):
			for ix in range(x0, x1):
				var i: int = iz * N + ix
				var hh: float = data[i * 3]
				if hh < 0.05:
					continue
				for o in offs:
					var j: int = i + o
					var df: float = hh - data[j * 3]
					if df > MAXD:
						var jx: int = j % N
						var jz: int = j / N
						var rel := Vector2((jx + 0.5) * CELL - SIZE * 0.5, (jz + 0.5) * CELL - SIZE * 0.5) - bc
						if rel.dot(fwd) < -0.05 and absf(rel.dot(right)) < halfw + 0.2:
							continue
						var mv: float = (df - MAXD) * 0.3
						data[i * 3] -= mv
						hh -= mv
						data[j * 3] += mv
						data[j * 3 + 1] = maxf(data[j * 3 + 1], 0.85)
	dirty = true


func press(p: Vector2) -> void:
	var i: int = _cell(p)
	if i < 0:
		return
	if data[i * 3 + 2] < 1.0:
		data[i * 3 + 2] = 1.0
		dirty = true


# Share of the work area that is within tolerance of finished grade.
func progress() -> float:
	var ok: int = 0
	var tot: int = 0
	for iz in range(8, N - 8):
		for ix in range(8, N - 8):
			tot += 1
			if absf(data[(iz * N + ix) * 3]) < TOL:
				ok += 1
	return float(ok) / float(tot)
