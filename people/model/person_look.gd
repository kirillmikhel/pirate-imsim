class_name PersonLook extends RefCounted
## Who wears what. Combines body, head and hat parts from people.glb into one mesh, with a palette per person.

const SLOTS: Array[String] = ["skin", "hair", "coat", "trim", "linen", "breeches", "boots", "leather", "brass", "hat", "accent", "vest", "steel", "stocking", "eye", "dark", "stubble", "lip", "cloth2"]
const ROUGH := {"skin": .62, "hair": .55, "boots": .42, "leather": .5, "brass": .32, "steel": .3, "eye": .2, "dark": .5, "hat": .8}
const SKINS := ["e3bda2", "d3a586", "bd8c6b", "a37353", "815540", "63402f", "4a3024"]
const HAIRS := ["1a1412", "2c1d14", "4a2f1c", "6e4424", "93602f", "8a3b1c", "77706a"]
## Outfit: body variants (third entry onward worn by women where listed), hats to pick from, colours. A list of colours means "pick one".
const OUTFITS := {
	"captain": {"body": ["captain"], "hat": ["captain"], "c": {"coat": "463a33", "trim": "6d2622", "vest": "7d6335", "breeches": "2b2520", "boots": "1f1713", "leather": "4a2e1c", "accent": "b8242a", "hat": "24262c", "linen": "d8cdb6"}},
	"pirate": {"body": ["pirate_0", "pirate_2"], "fem": ["pirate_1"], "hat": ["tricorn", "bandana", "knit", ""], "c": {"coat": ["4a3a28", "3c4433", "56302a"], "trim": ["2c2620", "5b4a2f"], "vest": ["5a2f25", "3f4a3c", "6b5328"], "breeches": ["4b4236", "3a3630", "57493a"], "boots": "2a1d15", "leather": "4d301d", "accent": ["8c2b22", "a86a1f", "2f5a5c", "5a2b4a"], "hat": "221c18", "linen": ["c9bda3", "b7a98c", "a99d8a"], "stocking": "8d8371"}},
	"pilot": {"body": ["pilot"], "hat": [""], "c": {"coat": "4d5a4a", "trim": "363f35", "vest": "6f5d45", "breeches": "3f3a33", "boots": "261b14", "accent": "b58a3c", "linen": "cfc3aa", "stocking": "8f8672"}},
	"gunner": {"body": ["gunner"], "hat": [""], "c": {"breeches": "34302c", "boots": "1d1512", "leather": "5b3a23", "linen": "9c8f7a", "stocking": "5c544a"}},
	"carpenter": {"body": ["carpenter"], "hat": [""], "c": {"vest": "7a4a22", "breeches": "4c4a44", "boots": "3a2619", "leather": "6a4022", "linen": "cbbd9d", "cloth2": "8a6a42"}},
	"lookout": {"body": ["lookout"], "hat": [""], "c": {"breeches": "8b7c62", "linen": "c2ccc4", "accent": "2a7f86", "cloth2": "a0522d"}},
	"navy": {"body": ["navy_0", "navy_1"], "fem": ["navy_2"], "hat": ["round", "round", "knit", "tricorn"], "c": {"coat": ["20345a", "24385c", "1c3052"], "trim": "d9d3c4", "vest": ["c9c1ad", "a83a30"], "breeches": ["c4b99f", "b3a88f"], "boots": "1b1512", "accent": ["1c1c22", "8e2a28", "2c456f"], "hat": "17171a", "linen": "d6cfbd", "stocking": "b9b1a0"}},
	"marine": {"body": ["marine_0"], "fem": ["marine_1"], "hat": ["tricorn_white"], "c": {"coat": "9c1f1d", "trim": "d8cfb8", "vest": "c9bfa8", "breeches": "cbc2ac", "boots": "15110f", "hat": "141316", "linen": "e2dccb", "stocking": "2a2623"}},
	"officer": {"body": ["officer"], "hat": ["tricorn_gold"], "c": {"coat": "182a4e", "trim": "e0d9c8", "vest": "ddd4bf", "breeches": "d6cdb8", "boots": "15110f", "leather": "2a1c14", "hat": "131317", "linen": "e6e0d0", "stocking": "ddd6c6"}},
	"navy_captain": {"body": ["navy_captain"], "hat": ["tricorn_gold"], "c": {"coat": "14223f", "trim": "e6dfce", "vest": "e0d8c4", "breeches": "e0d8c4", "boots": "120f0e", "leather": "2a1c14", "accent": "7d1f2a", "hat": "101014", "linen": "ebe6d8", "stocking": "e2dccd"}},
	"cook": {"body": ["cook"], "hat": ["cook"], "c": {"cloth2": "8c6f55", "breeches": "4a443b", "boots": "2a1d15", "accent": "9a3a26", "linen": "cfc6b2", "stocking": "7c7363"}},
	"prisoner": {"body": ["prisoner"], "hat": [""], "c": {"linen": "bdb39b", "breeches": "9a8f78"}},
}
## Fixed faces: [head, skin index, hair index].
const FACES := {"captain": ["captain", 2, 1], "pilot": ["pilot", 1, 6], "gunner": ["gunner", 6, 0], "carpenter": ["carpenter", 0, 5], "lookout": ["lookout", 4, 0], "prisoner": ["prisoner", 1, 3], "cook": ["cook", 2, 2]}
const WIGS := {"officer": "wig", "navy_captain": "wig_old"}
const MEN := ["short", "queue", "beard", "moustache"]
const WOMEN := ["woman_a", "woman_b"]
## Broad and slight bodies carry their shoulders further out or in (printed by tools/characters/build.py).
const SHOULDER := {"pilot": -.008, "gunner": .032, "carpenter": .014, "lookout": -.014, "cook": .014, "prisoner": -.006, "navy_captain": .008, "pirate_1": -.008, "navy_1": .01, "pirate_2": .012, "navy_2": -.008, "marine_0": .008}
const HEIGHT := {"pilot": 1.0, "gunner": 1.045, "carpenter": .955, "lookout": .93, "captain": 1.02, "navy_captain": 1.02, "cook": .985}

