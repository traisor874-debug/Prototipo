# cargador_modelos.gd — Cargador genérico de modelos 3D.
#
# Los modelos finales viajan como res://assets/<nombre>.glb.b64 (base64 del
# GLB, porque el repo no puede subir binarios por la API usada). Se decodifican
# en memoria con GLTFDocument.append_from_buffer y se cachea la escena.
# Orden de búsqueda:
#   1. res://assets/<nombre>.glb.b64   (modelos finales)
#   2. res://assets/<nombre>.glb       (importado por Godot, si existe)
#   3. Placeholder de desarrollo (caja de color) — SOLO fallback para que el
#      código no se caiga mientras los modelos no están; la integración final
#      siempre trae los .b64.
extends RefCounted
class_name CargadorModelos

static var _cache: Dictionary = {}        # nombre -> PackedScene o null
static var _avisados: Dictionary = {}     # nombre -> true (avisar una vez)

# Colores y tamaños del placeholder por modelo (solo desarrollo).
const PLACEHOLDERS := {
	"explorador": [Color(0.95, 0.55, 0.25), Vector3(0.7, 1.7, 0.5)],
	"murcielago": [Color(0.35, 0.25, 0.55), Vector3(1.1, 0.5, 0.4)],
	"cangrejo": [Color(0.75, 0.35, 0.3), Vector3(1.2, 0.55, 0.8)],
	"dron": [Color(0.3, 0.75, 0.85), Vector3(0.55, 0.35, 0.55)],
	"bot": [Color(0.85, 0.7, 0.3), Vector3(0.9, 1.1, 0.8)],
	"campamento": [Color(0.9, 0.6, 0.3), Vector3(3.2, 2.2, 1.6)],
	"cristal": [Color(0.62, 0.35, 1.0), Vector3(0.8, 1.8, 0.8)],
	"hongo": [Color(0.4, 0.95, 0.7), Vector3(1.0, 1.6, 1.0)],
	"ruina": [Color(0.55, 0.6, 0.65), Vector3(2.4, 3.0, 1.0)],
	"plataforma": [Color(0.4, 0.45, 0.55), Vector3(4.0, 0.8, 2.2)],
	"roca": [Color(0.38, 0.4, 0.48), Vector3(1.4, 1.1, 1.2)],
	"puente": [Color(0.6, 0.42, 0.25), Vector3(4.0, 0.35, 1.6)],
	"veta": [Color(0.45, 0.42, 0.5), Vector3(1.3, 1.5, 1.0)],
	"planta": [Color(0.3, 0.7, 0.4), Vector3(0.9, 1.1, 0.9)],
	"lava": [Color(1.0, 0.4, 0.1), Vector3(2.0, 0.4, 1.4)],
	"cuerda": [Color(0.75, 0.6, 0.4), Vector3(0.14, 6.0, 0.14)],
	"reliquia": [Color(1.0, 0.85, 0.3), Vector3(0.6, 0.9, 0.6)],
}

# Devuelve una instancia nueva (Node3D) del modelo pedido. Nunca null.
static func cargar_modelo(nombre: String) -> Node3D:
	var escena := _escena_de(nombre)
	if escena != null:
		var instancia := escena.instantiate() as Node3D
		if instancia != null:
			instancia.name = nombre
			return instancia
	return _placeholder(nombre)

static func existe_modelo(nombre: String) -> bool:
	return _escena_de(nombre) != null

static func _escena_de(nombre: String) -> PackedScene:
	if _cache.has(nombre):
		return _cache[nombre]
	var escena: PackedScene = null
	var ruta_b64 := "res://assets/%s.glb.b64" % nombre
	if FileAccess.file_exists(ruta_b64):
		escena = _desde_b64(ruta_b64, nombre)
	if escena == null:
		var ruta_glb := "res://assets/%s.glb" % nombre
		if ResourceLoader.exists(ruta_glb):
			var recurso: Resource = load(ruta_glb)
			if recurso is PackedScene:
				escena = recurso
	if escena == null and not _avisados.has(nombre):
		_avisados[nombre] = true
		push_warning("Modelo '%s' no encontrado; usando placeholder de desarrollo." % nombre)
	_cache[nombre] = escena
	return escena

