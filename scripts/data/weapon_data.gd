class_name WeaponData
extends Resource
## Données d'une arme ou d'un objet lançable (GDD §5). Une instance par arme dans data/weapons/.
##
## Les vitesses et durées « monde » ralentissent avec le temps ; les durées « réelles » concernent
## le joueur (cadence, salve de temps), qui échappe au ralenti.

enum Model { PISTOL, SHOTGUN, BOTTLE }

@export var display_name: String = "Pistolet"
@export var model: Model = Model.PISTOL
## Munitions d'une arme pleine. 0 = objet sans munitions (il ne sert qu'à être lancé).
@export_range(0, 50) var max_ammo: int = 6
## Plombs par tir (fusil à pompe : plusieurs balles en cône).
@export_range(1, 12) var pellets: int = 1
## Demi-angle du cône de dispersion (degrés).
@export_range(0.0, 20.0, 0.1) var spread_degrees: float = 0.0
## Vitesse des balles (m/s, temps MONDE).
@export_range(5.0, 80.0, 0.5) var bullet_speed: float = 30.0
## Délai minimal entre deux tirs du joueur (secondes RÉELLES).
@export_range(0.05, 2.0, 0.01) var player_cooldown: float = 0.28
## Délai entre deux tirs d'un ennemi, télégraphie non comprise (secondes MONDE).
@export_range(0.2, 5.0, 0.05) var enemy_cooldown: float = 1.1
## Chaque tir fait couler le temps un instant : durée réelle et échelle de la salve.
@export_range(0.0, 1.0, 0.01) var fire_burst_time: float = 0.14
@export_range(0.05, 1.0, 0.05) var fire_burst_scale: float = 0.6
## Recul visuel de l'arme en main (mètres vers l'arrière).
@export_range(0.0, 0.4, 0.005) var recoil_kick: float = 0.06
## Vitesse de l'objet lancé (m/s, temps MONDE).
@export_range(4.0, 40.0, 0.5) var throw_speed: float = 17.0


func is_firearm() -> bool:
	return max_ammo > 0
