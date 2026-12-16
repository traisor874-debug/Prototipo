# Bounce Coins

Juego incremental activo en 3D vertical, hecho en **Godot 4.4.1** con modelos GLB originales. Las monedas corona rebotan dentro de una jaula metálica sobre una plataforma de resortes: cada rebote paga dinero, y tú participas con pulsos que encadenan combo.

## Cómo jugar

- **Pulso:** toca/clica la arena o pulsa **Espacio**. Paga al instante, impulsa las monedas y suma combo si encadenas pulsos en menos de 2,5 s (hasta x3 de recompensa de pulso).
- **Rebotes:** cada moneda que cae sobre el pad paga su valor multiplicado por el nivel del pad y el mundo actual.
- **Generar moneda:** cuesta desde $10 (crece x1.22 por compra) y siempre nace valiendo $1. Máximo 40 monedas en la arena.
- **Fusionar:** 10 monedas del mismo valor se convierten en una que vale **x12**. Los tiers se distinguen por tamaño y color. La **auto-fusión** ($200, permanente) lo hace sola.
- **Mejorar pad:** +25 % de recompensa por nivel (costo desde $40, crece x1.55).
- **Mundos:** Cámara gravitatoria ($400, ingresos x2) y Núcleo volcánico ($4.000, ingresos x4), cada uno con su tema visual.
- **Objetivos:** siempre hay una meta visible con recompensa en dinero.
- **Offline:** al volver, ganas el 50 % de tu ingreso estimado por el tiempo ausente (mínimo 2 min, tope 8 h).
- **Sonido:** efectos sintetizados sin assets externos; se puede silenciar. Hay botón de reinicio de partida con confirmación.

El progreso se guarda automáticamente en el dispositivo/navegador (guardado v5; las partidas v2–v4 se migran sin perder dinero, monedas ni mejoras).

## Controles

| Acción | Control |
| --- | --- |
| Pulso + combo | Tocar/clic en la arena, o Espacio |
| Comprar / fusionar / mejorar | Botones inferiores (muestran costo y efecto) |
| Sonido y reinicio | Fila inferior de opciones |

## Estructura

- `scenes/main.tscn` — escena principal (Node3D + script).
- `scripts/main.gd` — lógica completa: física personalizada con substeps, economía, objetivos, HUD, sonido y guardado.
- `assets/models/` — modelos GLB originales: `marco_metalico.glb`, `moneda_corona.glb`, `plataforma_resortes.glb`.
- `tests/logic_test.gd` — comprobación automática de las fórmulas de balance.
- `docs/GAME_DESIGN.md` — análisis de diseño, balance y roadmap.

## Desarrollo y builds

- Godot **4.4.1**, viewport vertical **720 × 1280**, renderer GL Compatibility.
- Validación local:
  ```bash
  godot --headless --editor --path . --quit
  godot --headless --path . --script res://tests/logic_test.gd
  godot --headless --path . --quit-after 300
  ```
- **CI:** el workflow `validate.yml` corre import + tests + arranque headless en cada pull request.
- **Web:** el workflow `web-preview.yml` exporta y publica la vista previa en GitHub Pages al hacer push a `main`.
- **Android:** el workflow `android-apk.yml` genera el APK (push a `main` o manual).
