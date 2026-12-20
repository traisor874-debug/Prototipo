# Descenso Infinito — prototipo Godot v0

Primer prototipo jugable para Android/web: 2.5D lateral con los modelos 3D de
la escena de prueba de Blender. Se prueba en vista previa web desde el
celular y el APK se reserva para hitos.

**Vista previa jugable:** https://traisor874-debug.github.io/Prototipo/
(se publica sola con GitHub Actions en cada push a `main`).

## Qué se puede hacer en v0
- Caminar y saltar entre la repisa principal, el puente y el campamento.
- Bajar por la cuerda a la repisa inferior y volver a subir.
- Recoger 8 cristales (mochila máxima: 6; cada cristal vale 10 minerales).
- La batería de la lámpara baja en 3 minutos; sin luz te rescatan y pierdes
  la mitad del botín no asegurado.
- Extraer en el campamento asegura minerales, muestra resultados y permite
  iniciar una nueva expedición.
- Guardado local: total asegurado, mejor profundidad y expediciones.

## Controles
- Táctil: ◀ ▶ para moverte, SALTO y ACCIÓN. En la cuerda, SALTO sube y
  ACCIÓN baja; en el campamento, ACCIÓN extrae.
- Teclado: A/D o flechas, Espacio/W salto, S bajar por la cuerda, E acción.

## Estructura (pensada para leer el código y portar a Unity)
- `scripts/main.gd` — nivel, cámara, HUD, extracción, guardado, prueba automática.
- `scripts/player.gd` — movimiento 2.5D, cuerda, lámpara, animación por código.
- `scripts/crystal.gd` — cristal coleccionable facetado con emisión violeta.
- `scripts/materials.gd` — repinta materiales del glTF con la paleta del juego.
- `scripts/save_data.gd` — guardado JSON simple.
- `data/balance.json` — velocidad, salto, mochila, batería, valores.
- `data/level.json` — colisiones de repisas/puente, cuerda, campamento, cristales.
- `assets/entorno.glb.b64` / `assets/explorador.glb.b64` — modelos 3D
  exportados de Blender, guardados como texto base64 (ver abajo).

## Assets binarios (.glb en base64)
Los modelos `.glb` se versionan como texto `*.glb.b64` para poder subirlos
sin binarios. Antes de abrir el proyecto en Godot hay que decodificarlos:

```bash
for f in assets/*.glb.b64; do base64 -d "$f" > "${f%.b64}"; done
```

Eso genera `assets/entorno.glb` y `assets/explorador.glb` (ignorados por
git). El workflow de GitHub Actions hace este paso solo antes de exportar.
Si cambias un modelo, vuelve a codificarlo:
`base64 -w 76 assets/entorno.glb > assets/entorno.glb.b64`.

## Correr y exportar
- Editor: decodificar los assets (arriba), abrir la carpeta como proyecto
  Godot 4.4 y pulsar Play.
- Prueba automática: `godot --headless --path . -- test`
- Web: preset "Web" en `export_presets.cfg`, salida `build/web/index.html`.
  Exportación sin hilos (`thread_support=false`) para poder servirse en
  cualquier hosting estático sin cabeceras especiales.
- Android: pendiente de hito; requerirá plantillas + SDK y firma de prueba.

## Limitaciones honestas
- Es v0 de validación, no arte final: el explorador no tiene rig ni animación
  esquelética; se anima por código (giro, balanceo, inclinación).
- Los materiales del entorno vienen del glTF procedural de Blender, sin
  texturas pintadas; la iluminación de Godot difiere del render de Blender.
- Un solo tramo de sima (3 repisas + puente), sin enemigos, mejoras ni capas
  nuevas todavía. La vista previa web rinde menos que el APK nativo.
