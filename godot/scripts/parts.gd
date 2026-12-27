class_name Parts
extends RefCounted
## The team's 3D models, with their materials. Made by tools/make_models.py.

static var _meshes := {}
static var _looks := {}


static func mesh(name: String) -> Mesh:
	if _meshes.is_empty():
		var file: Node = load("res://models/shop.glb").instantiate()
		for child in file.get_children():
			if child is MeshInstance3D:
				_meshes[String(child.name)] = [child.mesh, child.position]
		file.free()
	return _meshes[name][0]


## Where a part sits in the team's file.
static func place(name: String) -> Vector3:
	mesh(name)
	return _meshes[name][1]


static func node(name: String, look: String = "") -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh(name)
	made.material_override = material(look if look else name)
	return made


static func _picture(name: String) -> Texture2D:
	return load("res://textures/%s.webp" % name)


static func material(name: String) -> StandardMaterial3D:
	if _looks.has(name):
		return _looks[name]
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	m.metallic_specular = 0.3
	match name:
		"gouda_rind", "cheddar_rind", "parmesan_rind":
			m.albedo_texture = _picture(name)
			m.roughness = 0.55
			if name == "gouda_rind":
				m.albedo_color = Color(0.8, 0.86, 0.9)
			elif name == "parmesan_rind":
				m.albedo_color = Color(0.8, 0.76, 0.75)
			else:
				m.albedo_color = Color(1.25, 1.1, 0.9)
		"gouda", "cheddar", "parmesan":
			m.albedo_texture = _picture(name)
			m.albedo_color = {"gouda": Color(1.15, 1.25, 2.6), "cheddar": Color(1.1, 1.0, 1.0), "parmesan": Color(1.2, 1.25, 2.0)}[name]
			_bumpy(m, name, 0.6)
		"wood", "wood_light", "wood_dark":
			m.albedo_texture = _picture("wood")
			m.albedo_color = {"wood": Color(0.72, 0.72, 0.74), "wood_light": Color(1.2, 1.25, 1.25), "wood_dark": Color(0.6, 0.55, 0.55)}[name]
			_bumpy(m, "wood", 0.5)
			# Laid by position, so planks of any size have the same grain.
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 1.4
		"brick":
			m.albedo_texture = _picture("brick")
			m.albedo_color = Color(0.6, 0.58, 0.62)
			_bumpy(m, "brick", 0.8)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.9
		"rat_1", "rat_2":
			m.albedo_texture = _picture(name)
			m.albedo_color = Color(1.7, 1.6, 1.55) if name == "rat_1" else Color(1.0, 0.98, 1.0)
			_bumpy(m, "rat", 0.7)
		"rat_3":
			m.albedo_texture = _picture("rat_1")
			m.albedo_color = Color(1.0, 0.95, 1.0)
			_bumpy(m, "rat", 0.7)
		"eyes":
			m.albedo_color = Color(0.02, 0.02, 0.02)
			m.roughness = 0.1
			m.metallic_specular = 0.8
		"glass":
			m.albedo_color = Color(0.8, 0.95, 1.0, 0.35)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.1
		"metal":
			m.albedo_color = Color(0.42, 0.38, 0.36)
			m.roughness = 0.5
		"ghost_cut":
			_ghost(m, Color(1.0, 0.98, 0.85, 0.55))
		"cut_line":
			_ghost(m, Color(0.2, 0.09, 0.05))
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		"herbs":
			m.albedo_texture = _picture(name)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_:
			m.albedo_texture = _picture(name)
			m.roughness = 0.5
			if name == "tip_jar":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_looks[name] = m
	return m


static func _bumpy(m: StandardMaterial3D, name: String, depth: float) -> void:
	m.normal_enabled = true
	m.normal_texture = _picture(name + "_n")
	m.normal_scale = depth


static func _ghost(m: StandardMaterial3D, color: Color) -> void:
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Drawn lines go either way round.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
