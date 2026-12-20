extends RefCounted
## Carga modelos GLB guardados como texto base64 (assets/*.glb.b64).
##
## Los .glb binarios se versionan codificados en base64 para poder subirlos
## al repositorio sin binarios. En tiempo de ejecución se decodifican en
## memoria y GLTFDocument genera la escena, así el juego funciona igual en
## el editor, en la vista previa web y en Android sin pasos manuales.

static func cargar(ruta_b64: String) -> Node3D:
	var texto := FileAccess.get_file_as_string(ruta_b64)
	if texto.is_empty():
		push_error("No se pudo leer el modelo codificado: " + ruta_b64)
		return Node3D.new()
	var bytes := Marshalls.base64_to_raw(texto)
	var documento := GLTFDocument.new()
	var estado := GLTFState.new()
	var error := documento.append_from_buffer(bytes, "", estado)
	if error != OK:
		push_error("GLTFDocument falló (%s) con %s" % [error, ruta_b64])
		return Node3D.new()
	var escena := documento.generate_scene(estado)
	if escena == null:
		push_error("No se pudo generar la escena de " + ruta_b64)
		return Node3D.new()
	return escena as Node3D
