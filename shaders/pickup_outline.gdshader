// Liseré lumineux des objets ramassables (DA V2 §9) : coque inversée légèrement gonflée.
// Posé en material_overlay sur chaque maillage de l'objet.
// `intensity` est piloté par le script : faible au repos, pulsé quand le joueur est à portée.
// Le pulsé est calculé côté script (temps réel du joueur), pas avec TIME : l'objet ne
// clignote pas plus lentement quand le monde est figé, il répond au joueur.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_add, shadows_disabled;

uniform vec3 outline_color : source_color = vec3(1.0, 0.66, 0.28);
uniform float grow = 0.012;
uniform float intensity : hint_range(0.0, 4.0) = 0.6;

void vertex() {
	VERTEX += NORMAL * grow;
}

void fragment() {
	ALBEDO = outline_color * intensity;
}
