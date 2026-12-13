# WILD HUNTER — Asset Repository

Repositorio de recursos 3D y especificaciones para el juego Android **WILD HUNTER**.

## Dirección aprobada
- Cámara: primera persona desde un puesto fijo de caza.
- Arte: 3D estilizado, siluetas claras y materiales legibles en móvil.
- Progresión: híbrida; la caza manual recompensa más y los sistemas pasivos complementan.
- Arma: un único rifle de precisión personalizable. No hay catálogo de armas diferentes.
- Personalización: skins con atributos opcionales y accesorios con ventajas y contrapartidas.

## Estructura
- `docs/`: diseño, catálogo y reglas de balance.
- `tools/`: generador procedural de modelos GLB.
- `assets/generated/`: salida de modelos 3D.
- `assets/previews/`: vistas previas generadas.
- `godot/`: recursos de integración y convenciones de montaje.

## Generar modelos
Requiere Python 3.10+ y `trimesh`.

```bash
python -m pip install trimesh
python tools/generate_assets.py
```

El generador crea modelos GLB low-poly estilizados: rifle base, skins/materiales, accesorios modulares y animales de bloque inicial. Son modelos base de producción temprana, no renders ni modelos AAA terminados.

## Convenciones
- Unidades: metros; eje Y vertical; orientación frontal hacia -Z.
- Formato de intercambio: glTF Binary (`.glb`).
- Un objeto por archivo para accesorios modulares.
- Los puntos de montaje y nombres de nodos se documentan en `docs/ASSET_PIPELINE.md`.
