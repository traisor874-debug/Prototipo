# Pipeline de recursos 3D

## Formato
GLB (glTF 2.0 binario), compatible con Godot 4 mediante importación glTF.

## Escala y ejes
- 1 unidad = 1 metro.
- Y es vertical.
- El eje frontal del rifle apunta hacia -Z.
- El rifle se presenta de perfil en su preview; la cámara de juego lo orienta mediante el nodo WeaponRoot.

## Puntos de montaje del rifle
El generador crea un rifle base y archivos separados para accesorios. En Godot, cada accesorio se instancia como hijo del punto correspondiente:
- MuzzleSocket
- OpticSocket
- BarrelSocket
- StockSocket
- UtilitySocket

Las posiciones exactas pueden ajustarse al integrar el rifle en la escena FPS. No deformar el modelo base para adaptar accesorios; ajustar el transform del nodo de montaje.

## Archivos
- `assets/generated/weapons/sniper_base.glb`: modelo base.
- `assets/generated/skins/*.glb`: rifle completo con cada acabado funcional/cosmético.
- `assets/generated/attachments/*.glb`: piezas modulares.
- `assets/generated/animals/*.glb`: modelos animales iniciales.

## Limitaciones de la primera generación
Los modelos son low-poly procedural y sirven para validar escala, modularidad, importación, silueta y pipeline. Antes del lanzamiento deben recibir una pasada artística: UVs, texturas pintadas, rig, animaciones, LODs y optimización móvil.
