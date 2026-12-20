extends RefCounted
## Paleta del estilo "aventura indie limpia" aplicada por nombre de material.
## Los materiales procedurales de Blender (ruido) no viajan en glTF, así que
## aquí se repinta cada malla según el nombre que traía de Blender.
## Esta tabla es la fuente de color del juego y se reutiliza al portar a Unity.

const PALETA := {
	"RocaFondo": Color(0.07, 0.16, 0.22),
	"Roca": Color(0.16, 0.29, 0.38),
	"RocaTop": Color(0.32, 0.45, 0.53),
	"RocaFrente": Color(0.03, 0.07, 0.11),
	"Musgo": Color(0.20, 0.42, 0.20),
	"Ruina": Color(0.25, 0.33, 0.31),
	"Cuerda": Color(0.62, 0.53, 0.38),
	"MaderaOsc": Color(0.30, 0.20, 0.12),
	"Madera": Color(0.48, 0.34, 0.19),
	"Lona": Color(0.60, 0.48, 0.32),
	"LonaCrema": Color(0.82, 0.74, 0.58),
	"Pantalon": Color(0.33, 0.30, 0.25),
	"Chaqueta": Color(0.13, 0.45, 0.43),
	"Mochila": Color(0.64, 0.38, 0.18),
	"Casco": Color(0.91, 0.70, 0.20),
	"Nucleo": Color(0.75, 0.28, 0.05),
}

static func aplicar(raiz: Node) -> void:
	var cache := {}
	_aplicar_recursivo(raiz, cache)

static func _aplicar_recursivo(nodo: Node, cache: Dictionary) -> void:
	if nodo is MeshInstance3D:
		var instancia := nodo as MeshInstance3D
		if instancia.mesh:
			for superficie in instancia.mesh.get_surface_count():
				var original := instancia.mesh.surface_get_material(superficie)
				if original and PALETA.has(original.resource_name):
					var nombre: String = original.resource_name
					if not cache.has(nombre):
						var material := StandardMaterial3D.new()
						material.albedo_color = PALETA[nombre]
						material.roughness = 0.92
						if nombre == "Nucleo":
							material.emission_enabled = true
							material.emission = Color(0.85, 0.30, 0.04)
							material.emission_energy_multiplier = 0.7
						cache[nombre] = material
					instancia.set_surface_override_material(superficie, cache[nombre])
	for hijo in nodo.get_children():
		_aplicar_recursivo(hijo, cache)
