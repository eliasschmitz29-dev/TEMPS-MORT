class_name WeaponModel
extends RefCounted
## Construit le modèle 3D d'une arme à partir de primitives (provisoire V2 express, remplaçable
## par des modèles importés sans toucher au gameplay). Convention : le canon pointe vers -Z,
## l'origine est à la poignée. Maillages et matériaux partagés entre toutes les instances.

const GUNMETAL: Color = Color(0.2, 0.21, 0.24)
const BRASS: Color = Color(0.78, 0.58, 0.29)
const GRIP: Color = Color(0.32, 0.17, 0.09)
const BOTTLE_GLASS: Color = Color(0.20, 0.55, 0.38, 0.62)

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}


## Racine du modèle, avec la position de la bouche du canon en métadonnée `muzzle` (Vector3 local).
static func build(model: WeaponData.Model) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	match model:
		WeaponData.Model.PISTOL:
			_add_box(root, "slide", Vector3(0.045, 0.05, 0.22), Vector3(0, 0.055, -0.06), _metal())
			_add_box(root, "frame", Vector3(0.04, 0.03, 0.16), Vector3(0, 0.02, -0.04), _metal())
			_add_box(root, "grip", Vector3(0.04, 0.12, 0.055), Vector3(0, -0.035, 0.03), _grip(), Vector3(-0.28, 0, 0))
			_add_box(root, "trim", Vector3(0.047, 0.008, 0.2), Vector3(0, 0.083, -0.06), _brass())
			_add_cylinder(root, "barrel", 0.011, 0.03, Vector3(0, 0.055, -0.18), _brass())
			root.set_meta(&"muzzle", Vector3(0, 0.055, -0.2))
		WeaponData.Model.SHOTGUN:
			_add_cylinder(root, "barrel", 0.022, 0.52, Vector3(0, 0.05, -0.3), _metal())
			_add_cylinder(root, "tube", 0.017, 0.4, Vector3(0, 0.012, -0.26), _metal())
			_add_box(root, "receiver", Vector3(0.055, 0.075, 0.18), Vector3(0, 0.035, 0.0), _metal())
			_add_box(root, "pump", Vector3(0.05, 0.045, 0.14), Vector3(0, 0.012, -0.24), _brass())
			_add_box(root, "stock", Vector3(0.05, 0.08, 0.26), Vector3(0, -0.0, 0.2), _grip(), Vector3(-0.12, 0, 0))
			root.set_meta(&"muzzle", Vector3(0, 0.05, -0.57))
		WeaponData.Model.BOTTLE:
			_add_cylinder(root, "body", 0.04, 0.2, Vector3(0, 0.0, 0), _bottle())
			_add_cylinder(root, "neck", 0.016, 0.09, Vector3(0, 0.14, 0), _bottle())
			_add_cylinder(root, "cap", 0.018, 0.02, Vector3(0, 0.19, 0), _brass())
			root.set_meta(&"muzzle", Vector3(0, 0.0, -0.1))
	return root


## Pose (ou retire, avec null) un matériau superposé sur tous les maillages du modèle.
static func set_overlay(root: Node, material: Material) -> void:
	for child: Node in root.get_children():
		var mesh_instance := child as MeshInstance3D
		if mesh_instance != null:
			mesh_instance.material_overlay = material
		set_overlay(child, material)


static func _add_box(root: Node3D, part: String, size: Vector3, pos: Vector3, mat: Material,
		rot: Vector3 = Vector3.ZERO) -> void:
	var key: String = "box%s" % size
	if not _meshes.has(key):
		var box := BoxMesh.new()
		box.size = size
		_meshes[key] = box
	_add_mesh(root, part, _meshes[key], pos, mat, rot)


## Cylindre couché le long de Z (canon), sauf pour la bouteille (debout).
static func _add_cylinder(root: Node3D, part: String, radius: float, length: float, pos: Vector3,
		mat: Material) -> void:
	var key: String = "cyl%.3f_%.3f" % [radius, length]
	if not _meshes.has(key):
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = length
		cyl.radial_segments = 12
		cyl.rings = 1
		_meshes[key] = cyl
	var standing: bool = part in ["body", "neck", "cap"]
	_add_mesh(root, part, _meshes[key], pos, mat, Vector3.ZERO if standing else Vector3(PI * 0.5, 0, 0))


static func _add_mesh(root: Node3D, part: String, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)


static func _metal() -> Material:
	return _material(&"metal", GUNMETAL, 0.45, 0.3)


static func _brass() -> Material:
	return _material(&"brass", BRASS, 1.0, 0.28)


static func _grip() -> Material:
	return _material(&"grip", GRIP, 0.0, 0.6)


static func _bottle() -> Material:
	if not _materials.has(&"bottle"):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = BOTTLE_GLASS
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mat.roughness = 0.08
		mat.metallic_specular = 0.9
		mat.rim_enabled = true
		mat.rim = 0.6
		_materials[&"bottle"] = mat
	return _materials[&"bottle"]


static func _material(key: StringName, color: Color, metallic: float, roughness: float) -> Material:
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = metallic
		mat.roughness = roughness
		# Liseré de bord : la silhouette de l'arme reste lisible dans la pénombre.
		mat.rim_enabled = true
		mat.rim = 0.45
		mat.rim_tint = 0.6
		_materials[key] = mat
	return _materials[key]