static func _desde_b64(ruta: String, nombre: String) -> PackedScene:
	var texto := FileAccess.get_file_as_string(ruta).strip_edges()
	if texto.is_empty():
		return null
	var bytes := Marshalls.base64_to_raw(texto)
	if bytes.is_empty():
		push_warning("Modelo '%s': base64 vacío o inválido." % nombre)
		return null
	var documento := GLTFDocument.new()
	var estado := GLTFState.new()
	var error := documento.append_from_buffer(bytes, "", estado)
	if error != OK:
		push_warning("Modelo '%s': GLTFDocument falló (%s)." % [nombre, error])
		return null
	var raiz := documento.generate_scene(estado)
	if raiz == null:
		return null
	var escena := PackedScene.new()
	if escena.pack(raiz) != OK:
		raiz.queue_free()
		return null
	raiz.queue_free()
	return escena

static func _placeholder(nombre: String) -> Node3D:
	var datos: Array = PLACEHOLDERS.get(nombre, [Color(0.7, 0.7, 0.7), Vector3.ONE])
	var raiz := Node3D.new()
	raiz.name = nombre
	var malla := MeshInstance3D.new()
	malla.name = "Placeholder"
	var caja := BoxMesh.new()
	caja.size = datos[1]
	malla.mesh = caja
	var material := StandardMaterial3D.new()
	material.albedo_color = datos[0]
	material.roughness = 0.85
	malla.material_override = material
	# Origen según contrato: plataforma/cuerda cuelgan desde arriba (y=0 es el
	# borde superior); el resto apoya los pies en y=0.
	if nombre in ["plataforma", "puente", "cuerda"]:
		malla.position.y = -caja.size.y * 0.5
	else:
		malla.position.y = caja.size.y * 0.5
	raiz.add_child(malla)
	# Nodos hijos del contrato, para que el código de animación no se caiga.
	match nombre:
		"explorador":
			var cadera := _nodo(raiz, "Cadera", Vector3(0, 0.95, 0))
			var torso := _nodo(cadera, "Torso", Vector3(0, 0.25, 0))
			_nodo(torso, "Cabeza", Vector3(0, 0.45, 0))
			_nodo(torso, "Mochila", Vector3(-0.3, 0.1, 0))
			_nodo(torso, "BufandaCola", Vector3(-0.25, 0.35, 0))
			for lado in ["L", "R"]:
				var z := 0.32 if lado == "L" else -0.32
				var brazo := _nodo(torso, "BrazoSup" + lado, Vector3(0, 0.3, z))
				var ante := _nodo(brazo, "Antebrazo" + lado, Vector3(0, -0.32, 0))
				if lado == "R":
					_nodo(ante, "Pico", Vector3(0.15, -0.3, 0))
				var muslo := _nodo(cadera, "Muslo" + lado, Vector3(0, -0.05, z * 0.5))
				_nodo(muslo, "Pierna" + lado, Vector3(0, -0.42, 0))
		"murcielago":
			_nodo(raiz, "AlaL", Vector3(0, 0.25, 0.3))
			_nodo(raiz, "AlaR", Vector3(0, 0.25, -0.3))
		"cangrejo":
			_nodo(raiz, "GarraL", Vector3(0.5, 0.35, 0.4))
			_nodo(raiz, "GarraR", Vector3(0.5, 0.35, -0.4))
			for i in range(1, 7):
				_nodo(raiz, "Pata%d" % i, Vector3(-0.4 + 0.16 * i, 0.15, 0.45 if i % 2 == 0 else -0.45))
		"dron":
			_nodo(raiz, "Rotor", Vector3(0, 0.25, 0))
		"bot":
			_nodo(raiz, "Brazo", Vector3(0.45, 0.7, 0))
			_nodo(raiz, "Taladro", Vector3(0.45, 0.25, 0))
		"campamento":
			_nodo(raiz, "Manivela", Vector3(1.2, 1.0, 0))
			_nodo(raiz, "Farol", Vector3(-1.2, 1.6, 0))
			_nodo(raiz, "Fogata", Vector3(0, 0.2, 0.6))
		"veta":
			var mineral := MeshInstance3D.new()
			mineral.name = "Mineral"
			var caja_m := BoxMesh.new()
			caja_m.size = Vector3(0.7, 0.9, 0.5)
			mineral.mesh = caja_m
			mineral.position = Vector3(0.25, 0.75, 0.35)
			raiz.add_child(mineral)
		"reliquia":
			_nodo(raiz, "Anillo", Vector3(0, 0.55, 0))
	return raiz

static func _nodo(padre: Node3D, nombre: String, posicion: Vector3) -> Node3D:
	var nodo := Node3D.new()
	nodo.name = nombre
	nodo.position = posicion
	padre.add_child(nodo)
	return nodo

# Busca un hijo por nombre en cualquier profundidad (contrato de nodos).
static func buscar(raiz: Node, nombre: String) -> Node3D:
	if raiz == null:
		return null
	var encontrado := raiz.find_child(nombre, true, false)
	return encontrado as Node3D
