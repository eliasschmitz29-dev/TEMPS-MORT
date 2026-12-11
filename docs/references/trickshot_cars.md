# Référence : TrickShot Cars (jeu du producteur)

> Source : l'artefact « TrickShot Cars » fourni par le producteur le 2026-12-11, analysé en lecture seule.
> **Ce n'est pas un projet Godot** : bundle Vite + Three.js (WebGL 2) + physique Rapier (wasm).
> Aucun code n'est copié : on transpose des **idées et des réglages** en GDScript, en gardant
> l'identité visuelle propre à TEMPS MORT (pas la DA de TrickShot Cars).
> Zones non lues par l'analyse : valeurs exactes de certaines constantes (apex, bloom), classe de particules, classe d'entrée.

## Ce qui est repris, et où

| Idée de TrickShot Cars | Utilisation dans TEMPS MORT | Phase |
|---|---|---|
| Lissage exponentiel du timeScale à deux vitesses (14 en entrée, 6 en sortie) | **Confirme** le choix du TimeManager (`rise_rate` 14, `fall_rate` 7), validé en jeu par le producteur | 1 ✅ |
| Physique à pas fixe + rendu interpolé | Évaluer `physics/common/physics_interpolation` (écrans 120/144 Hz) | 1 (mesure) |
| Creux gaussien `1 - 0.8·exp(-((t - t0)/0.34)²)` | Ralenti « cinématique » sur le dernier ennemi, hit stop au bris | 3–4 |
| Shake : `trauma·0.35`, décroissance `exp(-dt·6)`, plafond | Tremblement (trauma) dosé, désactivable | 2 / 6 |
| Post-FX indexés sur la vitesse (vignette, aberration ∝ r²) | Indexés sur **l'échelle de temps** (effet d'écran au ralenti) | 6 |
| Replay en tampon circulaire, 1 image sur 2 | Base du replay (quantification) | 5 |
| Audio 100 % synthétisé (recettes ci-dessous) | `tools/gen_sfx.py` → WAV | 6 |
| Watchdog perf + résolution dynamique (80ᵉ percentile du temps d'image) | `scaling_3d_scale` dynamique pour l'iGPU | 8 |
| Perte de contexte WebGL, `visibilitychange` → pause + son coupé | Pause auto au focus perdu | 1 / 7 |
| Grain, courbe en S, ombres froides / hautes lumières chaudes | Inspiration pour l'étalonnage du shader d'écran (à valider sur planche de DA) | 6 |

## Recettes audio (à porter en Python)

Primitives : `burst(gain, f, Q, dur, filtre)` = bruit blanc → biquad → enveloppe exp jusqu'à 1e-4 ;
`tone(f, dur, gain, onde, delay, glide)` = attaque 10 ms, déclin exp, glissando exp vers `f·glide`.
Master : compresseur −14 dB, ratio 3,5 ; réverbe 0,18 (bruit stéréo 1,6 s, enveloppe `(1 - t)^2.6`).

- **Tir** : lowpass bruit 800 Hz 0,25 s (500 Hz pour fusil à pompe) + bandpass 2600 Hz 0,07 s + sinus 110 Hz → ×0,5 en 0,12 s.
- **Impact** : lowpass 300 Hz + triangles 420/690/1130/1870 Hz (±10 %) → ×0,85 ; si choc fort, 8 tintements de verre 5–9 kHz (**base du bris de verre**).
- **Coup sourd / réception** : sinus 62 Hz → ×0,6 en 0,35 s + lowpass 180 Hz.
- **Lame** : bandpass 1800 Hz Q 1,8 + sinus 900 Hz → ×1,8.
- **Clic à vide** : carrés 2200 puis 1500 Hz, 30 ms chacun.
- **UI** : validation = triangle 880 puis 1320 Hz ; succès = arpège en triangle 523/659/784/1046/1318 Hz par pas de 90 ms ; échec = dent de scie 330 Hz → ×0,6.
