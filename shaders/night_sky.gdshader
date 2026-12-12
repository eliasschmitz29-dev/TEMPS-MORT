// Ciel de nuit original (DA V2) : dégradé heure bleue → minuit, halo orangé de la ville à l'horizon,
// deux rangées d'immeubles procéduraux avec fenêtres éclairées, feux rouges d'obstacle, étoiles, lune.
// Calculé à partir de la direction de vue seule : aucune texture, aucune répétition visible.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.008, 0.014, 0.045);
uniform vec3 horizon_color : source_color = vec3(0.07, 0.11, 0.24);
uniform vec3 city_glow : source_color = vec3(0.55, 0.32, 0.2);
uniform vec3 window_color : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 window_cool : source_color = vec3(0.55, 0.75, 1.0);
uniform vec3 far_building : source_color = vec3(0.035, 0.05, 0.1);
uniform vec3 near_building : source_color = vec3(0.012, 0.016, 0.032);
uniform vec3 moon_direction = vec3(-0.45, 0.42, -0.78);
uniform float window_density : hint_range(0.0, 1.0) = 0.32;
uniform float window_energy = 2.2;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Une rangée d'immeubles : renvoie 1 si la direction touche un immeuble ; `win` reçoit l'éclairage des fenêtres.
float skyline(float az, float h, float columns, float base_h, float var_h, float seed, out vec3 win) {
	win = vec3(0.0);
	float x = az * columns;
	float id = floor(x);
	float top = base_h + pow(hash1(id + seed), 1.7) * var_h;
	if (h > top) {
		return 0.0;
	}
	// Fenêtres : grille fine, une sur trois environ allumée, teinte chaude ou froide.
	vec2 cell = vec2(fract(x) * 7.0, h * 260.0);
	vec2 wid = floor(cell) + vec2(id * 13.0, seed);
	vec2 wf = fract(cell);
	float lit = step(1.0 - window_density, hash2(wid));
	float shape = step(0.25, wf.x) * step(wf.x, 0.75) * step(0.3, wf.y) * step(wf.y, 0.8);
	vec3 tint = mix(window_color, window_cool, step(0.75, hash2(wid + 7.0)));
	win = tint * lit * shape * (0.4 + 0.6 * hash2(wid + 3.0));
	// Feu rouge d'obstacle au sommet des plus hautes tours.
	if (hash1(id + seed + 5.0) > 0.82 && top - h < 0.004 && abs(fract(x) - 0.5) < 0.04) {
		win = vec3(3.0, 0.15, 0.1);
	}
	return 1.0;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float az = (atan(d.x, d.z) + PI) / TAU;
	vec3 col = mix(horizon_color, zenith_color, smoothstep(-0.02, 0.55, h));
	col += city_glow * exp(-max(h, 0.0) * 16.0) * 0.45;
	// Étoiles, rares et faibles (la ville les noie).
	if (h > 0.12) {
		vec2 sp = floor(vec2(az * 900.0, h * 300.0));
		float star = step(0.9965, hash2(sp));
		col += vec3(0.8, 0.85, 1.0) * star * 0.6 * smoothstep(0.12, 0.4, h);
	}
	// Lune et halo.
	vec3 md = normalize(moon_direction);
	float m = dot(d, md);
	col += vec3(0.75, 0.82, 1.0) * smoothstep(0.99965, 0.9998, m) * 3.0;
	col += vec3(0.25, 0.32, 0.5) * pow(max(m, 0.0), 180.0) * 0.6;
	// Deux rangées d'immeubles : lointaine (plus claire, brumeuse), proche (sombre, plus haute).
	vec3 win;
	if (skyline(az, h, 160.0, 0.015, 0.075, 11.0, win) > 0.5) {
		col = mix(far_building, horizon_color, 0.35) + win * window_energy * 0.45;
	}
	if (skyline(az, h, 64.0, 0.03, 0.17, 47.0, win) > 0.5) {
		col = near_building + win * window_energy;
	}
	// Sous l'horizon : la ville en contrebas, un tapis de lumières diffuses.
	if (h < 0.0) {
		float glow = hash2(floor(vec2(az * 600.0, h * 400.0)));
		col = near_building * 0.8 + window_color * step(0.93, glow) * 0.6 * smoothstep(-0.4, -0.02, h);
	}
	COLOR = col;
}
