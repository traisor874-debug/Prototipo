extends Area3D
## Cristal coleccionable: malla facetada generada por código (bipirámide hexagonal),
## gira y flota suave. Al tocarlo, avisa al juego con la señal `recogido`.

signal recogido(cristal: Area3D)

var _tiempo := 0.0
var _y_base := 0.0
var disponible := true

func _ready() -> void:
	_y_base = position.y
	body_entered.connect(_on_body_entered)
	add_child(_crear_malla())
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.55
	forma.shape = esfera
	add_child(forma)
	# Luz violeta pequeña para que se lea como tesoro (sin sombras, barata en móvil).
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.62, 0.36, 1.0)
	luz.light_energy = 0.7
	luz.omni_range = 2.2
	luz.shadow_enabled = false
	add_child(luz)

func _process(delta: float) -> void:
	if not disponible:
		return
	_tiempo += delta
	rotation.y += delta * 1.6
	position.y = _y_base + sin(_tiempo * 2.2) * 0.08

func reiniciar() -> void:
	disponible = true
	visible = true
	set_deferred("monitoring", true)

func _on_body_entered(cuerpo: Node3D) -> void:
	if disponible and cuerpo.is_in_group("jugador"):
		recogido.emit(self)

func consumir() -> void:
	disponible = false
	visible = false
	set_deferred("monitoring", false)

func _crear_malla() -> MeshInstance3D:
	# Bipirámide hexagonal: punta arriba, anillo central, punta abajo.
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var arriba := Vector3(0, 0.42, 0)
	var abajo := Vector3(0, -0.30, 0)
	var anillo: Array[Vector3] = []
	for i in 6:
		var angulo := TAU * float(i) / 6.0
		anillo.append(Vector3(cos(angulo) * 0.20, 0.0, sin(angulo) * 0.20))
	for i in 6:
		var a := anillo[i]
		var b := anillo[(i + 1) % 6]
		for tri in [[arriba, b, a], [abajo, a, b]]:
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
			for v in tri:
				vertices.append(v)
				normales.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normales
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.38, 0.16, 0.85)
	material.emission_enabled = true
	material.emission = Color(0.5, 0.25, 1.0)
	material.emission_energy_multiplier = 1.6
	material.roughness = 0.25
	var instancia := MeshInstance3D.new()
	instancia.mesh = malla
	instancia.material_override = material
	return instancia
