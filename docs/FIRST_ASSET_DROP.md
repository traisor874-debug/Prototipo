# Primera entrega de recursos 3D

Estado: **generación completada y subida a main** mediante GitHub Actions.

## Archivos generados
- 1 rifle base: `assets/generated/weapons/sniper_base.glb`
- 12 variantes de acabado del rifle: `assets/generated/skins/`
- 10 accesorios modulares: `assets/generated/attachments/`
- 8 modelos iniciales de fauna: `assets/generated/animals/`
- 1 bloque de escenario de bosque: `assets/generated/environment/forest_clearing_blockout.glb`

Total: **32 archivos GLB**.

## Qué contiene esta entrega
Los modelos están construidos proceduralmente con geometría low-poly y colores/materiales básicos. Son modelos 3D reales en formato GLB, no imágenes. Se pueden importar en Godot 4 y sirven para probar escala, composición, catálogo, personalización y pipeline.

## Qué NO está terminado todavía
Esta primera entrega no debe confundirse con arte final:
- Los animales todavía no tienen esqueleto ni animaciones.
- Los modelos son blockout estilizados, no modelos detallados de producción.
- Los acabados de skins son variantes de materiales/colores; todavía no incluyen texturas PBR pintadas ni patrones complejos de camuflaje.
- Los accesorios necesitan ajuste fino de transforms en sus sockets al integrarse al rifle.
- El bosque es un blockout de escenario, no un nivel terminado.

## Siguiente pasada artística
1. Revisar visualmente cada GLB dentro de Godot.
2. Ajustar siluetas y proporciones del rifle y accesorios.
3. Crear UVs y texturas PBR para skins.
4. Crear rigs y ciclos de locomoción para fauna.
5. Crear LODs, colisiones y optimización móvil.
6. Montar una escena FPS de prueba para validar el rifle y los animales en contexto.
