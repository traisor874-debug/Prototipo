extends RefCounted
## Guardado local simple en JSON (user://save.json).
## Al portar a Unity, este mismo formato sirve para PlayerPrefs/archivo.

const RUTA := "user://save.json"

static func cargar() -> Dictionary:
	var datos := {"asegurado": 0, "mejor_profundidad": 0.0, "expediciones": 0}
	if FileAccess.file_exists(RUTA):
		var texto := FileAccess.get_file_as_string(RUTA)
		var parsed = JSON.parse_string(texto)
		if parsed is Dictionary:
			for clave in datos.keys():
				if parsed.has(clave):
					datos[clave] = parsed[clave]
	return datos

static func guardar(datos: Dictionary) -> void:
	var archivo := FileAccess.open(RUTA, FileAccess.WRITE)
	if archivo:
		archivo.store_string(JSON.stringify(datos, "\t"))
