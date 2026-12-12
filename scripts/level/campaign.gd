class_name Campaign
extends RefCounted
## Ordre des niveaux jouables (V2 express : début de l'acte I, « l'hôtel », GDD §7).

const LEVELS: Array[String] = [
	"res://scenes/levels/level_01_corridor.tscn",
	"res://scenes/levels/level_02_elevator.tscn",
	"res://scenes/levels/level_03_bar.tscn",
]


## Index du niveau dans la campagne, ou -1 (niveau de test, par exemple).
static func index_of(scene_path: String) -> int:
	return LEVELS.find(scene_path)


## Niveau suivant, ou "" si [param scene_path] est le dernier (ou hors campagne).
static func next_of(scene_path: String) -> String:
	var i: int = index_of(scene_path)
	if i < 0 or i + 1 >= LEVELS.size():
		return ""
	return LEVELS[i + 1]


static func first() -> String:
	return LEVELS[0]
