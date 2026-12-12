@tool
class_name GreyboxBlock
extends StaticBody3D
## Bloc de décor greybox : un pavé visible + sa collision, dimensionné par `size`.
##
## Pourquoi un script plutôt que du CSG : CSG est coûteux à l'exécution (et
## déconseillé en jeu), et Jolt ne gère pas les mises à l'échelle non uniformes
## des formes de collision. Ici la forme est dimensionnée directement, l'échelle
## du nœud reste à 1, et le maillage est une BoxMesh partagée par taille.
## Les enfants générés sont internes : ils n'encombrent pas la scène sauvegardée.

const GREYBOX_SHADER: Shader = preload("res://shaders/greybox.gdshader")

## Dimensions du pavé en mètres.
@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value.max(Vector3(0.01, 0.01, 0.01))
		_rebuild()
## Surface de la DA V2 (voir SurfaceLibrary). Vide : greybox de la V1 teinté par `tint`.
@export_enum("greybox:", "concrete", "plaster", "wood_dark", "wood_panel", "brass", "marble", "stone_floor",
	"wet_tile", "carpet", "metal_dark", "leather", "lamp", "bottles", "ceiling") var surface: String = "":
	set(value):
		surface = value
		_rebuild()
## Sans collision : décor purement visuel (moulures, lampes, rideaux…).
@export var decorative: bool = false:
	set(value):
		decorative = value
		_rebuild()
## Teinte du bloc (laisser la valeur par défaut pour le béton papier).
@export var tint: Color = Color(0.87, 0.84, 0.79):
	set(value):
		tint = value
		_rebuild()

## Matériaux partagés par teinte : un seul matériau par couleur, pour le batching.
static var _materials: Dictionary = {}

var _mesh_instance: MeshInstance3D
var _collision: CollisionShape3D


func _ready() -> void:
	collision_layer = 1 # monde
	collision_mask = 0 # statique : ne cherche rien
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance, false, Node.INTERNAL_MODE_FRONT)
		_collision = CollisionShape3D.new()
		add_child(_collision, false, Node.INTERNAL_MODE_FRONT)
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh_instance.mesh = mesh
	if surface != "" and SurfaceLibrary.has_surface(surface):
		_mesh_instance.material_override = SurfaceLibrary.material(surface)
	else:
		_mesh_instance.material_override = _material_for(tint)
	# Les surfaces lumineuses ne projettent pas d'ombre (elles sont la lumière).
	# Les décors minces (boiseries, cadres) non plus : autant d'appels de rendu économisés.
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if surface == "lamp" or decorative \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if decorative:
		_collision.shape = null
		collision_layer = 0
		return
	collision_layer = 1
	var shape := BoxShape3D.new()
	shape.size = size
	_collision.shape = shape


static func _material_for(color: Color) -> ShaderMaterial:
	var key: String = color.to_html()
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = GREYBOX_SHADER
		mat.set_shader_parameter("base_color", color)
		mat.set_shader_parameter("line_color", color.darkened(0.3))
		_materials[key] = mat
	return _materials[key]
