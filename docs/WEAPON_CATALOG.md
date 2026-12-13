# Catálogo inicial del rifle

## Rifle base
Un único rifle de precisión. Estadísticas base normalizadas:
- Daño: 100
- Alcance: 100
- Precisión: 100
- Estabilidad: 100
- Ruido: 100
- Probabilidad de asustar: 100
- Zoom: 1.0
- Bonificación de dinero: 0%
- Suerte: 0%

## Skins
| ID | Nombre | Efecto | Contrapartida |
|---|---|---|---|
| skin_default | Carbón | Sin modificadores | Ninguna |
| skin_woodland | Bosque | -12% scare_chance | -3% accuracy |
| skin_gilded | Dorado | +12% money_bonus | +5% noise |
| skin_lucky | Fortuna | +8% luck | -5% stability |
| skin_arctic | Ártico | +8% accuracy | -5% zoom |
| skin_shadow | Sombra | -8% noise | -5% money_bonus |
| skin_copper | Cobre | +8% damage | -5% range |
| skin_sentinel | Centinela | +8% range | -4% stability |
| skin_camo_digital | Digital | +5% accuracy | +4% noise |
| skin_obsidian | Obsidiana | +10% luck | -8% money_bonus |
| skin_sandstorm | Arena | +8% stability | -5% accuracy |
| skin_neon | Neón | +5% luck, +5% money_bonus | +8% scare_chance |

Los porcentajes son puntos de partida para el prototipo y no valores finales.

## Accesorios
| ID | Ranura | Ventaja | Contrapartida |
|---|---|---|---|
| suppressor_basic | Muzzle | -30% ruido, -25% scare_chance, +10% money_bonus | -8% range |
| muzzle_brake | Muzzle | +12% stability | +15% noise |
| scope_precision | Optic | +18% accuracy, +1.5 zoom | -10% aim_speed |
| scope_scout | Optic | +0.8 zoom, +8% detection | -5% accuracy |
| barrel_long | Barrel | +22% range, +8% damage | -10% aim_speed |
| barrel_light | Barrel | +12% aim_speed | -8% stability |
| stock_stable | Stock | +18% stability | -8% aim_speed |
| stock_light | Stock | +12% aim_speed | -6% accuracy |
| charm_luck | Utility | +12% luck | -5% money_bonus |
| trophy_token | Utility | +15% money_bonus | +6% noise |

## Reglas
- Un objeto por ranura.
- Los modificadores porcentuales se limitan para evitar valores extremos.
- No se suman modificadores duplicados por equipar varias piezas de una ranura.
- Los objetos funcionales deben tener una descripción visible de ventaja y coste.
