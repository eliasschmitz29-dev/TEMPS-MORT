extends StaticBody3D
## Cible de test : compte les impacts de balle.

var hits: int = 0


func take_bullet_hit(_bullet: Node, _hit_position: Vector3, _hit_normal: Vector3) -> void:
	hits += 1