static var _parts := {}
static var _meshes := {}
static var _cloth: Texture2D
static var _shader: Shader

static func face_for(outfit: String, seed_number: int) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash(outfit) ^ (seed_number * 7919 + 13)
	if FACES.has(outfit):
		var f: Array = FACES[outfit]
		return {"head": f[0], "skin": f[1], "hair": f[2], "fem": outfit in ["carpenter", "pilot"], "size": HEIGHT.get(outfit, 1.0)}
	var fem := g.randf() < 0.3 and not WIGS.has(outfit)
	var skin: int = [0, 1, 1, 2, 3, 4, 5, 6][g.randi() % 8] if not WIGS.has(outfit) else g.randi() % 3
	var hair: int = g.randi() % 6 if skin < 3 else g.randi() % 2
	var h: String = WIGS[outfit] if WIGS.has(outfit) else (WOMEN[g.randi() % 2] if fem else MEN[g.randi() % 4])
	return {"head": h, "skin": skin, "hair": hair, "fem": fem, "size": HEIGHT.get(outfit, g.randf_range(0.965, 1.035) - (0.02 if fem else 0.0))}

static func _pick(list: Variant, g: RandomNumberGenerator) -> String:
	return list[g.randi() % list.size()] if list is Array else list

## Returns {mesh, far_mesh, skin, shoulder, material}.
static func dress(outfit: String, seed_number: int, face: Dictionary) -> Dictionary:
	_load()
	var o: Dictionary = OUTFITS.get(outfit, OUTFITS.pirate)
	var g := RandomNumberGenerator.new()
	g.seed = hash(outfit) ^ (seed_number * 104729 + 7)
	var body := _pick(o.fem if face.fem and o.has("fem") else o.body, g)
	var hat := _pick(o.hat, g)
	if face.head == "lookout":
		hat = ""                            # already wears a bandana
	var key := "%s|%s|%s" % [body, face.head, hat]
	if not _meshes.has(key):
		var names := ["body_" + body, "head_" + face.head]
		if hat != "":
			names.append("hat_" + hat)
		_meshes[key] = [_merge(names), _merge(names.map(func(n): return n + "_lo"))]
	var dx: float = SHOULDER.get(body, 0.0)
	return {"mesh": _meshes[key][0], "far_mesh": _meshes[key][1], "skin": _skin(dx), "shoulder": dx, "material": _material(o, face, g)}

static func _material(o: Dictionary, face: Dictionary, g: RandomNumberGenerator) -> ShaderMaterial:
	var skin := Color(SKINS[face.skin])
	var hair := Color(HAIRS[face.hair])
	var c := {"skin": skin, "hair": hair, "stubble": skin.lerp(hair, 0.38), "lip": skin.lerp(Color("8a3a34"), 0.35).darkened(0.08), "eye": "cfc8ba", "dark": "14100e",
		"brass": "c79a45", "steel": "9aa0a6", "coat": "3b342c", "trim": "2c2620", "linen": "d0c6b0", "breeches": "4b4236", "boots": "221812", "leather": "4a2e1c", "hat": "1c1917", "accent": "8c2b22",
		"vest": "5a4a35", "stocking": "a79d89", "cloth2": "6a5a45"}
	for k in o.c:
		c[k] = _pick(o.c[k], g)
	var pal := PackedVector4Array()
	var metal := PackedFloat32Array()
	for s in SLOTS:
		var col := Color(c[s])
		if s in ["coat", "breeches", "linen", "vest"]:
			col = col.lightened(g.randf_range(0.0, 0.05)) if g.randf() < 0.5 else col.darkened(g.randf_range(0.0, 0.10))
		var l := col.srgb_to_linear()
		pal.append(Vector4(l.r, l.g, l.b, ROUGH.get(s, 0.88)))
		metal.append(0.75 if s in ["brass", "steel"] else 0.0)
	while pal.size() < 20:
		pal.append(Vector4.ZERO)
		metal.append(0.0)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("pal", pal)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("cloth", _cloth)
	m.set_shader_parameter("edge", 0.14 if face.head == "captain" else 0.03)
	var lin := Color(c.trim).darkened(0.35).srgb_to_linear()
	m.set_shader_parameter("lining", Vector3(lin.r, lin.g, lin.b))
	return m

static func _load() -> void:
	if not _parts.is_empty():
		return
	_cloth = load("res://assets/characters/cloth.png")
	_shader = load("res://people/model/person.gdshader")
	var scene: Node = (load("res://assets/characters/people.glb") as PackedScene).instantiate()
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		_parts[String(n.name)] = n.mesh.surface_get_arrays(0)
	scene.free()

static func _merge(names: Array) -> ArrayMesh:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var base := 0
	for n in names:
		var a: Array = _parts[n]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
		if base:
			for i in idx.size():
				idx[i] += base
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			if out[k] == null:
				out[k] = a[k].duplicate()
			else:
				out[k].append_array(a[k])
		if out[Mesh.ARRAY_INDEX] == null:
			out[Mesh.ARRAY_INDEX] = idx
		else:
			out[Mesh.ARRAY_INDEX].append_array(idx)
		base += a[Mesh.ARRAY_VERTEX].size()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	m.custom_aabb = AABB(Vector3(-1.3, -0.4, -1.3), Vector3(2.6, 2.9, 2.6))   # poses reach well outside the rest shape
	return m

static func rest(bone: int, dx: float) -> Vector3:
	var p := PersonRig.REST[bone]
	if bone >= PersonRig.ARM_R and bone <= PersonRig.FING_L:
		p.x += dx * signf(p.x)
	return p

static var _skins := {}
static func _skin(dx: float) -> Skin:
	if not _skins.has(dx):
		var s := Skin.new()
		for b in PersonRig.COUNT:
			s.add_bind(b, Transform3D(Basis(), -rest(b, dx)))
		_skins[dx] = s
	return _skins[dx]

## Small tools drawn only while a pose uses them. Same axes as held props.
static func tool(kind: String) -> Node3D:
	var n := Node3D.new()
	var parts := [[0.021, 0.30, Vector3(0, 0, -0.10), "6b4423"], [0.017, 0.24, Vector3(0, 0, -0.34), "b08a3e"], [0.025, 0.03, Vector3(0, 0, -0.45), "b08a3e"], [0.024, 0.025, Vector3(0, 0, 0.05), "b08a3e"]] if kind == "spyglass" \
		else [[0.014, 0.32, Vector3(0, 0, -0.10), "7a5a38"]]
	for q in parts:
		var c := CylinderMesh.new()
		c.top_radius = q[0]; c.bottom_radius = q[0]; c.height = q[1]; c.radial_segments = 8; c.rings = 0
		_part(n, c, q[2], q[3], 0.6 if q[3] == "b08a3e" else 0.0)
	if kind == "work":
		var b := BoxMesh.new()
		b.size = Vector3(0.04, 0.12, 0.04)
		_part(n, b, Vector3(0, 0, -0.25), "8d9196", 0.6)
		n.get_child(1).rotation = Vector3.ZERO
	return n

static func _part(n: Node3D, mesh: PrimitiveMesh, at: Vector3, colour: String, metallic: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour)
	m.metallic = metallic
	m.roughness = 0.45
	mesh.material = m
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at
	i.rotation.x = PI / 2
	n.add_child(i)
